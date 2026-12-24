import AppKit
import ApplicationServices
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
    private let brightness = BrightnessService()
    private let volume = VolumeService()
    private let media = MediaService()
    private let nowPlaying = NowPlayingService()
    private let browserSkip = BrowserSkipService()
    private let audioRouting = AudioRoutingService.shared
    private let keyboard = KeyboardBacklightService()
    private let haptics = HapticService.shared
    private let cursorFreeze = CursorFreeze.shared
    private let hud = HUDPanel()
    private let source = MultitouchSource()
    private let engine = GestureEngine()
    private let mapper = ValueMapper()
    // Each illumination key press moves the backlight one of 16 steps. This
    // is a hardware step count, not the HUD and haptic segment count.
    private let keyboardSteps = 16
    // Levels are set in steps this fine, so a slide reads as one glide. The
    // haptic detents stay at the mapper's 16 segments.
    private let smoothSteps = 256
    private let queue = DispatchQueue(label: "app.macpad.gesture", qos: .userInteractive)
    // A volume write takes about 15 ms (measured, up to 43 ms), longer than a
    // trackpad frame. Writes run here, newest value only, so frames never
    // queue up behind them and the slide never lags or sticks.
    private let writeQueue = DispatchQueue(label: "app.macpad.levels", qos: .userInteractive)
    private let writeLock = NSLock()
    // One pending value per level, so a quick switch of edges drops nothing.
    private var pendingWrites: [LevelTarget: Float] = [:]
    private var writeScheduled = false
    // When the last level write ran, read and written on writeQueue only.
    private var lastWriteTime: Double = 0

    private let lock = NSLock()
    private var snapshot: AppSettings
    private var enabled = true
    private var paused = false

    private var startValue: Float = 0
    private var lastSystemValue: Float = -1
    private var lastSegment: Int = -1
    private var keyboardStep: Int = -1
    private var slideAnnounced = false
    private var keyboardTrusted = false
    private var cursorFrozen = false
    private var gestureActive = false
    // A media touch holds the pointer too, until the engine lets the finger go.
    private var mediaTouch = false
    private var watchdog: DispatchWorkItem?
    // Host time of the last key press, not yet handed to the engine.
    private var pendingTypingHostTime: Double?
    // Host time of the last frame with a finger down.
    private var lastTouchTime: Double = 0

    private(set) var isAvailable = false
    private(set) var lastError: String?

    init(model: AppModel, store: SettingsStore) {
        self.model = model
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

    /// Reopens the trackpad after wake or when a trackpad comes or goes.
    /// The device list is re-read, so the larger pad is picked again.
    func restart() {
        source.stop()
        // A slide cut off by the stop never gets its lift frame.
        queue.sync {
            engine.reset()
            finish(cancelled: true)
        }
        start()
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
            self?.pendingTypingHostTime = CACurrentMediaTime()
        }
    }

    private func handle(_ frame: TouchFrame) {
        if frame.samples.contains(where: { $0.phase != .ended }) {
            lastTouchTime = CACurrentMediaTime()
        }

        lock.lock()
        let settings = snapshot
        let isEnabled = enabled
        let isPaused = paused
        lock.unlock()

        guard isEnabled, !isPaused else { return }

        let flags = CGEventSource.flagsState(.combinedSessionState)
        if settings.requireModifier,
           !settings.requiredKey.isHeld(flags: flags.rawValue) {
            // Releasing the key mid-slide drops every later frame, the lift
            // too, so end the slide now instead of leaving the pointer frozen.
            // The reset is unconditional: the engine can follow a touch that
            // never set gestureActive, and would eat the next touch.
            engine.reset()
            if gestureActive { finish(cancelled: true) }
            return
        }

        // The engine compares key times with frame timestamps from the private
        // framework, whose clock base is not documented. Moving the key time
        // onto the frame clock keeps the guard working whatever that base is.
        if let hostTime = pendingTypingHostTime {
            let offset = CACurrentMediaTime() - frame.timestamp
            engine.noteTyping(at: hostTime - offset)
            pendingTypingHostTime = nil
        }

        // Re-arm on every frame, not only on .moved: a finger resting inside
        // the dead zone sends no events but is still down. The watchdog only
        // covers a missed lift, when frames stop arriving.
        if gestureActive {
            scheduleWatchdog()
        }

        let fine = flags.contains(.maskShift) && flags.contains(.maskAlternate)
        let zone = EdgeZone(
            width: settings.edgeWidth,
            activeHeight: settings.activeHeight,
            topActiveWidth: settings.topActiveWidth,
            bottomActiveWidth: settings.bottomActiveWidth,
            mediaEdge: settings.mediaEdge
        )
        let events = engine.process(frame: frame, fine: fine, edges: zone)

        // A tap, a swipe, a double-tap or a second finger: whichever way the
        // media touch ended, the pointer moves again. Before routing, so the
        // release reaches main ahead of the slow browser lookups.
        if mediaTouch, !engine.isTracking {
            finish(cancelled: false)
        }
        for event in events {
            route(event, settings: settings)
        }
    }

    private func route(_ event: GestureEvent, settings: AppSettings) {
        switch event {
        case .began(let edge):
            // Checked once per slide: isKeyboardEdge runs on every frame.
            // A blocked slide is not an active gesture, so no watchdog fires
            // mid-touch to hide the HUD or restart the slide.
            if edge == settings.keyboardEdge, settings.keyboardEdgeEnabled, keyboard.isAvailable {
                // Only the key fallback needs Accessibility; the setter does not.
                keyboardTrusted = keyboard.canSet || AXIsProcessTrusted()
                if !keyboardTrusted {
                    showPermissionNeeded(settings)
                    return
                }
            }

            lastSystemValue = -1
            lastSegment = -1

            if edge == settings.mediaEdge, settings.mediaStripEnabled {
                // The pointer holds still while a finger swipes or taps the
                // media edge, like it does for a level slide.
                mediaTouch = true
                gestureActive = true
                scheduleWatchdog()
                if settings.cursorFreeze {
                    freezeCursor()
                }
                return
            }

            if edge == .left || edge == .right || isKeyboardEdge(edge, settings: settings) {
                // Only level slides freeze the pointer, so only they need the
                // watchdog.
                gestureActive = true
                scheduleWatchdog()
                let target = target(for: edge, settings: settings)
                startValue = currentValue(for: target)
                if target == .keyboard {
                    keyboardStep = Int((startValue * Float(keyboardSteps)).rounded())
                }
                if settings.cursorFreeze {
                    freezeCursor()
                }
                // Lit on the first level change, not on touch-down, so a
                // resting finger or a near miss on a corner shows nothing.
                slideAnnounced = false
            }

        case .moved(let edge, let delta, let fine):
            guard edge == .left || edge == .right || isKeyboardEdge(edge, settings: settings) else { return }
            let target = target(for: edge, settings: settings)
            let isFine = fine || settings.preciseSliding
            // Trackpad y grows upward and x to the right. A positive delta
            // increases the level.
            // From the level at the start, at one rate both ways, so where
            // the finger lands never changes the level.
            let value = mapper.value(start: startValue, delta: delta, fine: isFine)
            if target == .keyboard {
                moveKeyboard(to: value, settings: settings)
                return
            }
            let systemValue = mapper.quantized(value, steps: smoothSteps)

            if abs(systemValue - lastSystemValue) > 0.0001 {
                lastSystemValue = systemValue
                write(systemValue, for: target)
                announce(edge)
                DispatchQueue.main.async { [weak self] in
                    guard let self else { return }
                    if target == .brightness {
                        self.model.brightness = systemValue
                    } else {
                        self.model.volume = systemValue
                    }
                    // Show the level that was set, not the finger position,
                    // so the HUD matches the panel and onboarding readouts.
                    if settings.hudEnabled {
                        let symbol = target == .brightness ? "sun.max.fill" : "speaker.wave.2.fill"
                        self.hud.show(
                            level: systemValue,
                            symbol: symbol,
                            duration: settings.hudDuration,
                            placement: settings.hudPosition.placement(for: edge)
                        )
                    }
                }
            }

            tickSegment(value, settings: settings)

        case .ended, .cancelled:
            var isCancelled = false
            if case .cancelled = event {
                isCancelled = true
            }
            finish(cancelled: isCancelled)
            // After the last write, or the panel would read the old level.
            writeQueue.async { [weak self] in self?.refreshLevels() }

        case .cornerDoubleTap(let corner):
            guard let action = settings.cornerActions[corner.rawValue] else {
                showNotSetUp("No action set", settings)
                return
            }
            perform(action, settings: settings)

        case .mediaSwipe(let direction):
            guard settings.mediaStripEnabled else { return }
            let forward = direction == .next
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                // Lights the media bar and the onboarding check.
                self.model.lastGestureEdge = settings.mediaEdge
                self.nowPlaying.check { playing in
                    guard playing else {
                        // Shown with the HUD off too: it is the only sign the swipe was read.
                        self.showNotSetUp("No media playing", settings)
                        return
                    }
                    self.swipeMedia(forward: forward, settings: settings)
                }
            }

        case .mediaDoubleTap:
            guard settings.mediaStripEnabled else { return }
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.model.lastGestureEdge = settings.mediaEdge
                switch self.browserSkip.playPause(soundSources: self.nowPlaying.soundSources()) {
                case .noTarget:
                    // Shown with the HUD off too, like "No media playing".
                    self.showNotSetUp("Nothing to play here", settings)
                case .k, .space:
                    self.showPlayPause(settings)
                case nil:
                    self.nowPlaying.check { playing in
                        self.media.playPause()
                        if playing {
                            self.showPlayPause(settings)
                        } else {
                            self.reportPlay(settings)
                        }
                    }
                }
            }
        }
    }

    private func showPlayPause(_ settings: AppSettings) {
        guard settings.hudEnabled else { return }
        hud.showMessage(symbol: "playpause.fill", text: "Play/Pause", duration: settings.hudDuration)
    }

    /// After a play command in silence: macOS does not say whether an app has
    /// something paused, so the sound that starts, or does not, is the answer.
    private func reportPlay(_ settings: AppSettings) {
        let shown = hud.showCount
        nowPlaying.waitForPlaying { [weak self] playing in
            // A newer slide or message must not be covered by this late one.
            guard let self, self.hud.showCount == shown else { return }
            if !playing {
                // Shown with the HUD off too, like "No media playing".
                self.showNotSetUp("Nothing to play", settings)
            } else if settings.hudEnabled {
                self.hud.showMessage(symbol: "play.fill", text: "Playing", duration: settings.hudDuration)
            }
        }
    }

    /// YouTube and Facebook reels in the front browser seek the chosen seconds,
    /// another site gets an arrow key, and anything else changes track.
    private func swipeMedia(forward: Bool, settings: AppSettings) {
        let seconds = settings.skipSeconds
        let skipped = browserSkip.skip(forward: forward, seconds: seconds)
        let sources = skipped ? nil : nowPlaying.soundSources()
        let arrow = skipped
            ? (pressed: false, jump: seconds)
            : browserSkip.pressArrow(forward: forward, seconds: seconds, soundSources: sources)
        if !skipped, !arrow.pressed, browserSkip.cannotSkip(soundSources: sources) {
            // Shown with the HUD off too, like "No media playing".
            showNotSetUp("Can't skip here", settings)
            return
        }
        if settings.hudEnabled {
            let symbol: String
            let text: String
            if let jump = arrow.jump {
                // SF Symbols has 10, 15 and 30 s variants.
                symbol = forward ? "goforward.\(jump)" : "gobackward.\(jump)"
                text = forward ? "+\(jump) s" : "−\(jump) s"
            } else if arrow.pressed {
                symbol = forward ? "goforward" : "gobackward"
                text = forward ? "Forward" : "Back"
            } else {
                symbol = forward ? "forward.end.fill" : "backward.end.fill"
                text = forward ? "Next" : "Previous"
            }
            hud.showMessage(symbol: symbol, text: text, duration: settings.hudDuration)
        }
        guard !skipped, !arrow.pressed else { return }
        if forward {
            media.next()
        } else {
            media.previous()
        }
    }

    private func perform(_ action: CornerAction, settings: AppSettings) {
        if let missing = action.missingSetup(in: settings) {
            showNotSetUp(missing, settings)
            return
        }

        // Never report success for an action that cannot post its keys.
        if action.needsAccessibility, !AXIsProcessTrusted() {
            showPermissionNeeded(settings)
            return
        }

        switch action {
        case .mute:
            toggleMute(settings: settings)
        case .lock:
            runCornerAction(symbol: action.symbolName, done: action.hudText, failed: "Could not lock", delay: 0.3, settings: settings) {
                SystemActions.lockScreen()
            }
        case .sleepDisplay:
            runCornerAction(symbol: action.symbolName, done: action.hudText, failed: "Could not sleep", settings: settings) {
                self.queue.async {
                    self.sleepWhenPadIsClear(giveUpAt: CACurrentMediaTime() + 10, settings: settings)
                }
                return true
            }
        case .screenshot:
            runCornerAction(symbol: action.symbolName, done: action.hudText, failed: "Could not screenshot", settings: settings) {
                SystemActions.screenshot()
            }
        case .shortcut:
            let name = settings.shortcutName
            runCornerAction(symbol: action.symbolName, done: action.hudText, failed: "Could not run shortcut", settings: settings) {
                SystemActions.runShortcut(name) {
                    guard settings.hudEnabled else { return }
                    DispatchQueue.main.async {
                        self.hud.showMessage(symbol: action.symbolName, text: "Could not run shortcut", duration: settings.hudDuration)
                    }
                }
            }
        case .keyCombo:
            let keyCode = settings.keyComboKeyCode
            let modifiers = settings.keyComboModifiers
            runCornerAction(symbol: action.symbolName, done: action.hudText, failed: "Could not send key combo", settings: settings) {
                SystemActions.postKeyCombo(keyCode: keyCode, modifiers: modifiers)
            }
        case .muteMicrophone:
            let willMute = audioRouting.micIsMuted() != true
            runCornerAction(
                symbol: action.symbolName,
                done: willMute ? action.hudText : "Mic on",
                failed: "Could not toggle mic",
                settings: settings
            ) {
                self.audioRouting.toggleMicrophoneMute()
            }
        case .nextOutput:
            runCornerAction(symbol: action.symbolName, done: action.hudText, failed: "Could not switch output", settings: settings) {
                let switched = self.audioRouting.selectNextOutput()
                if switched {
                    self.refreshLevels()
                }
                return switched
            }
        case .missionControl:
            runCornerAction(symbol: action.symbolName, done: action.hudText, failed: "Could not open Mission Control", settings: settings) {
                SystemActions.missionControl()
            }
        case .screenSaver:
            runCornerAction(symbol: action.symbolName, done: action.hudText, failed: "Could not start screen saver", settings: settings) {
                SystemActions.screenSaver {
                    guard settings.hudEnabled else { return }
                    DispatchQueue.main.async {
                        self.hud.showMessage(symbol: action.symbolName, text: "Could not start screen saver", duration: settings.hudDuration)
                    }
                }
            }
        case .showDesktop:
            runCornerAction(symbol: action.symbolName, done: action.hudText, failed: "Could not show the desktop", settings: settings) {
                SystemActions.showDesktop()
            }
        case .openApp:
            let path = settings.appPath
            let name = URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent
            runCornerAction(symbol: action.symbolName, done: "Open \(name)", failed: "Could not open \(name)", settings: settings) {
                SystemActions.openApp(atPath: path) {
                    guard settings.hudEnabled else { return }
                    DispatchQueue.main.async {
                        self.hud.showMessage(symbol: action.symbolName, text: "Could not open \(name)", duration: settings.hudDuration)
                    }
                }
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

    /// A sleep requested right after a touch only reaches dark wake and the
    /// Mac wakes a second later, so the request waits for 1.5 s with no touch.
    private func sleepWhenPadIsClear(giveUpAt deadline: Double, settings: AppSettings) {
        let now = CACurrentMediaTime()
        if now - lastTouchTime >= 1.5 {
            let showFailure = { [weak self] in
                guard settings.hudEnabled else { return }
                DispatchQueue.main.async {
                    self?.hud.showMessage(symbol: "moon.fill", text: "Could not sleep", duration: settings.hudDuration)
                }
            }
            if !SystemActions.sleepMac(onFailure: showFailure) { showFailure() }
            return
        }
        guard now < deadline else {
            if settings.hudEnabled {
                DispatchQueue.main.async { [weak self] in
                    self?.hud.showMessage(symbol: "moon.fill", text: "Sleep cancelled", duration: settings.hudDuration)
                }
            }
            return
        }
        queue.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            self?.sleepWhenPadIsClear(giveUpAt: deadline, settings: settings)
        }
    }

    private func finish(cancelled: Bool) {
        gestureActive = false
        mediaTouch = false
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

    private func showPermissionNeeded(_ settings: AppSettings) {
        DispatchQueue.main.async { [weak self] in
            self?.hud.showMessage(
                symbol: "hand.raised.fill",
                text: "Enable Accessibility",
                duration: settings.hudDuration
            )
        }
        DispatchQueue.main.async { [weak self] in
            self?.haptics.tick(strength: settings.haptics, atLimit: true)
        }
    }

    /// Like the permission warning, this shows even with the HUD off: it is
    /// the only sign that the double-tap was read.
    private func showNotSetUp(_ text: String, _ settings: AppSettings) {
        DispatchQueue.main.async { [weak self] in
            self?.hud.showMessage(symbol: "questionmark.circle", text: text, duration: settings.hudDuration)
            self?.haptics.tick(strength: settings.haptics, atLimit: true)
        }
    }

    private func isKeyboardEdge(_ edge: Edge, settings: AppSettings) -> Bool {
        edge == settings.keyboardEdge
            && settings.keyboardEdgeEnabled
            && keyboard.isAvailable
            && keyboardTrusted
    }

    private func target(for edge: Edge, settings: AppSettings) -> LevelTarget {
        if edge == settings.keyboardEdge {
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

    private func write(_ value: Float, for target: LevelTarget) {
        writeLock.lock()
        pendingWrites[target] = value
        let schedule = !writeScheduled
        writeScheduled = true
        writeLock.unlock()
        guard schedule else { return }
        writeQueue.async { [weak self] in self?.drainWrites() }
    }

    private func drainWrites() {
        while true {
            writeLock.lock()
            guard let (target, value) = pendingWrites.first else {
                writeScheduled = false
                writeLock.unlock()
                return
            }
            pendingWrites[target] = nil
            writeLock.unlock()
            setValue(value, for: target)
            lastWriteTime = CACurrentMediaTime()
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

    private func moveKeyboard(to value: Float, settings: AppSettings) {
        let step = Int((mapper.quantized(value, steps: keyboardSteps) * Float(keyboardSteps)).rounded())
        let smooth = mapper.quantized(value, steps: smoothSteps)
        guard abs(smooth - lastSystemValue) > 0.0001 else { return }
        lastSystemValue = smooth
        announce(settings.keyboardEdge)

        // The setter glides. The illumination keys move in 16 steps and stay
        // as the fallback for when macOS has turned the light off.
        if !keyboard.set(smooth), step != keyboardStep {
            // Without Accessibility macOS drops the keys silently: block the
            // rest of the slide, as .began does, so the HUD does not lie.
            guard AXIsProcessTrusted() else {
                keyboardTrusted = false
                showPermissionNeeded(settings)
                return
            }
            let moves = step - keyboardStep
            for _ in 0..<abs(moves) {
                keyboard.step(up: moves > 0)
            }
        }
        keyboardStep = step
        showKeyboardHUD(smooth, settings: settings)

        tickSegment(value, settings: settings)
    }

    /// One haptic tick each time the value crosses into a new segment.
    private func tickSegment(_ value: Float, settings: AppSettings) {
        let segment = mapper.segment(value)
        if segment != lastSegment {
            lastSegment = segment
            let atLimit = segment == 0 || segment == mapper.segments
            DispatchQueue.main.async { [weak self] in
                self?.haptics.tick(strength: settings.haptics, atLimit: atLimit)
            }
        }
    }

    /// Lights the edge on the maps and ticks it in Try it, once per slide.
    private func announce(_ edge: Edge) {
        guard !slideAnnounced else { return }
        slideAnnounced = true
        DispatchQueue.main.async { [weak self] in
            self?.model.lastGestureEdge = edge
        }
    }

    private func showKeyboardHUD(_ level: Float, settings: AppSettings) {
        guard settings.hudEnabled else { return }
        DispatchQueue.main.async { [weak self] in
            self?.hud.show(
                level: level,
                symbol: "keyboard.fill",
                duration: settings.hudDuration,
                placement: settings.hudPosition.placement(for: settings.keyboardEdge)
            )
        }
    }

    /// Reads the system levels into the model. The panel calls it on open,
    /// since keys and Control Center change levels without telling the app.
    func refreshLevels() {
        let brightnessValue = brightness.current()
        let volumeValue = volume.current()
        let muted = volume.isMuted()
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            // Only real changes, so a live poll does not redraw every map.
            if abs(self.model.brightness - brightnessValue) > 0.002 { self.model.brightness = brightnessValue }
            if abs(self.model.volume - volumeValue) > 0.002 { self.model.volume = volumeValue }
            if self.model.volumeMuted != muted { self.model.volumeMuted = muted }
        }
    }

    /// One live read, for a map on screen. Keys and Control Center change
    /// levels without telling the app. Skipped right after a slide's write,
    /// whose level the model already shows, so the rail never steps back.
    func pollLevels() {
        writeQueue.async { [weak self] in
            guard let self, CACurrentMediaTime() - self.lastWriteTime > 0.4 else { return }
            self.refreshLevels()
        }
    }

    private func freezeCursor() {
        guard !cursorFrozen else { return }
        cursorFrozen = true
        cursorFreeze.setFrozen(true)
    }

    private func releaseCursor() {
        guard cursorFrozen else { return }
        cursorFrozen = false
        cursorFreeze.setFrozen(false)
    }

    deinit {
        releaseCursor()
        source.stop()
    }
}
