import AppKit
import Combine
import IOKit
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let model = AppModel()
    private let store = SettingsStore()
    private let permission = PermissionGate()

    private var controller: GestureController!
    private var typingMonitor: TypingMonitor!
    private var statusItem: StatusItemController!
    private var onboardingWindow: OnboardingWindow?
    private var settingsWindow: SettingsWindow?
    private var cancellables = Set<AnyCancellable>()
    private var onboardingFinished = false
    private var wakeObserver: NSObjectProtocol?
    private var deviceNotifyPort: IONotificationPortRef?
    private var deviceIterators: [io_iterator_t] = []
    private var restartWork: DispatchWorkItem?
    private var levelWatch: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        if !CursorFreeze.shared.start() {
            NSLog("MacPad+ event tap unavailable; cursor freeze needs Accessibility")
        }

        controller = GestureController(model: model, store: store)
        controller.updateSettings(store.settings)
        controller.start()
        model.gestureAvailable = controller.isAvailable
        model.lastError = controller.lastError
        watchTrackpads()

        Updater.shared.start()

        permission.start()
        model.permissionGranted = permission.granted
        permission.$granted
            .sink { [weak self] value in
                self?.model.permissionGranted = value
                if value {
                    self?.model.permissionRequested = false
                }
            }
            .store(in: &cancellables)

        // The event tap and the key monitor need Accessibility. A grant after
        // launch would otherwise wait for a relaunch to take effect.
        permission.$granted
            .dropFirst()
            .removeDuplicates()
            .filter { $0 }
            .sink { [weak self] _ in
                // Switching to the tap mid-freeze would skip re-associating
                // the mouse on release; the grant happens in System Settings,
                // so waiting for the next launch in that case costs nothing.
                if !CursorFreeze.shared.isFrozen {
                    CursorFreeze.shared.start()
                }
                self?.typingMonitor?.stop()
                self?.typingMonitor?.start()
            }
            .store(in: &cancellables)

        store.$settings
            .dropFirst()
            .sink { [weak self] value in
                self?.controller.updateSettings(value)
            }
            .store(in: &cancellables)

        model.$isEnabled
            .dropFirst()
            .sink { [weak self] value in
                self?.controller.setEnabled(value)
            }
            .store(in: &cancellables)

        model.onRequestPermission = { [weak self] in
            self?.model.permissionRequested = true
            self?.permission.request()
        }
        model.onRetryTrackpad = { [weak self] in
            self?.scheduleRestart()
        }

        typingMonitor = TypingMonitor()
        typingMonitor.onKeyDown = { [weak self] in
            self?.controller.noteTyping()
        }
        typingMonitor.start()

        statusItem = StatusItemController(
            model: model,
            store: store,
            onOpenSettings: { [weak self] in
                self?.showSettings()
            },
            onQuit: {
                NSApp.terminate(nil)
            },
            onToggle: { [weak self] value in
                self?.model.isEnabled = value
            },
            onPause: { [weak self] value in
                self?.controller.setPaused(value)
                // The gate stops polling after a grant, so recheck for a revoke here.
                if value {
                    self?.permission.start()
                    self?.controller.refreshLevels()
                    self?.watchLevels()
                }
            }
        )
        statusItem.show()

        if !store.settings.hasCompletedOnboarding {
            showOnboarding()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        restartWork?.cancel()
        // The 250 ms save debounce never fires during a quick quit.
        store.flush()
        controller?.stop()
        typingMonitor?.stop()
        permission.stop()
        CursorFreeze.shared.stop()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    /// The trackpad stops sending frames after sleep, and a pad that connects
    /// or disconnects changes which one is read. Both restart the source.
    private func watchTrackpads() {
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.scheduleRestart()
        }

        guard let port = IONotificationPortCreate(kIOMainPortDefault) else { return }
        deviceNotifyPort = port
        CFRunLoopAddSource(
            CFRunLoopGetMain(),
            IONotificationPortGetRunLoopSource(port).takeUnretainedValue(),
            .commonModes
        )

        let callback: IOServiceMatchingCallback = { context, iterator in
            // Draining the iterator re-arms the notification.
            AppDelegate.drain(iterator)
            guard let context else { return }
            Unmanaged<AppDelegate>.fromOpaque(context).takeUnretainedValue().scheduleRestart()
        }
        // The delegate lives as long as the app, so an unretained pointer is safe.
        let context = Unmanaged.passUnretained(self).toOpaque()
        for type in [kIOFirstMatchNotification, kIOTerminatedNotification] {
            var iterator: io_iterator_t = 0
            let result = IOServiceAddMatchingNotification(
                port,
                type,
                IOServiceMatching("AppleMultitouchDevice"),
                callback,
                context,
                &iterator
            )
            guard result == KERN_SUCCESS else { continue }
            // The first pass lists the devices that are already there; the
            // source has just started on them, so no restart is needed.
            AppDelegate.drain(iterator)
            deviceIterators.append(iterator)
        }
    }

    private static func drain(_ iterator: io_iterator_t) {
        while case let service = IOIteratorNext(iterator), service != 0 {
            IOObjectRelease(service)
        }
    }

    /// Wake and device changes arrive in bursts, so one restart follows the last.
    private func scheduleRestart() {
        restartWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.controller.restart()
            self.model.gestureAvailable = self.controller.isAvailable
            self.model.lastError = self.controller.lastError
        }
        restartWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1, execute: work)
    }

    private func showSettings() {
        // The gate stops polling after a grant, so recheck for a revoke here.
        permission.start()
        // The Settings map shows the levels; the panel may not have opened first.
        controller.refreshLevels()
        // The login item can change in System Settings while the app runs.
        let loginEnabled = SMAppService.mainApp.status == .enabled
        if store.settings.launchAtLogin != loginEnabled {
            store.settings.launchAtLogin = loginEnabled
        }
        if settingsWindow == nil {
            let window = SettingsWindow(
                store: store,
                model: model,
                onLaunchAtLoginChange: { [weak self] value in
                    self?.setLaunchAtLogin(value)
                }
            )
            settingsWindow = window
        }
        settingsWindow?.show()
        watchLevels()
    }

    /// Keeps the maps live, 8 reads a second (about 1.2 ms each, measured),
    /// only while a map is on screen. The timer ends itself when none is.
    private func watchLevels() {
        guard levelWatch == nil else { return }
        levelWatch = Timer.scheduledTimer(withTimeInterval: 0.125, repeats: true) { [weak self] timer in
            guard let self else { return timer.invalidate() }
            let mapShown = self.statusItem.isPanelOpen
                || self.settingsWindow?.isOnScreen == true
                || self.onboardingWindow?.isOnScreen == true
            guard mapShown else {
                timer.invalidate()
                self.levelWatch = nil
                return
            }
            self.controller.pollLevels()
        }
    }

    private func showOnboarding() {
        permission.start()
        let window = OnboardingWindow(
            model: model,
            store: store,
            permission: permission,
            onFinish: { [weak self] in
                self?.finishOnboarding()
            },
            onSkip: { [weak self] in
                self?.finishOnboarding()
            }
        )
        window.onClose = { [weak self] in
            self?.finishOnboarding()
        }
        onboardingWindow = window
        watchLevels()
        window.show()
    }

    private func finishOnboarding() {
        guard !onboardingFinished else { return }
        onboardingFinished = true
        store.settings.hasCompletedOnboarding = true
        onboardingWindow?.close()
        onboardingWindow = nil
    }

    private func setLaunchAtLogin(_ value: Bool) {
        do {
            if value {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            model.lastError = "Login item could not be updated: \(error.localizedDescription)"
            store.settings.launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }
}
