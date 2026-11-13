import AppKit
import Combine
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

        // A crash can leave the microphone muted.
        AudioRoutingService.shared.restoreIfNeeded()

        typingMonitor = TypingMonitor()
        typingMonitor.onKeyDown = { [weak self] in
            self?.controller.noteTyping()
        }
        typingMonitor.start()

        statusItem = StatusItemController(
            model: model,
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
            }
        )
        statusItem.show()

        if !store.settings.hasCompletedOnboarding {
            showOnboarding()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        // The 250 ms save debounce never fires during a quick quit.
        store.flush()
        // A muted mic stays muted after quit: the person chose it.
        AudioRoutingService.shared.clearMarker()
        controller?.stop()
        typingMonitor?.stop()
        permission.stop()
        CursorFreeze.shared.stop()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    private func showSettings() {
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
