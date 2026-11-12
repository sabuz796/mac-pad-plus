import AppKit
import CoreGraphics
import Foundation
import MacPadCore

final class GestureController {
    private enum LevelTarget {
        case brightness
        case volume
        case keyboard
    }

    private let model: AppModel
    private let store: SettingsStore
    private let brightness = BrightnessService()
    private let volume = VolumeService()
    private let media = MediaService()
    private let keyboard = KeyboardBacklightService()
    private let haptics = HapticService.shared
    private let cursorFreeze = CursorFreeze.shared
    private let hud = HUDPanel()
    private let source = MultitouchSource()
    private let engine = GestureEngine()
    private let mapper = ValueMapper()
    private let queue = DispatchQueue(label: "app.macpad.gesture", qos: .userInteractive)

    private let lock = NSLock()
    private var snapshot: AppSettings
    private var enabled = true
    private var paused = false

    private var startValue: Float = 0
    private var lastSystemValue: Float = -1
    private var lastSegment: Int = -1
    private var keyboardStep: Int = -1
    private var cursorFrozen = false
    private var gestureActive = false
    private var watchdog: DispatchWorkItem?

    private(set) var isAvailable = false
    private(set) var lastError: String?

    init(model: AppModel, store: SettingsStore) {
        self.model = model
        self.store = store
        snapshot = store.settings
    }

    func start() {
        isAvailable = source.start { [weak self] frame in
            self?.queue.async {
                self?.handle(frame)
            }
        }
        lastError = source.lastError
        haptics.prepare(deviceID: source.deviceID)
        let hasKeyboard = keyboard.isAvailable
        DispatchQueue.main.async { [weak self] in
            self?.model.keyboardAvailable = hasKeyboard
        }
        refreshLevels()
    }

    func stop() {
        source.stop()
        releaseCursor()
        isAvailable = false
    }

    func restart() {
        source.stop()
        isAvailable = source.start { [weak self] frame in
            self?.queue.async {
                self?.handle(frame)
            }
        }
        lastError = source.lastError
        refreshLevels()
    }

    func updateSettings(_ settings: AppSettings) {
        lock.lock()
        snapshot = settings
        lock.unlock()
    }

    func setEnabled(_ value: Bool) {
        lock.lock()
        enabled = value
        lock.unlock()

        if !value {
            queue.async { [weak self] in
                self?.engine.reset()
                self?.finish(cancelled: true)
            }
        } else {
            refreshLevels()
        }
    }

    func setPaused(_ value: Bool) {
        lock.lock()
        paused = value
        lock.unlock()

        if value {
            queue.async { [weak self] in
                self?.engine.reset()
                self?.finish(cancelled: true)
            }
        }
    }

    func noteTyping() {
        queue.async { [weak self] in
            self?.engine.noteTyping(at: CACurrentMediaTime())
        }
    }

    private func handle(_ frame: TouchFrame) {
        lock.lock()
        let settings = snapshot
        let isEnabled = enabled
        let isPaused = paused
        lock.unlock()

        guard isEnabled, !isPaused else { return }

        let flags = CGEventSource.flagsState(.combinedSessionState)
        if settings.requireModifier,
           !flags.contains(.maskSecondaryFn),
           !flags.contains(.maskAlternate) {
            return
        }

        let fine = flags.contains(.maskShift) && flags.contains(.maskAlternate)
        let zone = EdgeZone(width: settings.edgeWidth, activeArea: settings.activeArea)
        let events = engine.process(frame: frame, fine: fine, edges: zone)

        for event in events {
            route(event, settings: settings)
        }
    }

    private func route(_ event: GestureEvent, settings: AppSettings) {
        switch event {
        case .began(let edge):
            lastSystemValue = -1
            lastSegment = -1
            gestureActive = true
            scheduleWatchdog()

            if edge == .left || edge == .right || isKeyboardEdge(edge, settings: settings) {
                let target = target(for: edge, settings: settings)
                startValue = currentValue(for: target)
                if target == .keyboard {
                    keyboardStep = Int((startValue * 16).rounded())
                }
                NSLog("MacPad+ began \(edge.rawValue)")
                if settings.cursorFreeze {
                    freezeCursor()
                }
                DispatchQueue.main.async { [weak self] in
                    self?.model.lastGestureEdge = edge
                }
            }

        case .moved(let edge, let delta, let fine):
            guard edge == .left || edge == .right || isKeyboardEdge(edge, settings: settings) else { return }
            scheduleWatchdog()
            let target = target(for: edge, settings: settings)
            let isFine = fine || settings.preciseSliding
            if target == .keyboard {
                moveKeyboard(delta: delta, fine: isFine, settings: settings)
                return
            }
            // Trackpad y grows upward. A positive delta increases the level.
            let value = mapper.value(start: startValue, delta: delta, fine: isFine)
            let steps = isFine ? 64 : 16
            let systemValue = mapper.quantized(value, steps: steps)

            if abs(systemValue - lastSystemValue) > 0.0001 {
                lastSystemValue = systemValue
                setValue(systemValue, for: target)
                DispatchQueue.main.async { [weak self] in
                    guard let self else { return }
                    if target == .brightness {
                        self.model.brightness = systemValue
                    } else {
                        self.model.volume = systemValue
                    }
                }
            }

            let segment = mapper.segment(value)
            if segment != lastSegment {
                lastSegment = segment
                let atLimit = segment == 0 || segment == 16
                if settings.hudEnabled {
                    let symbol = target == .brightness ? "sun.max.fill" : "speaker.wave.2.fill"
                    DispatchQueue.main.async { [weak self] in
                        self?.hud.show(level: value, symbol: symbol, duration: settings.hudDuration)
                    }
                }
                DispatchQueue.main.async { [weak self] in
                    self?.haptics.tick(strength: settings.haptics, atLimit: atLimit)
                }
            }

        case .ended, .cancelled:
            var isCancelled = false
            if case .cancelled = event {
                isCancelled = true
            }
            NSLog("MacPad+ ended")
            finish(cancelled: isCancelled)
            refreshLevels()

        case .cornerDoubleTap(let corner):
            guard let action = settings.cornerActions[corner.rawValue] else { return }
            perform(action, settings: settings)

        case .mediaSwipe(let direction):
            guard settings.mediaStripEnabled else { return }
            let symbol = direction == .next ? "forward.end.fill" : "backward.end.fill"
            let text = direction == .next ? "Next" : "Previous"
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                if settings.hudEnabled {
                    self.hud.showMessage(
                        symbol: symbol,
                        text: text,
                        duration: settings.hudDuration
                    )
                }
                if direction == .next {
                    self.media.next()
                } else {
                    self.media.previous()
                }
            }

        case .mediaDoubleTap:
            guard settings.mediaStripEnabled else { return }
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                if settings.hudEnabled {
                    self.hud.showMessage(
                        symbol: "playpause.fill",
                        text: "Play/Pause",
                        duration: settings.hudDuration
                    )
                }
                self.media.playPause()
            }
        }
    }

    private func perform(_ action: CornerAction, settings: AppSettings) {
        switch action {
        case .mute:
            toggleMute(settings: settings)
        case .lock:
            runCornerAction(symbol: "lock.fill", done: "Locked", failed: "Could not lock", delay: 0.3, settings: settings) {
                SystemActions.lockScreen()
            }
        case .sleepDisplay:
            runCornerAction(symbol: "moon.fill", done: "Sleeping", failed: "Could not sleep", delay: 0.3, settings: settings) {
                SystemActions.sleepMac()
            }
        case .screenshot:
            runCornerAction(symbol: "camera.fill", done: "Screenshot", failed: "Could not screenshot", settings: settings) {
                SystemActions.screenshot()
            }
        case .shortcut:
            let name = settings.shortcutName
            runCornerAction(symbol: "bolt.fill", done: "Shortcut", failed: "Could not run shortcut", settings: settings) {
                SystemActions.runShortcut(name)
            }
        case .keyCombo:
            let keyCode = settings.keyComboKeyCode
            let modifiers = settings.keyComboModifiers
            runCornerAction(symbol: "command", done: "Key combo", failed: "Could not send key combo", settings: settings) {
                SystemActions.postKeyCombo(keyCode: keyCode, modifiers: modifiers)
            }
        }
    }

    private func toggleMute(settings: AppSettings) {
        let nowMuted = !volume.isMuted()
        volume.toggleMute()
        if settings.muteBuzz {
            DispatchQueue.main.async { [weak self] in
                self?.haptics.tick(strength: settings.haptics, atLimit: true)
            }
        }
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.model.isMuted = nowMuted
            if settings.hudEnabled {
                self.hud.showMessage(
                    symbol: nowMuted ? "speaker.slash.fill" : "speaker.wave.2.fill",
                    text: nowMuted ? "Muted" : "Unmuted",
                    duration: settings.hudDuration
                )
            }
        }
        refreshLevels()
    }

    private func runCornerAction(
        symbol: String,
        done: String,
        failed: String,
        delay: TimeInterval = 0,
        settings: AppSettings,
        _ action: @escaping () -> Bool
    ) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            // Confirm before the action: Lock and Sleep cut off feedback that follows.
            self.haptics.tick(strength: settings.haptics, atLimit: true)
            if settings.hudEnabled {
                self.hud.showMessage(symbol: symbol, text: done, duration: settings.hudDuration)
            }
            // Lock and Sleep need a beat for the HUD to draw before the screen goes.
            let wait = settings.hudEnabled ? delay : 0
            DispatchQueue.main.asyncAfter(deadline: .now() + wait) {
                if !action(), settings.hudEnabled {
                    self.hud.showMessage(symbol: symbol, text: failed, duration: settings.hudDuration)
                }
            }
        }
    }

    private func finish(cancelled: Bool) {
        gestureActive = false
        watchdog?.cancel()
        watchdog = nil
        releaseCursor()
        if cancelled {
            DispatchQueue.main.async { [weak self] in
                self?.hud.hide()
            }
        }
    }

    private func scheduleWatchdog() {
        watchdog?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.gestureActive else { return }
            self.engine.reset()
            self.finish(cancelled: true)
        }
        watchdog = work
        queue.asyncAfter(deadline: .now() + 1.2, execute: work)
    }

    private func isKeyboardEdge(_ edge: Edge, settings: AppSettings) -> Bool {
        edge == .top && settings.keyboardEdgeEnabled && keyboard.isAvailable
    }

    private func target(for edge: Edge, settings: AppSettings) -> LevelTarget {
        if edge == .top {
            return .keyboard
        }
        let leftIsBrightness = !settings.swapSides
        if edge == .left {
            return leftIsBrightness ? .brightness : .volume
        }
        return leftIsBrightness ? .volume : .brightness
    }

    private func currentValue(for target: LevelTarget) -> Float {
        switch target {
        case .brightness:
            return brightness.current()
        case .volume:
            return volume.current()
        case .keyboard:
            return keyboard.current()
        }
    }

    private func setValue(_ value: Float, for target: LevelTarget) {
        switch target {
        case .brightness:
            brightness.set(value)
        case .volume:
            volume.set(value)
        case .keyboard:
            break
        }
    }

    private func moveKeyboard(delta: Float, fine: Bool, settings: AppSettings) {
        // Pulling down from the top edge brightens the keyboard.
        let value = mapper.value(start: startValue, delta: -delta, fine: fine)
        let step = Int((mapper.quantized(value, steps: 16) * 16).rounded())
        if step != keyboardStep {
            let moves = step - keyboardStep
            for _ in 0..<abs(moves) {
                keyboard.step(up: moves > 0)
            }
            keyboardStep = step
        }

        let segment = mapper.segment(value)
        if segment != lastSegment {
            lastSegment = segment
            let atLimit = segment == 0 || segment == 16
            if settings.hudEnabled {
                DispatchQueue.main.async { [weak self] in
                    self?.hud.show(level: value, symbol: "keyboard.fill", duration: settings.hudDuration)
                }
            }
            DispatchQueue.main.async { [weak self] in
                self?.haptics.tick(strength: settings.haptics, atLimit: atLimit)
            }
        }
    }

    private func refreshLevels() {
        let brightnessValue = brightness.current()
        let volumeValue = volume.current()
        let muted = volume.isMuted()
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.model.brightness = brightnessValue
            self.model.volume = volumeValue
            self.model.isMuted = muted
        }
    }

    private func freezeCursor() {
        guard !cursorFrozen else { return }
        cursorFrozen = true
        NSLog("MacPad+ freeze pointer")
        cursorFreeze.setFrozen(true)
    }

    private func releaseCursor() {
        guard cursorFrozen else { return }
        cursorFrozen = false
        NSLog("MacPad+ release pointer")
        cursorFreeze.setFrozen(false)
    }

    deinit {
        releaseCursor()
        source.stop()
    }
}
