import AppKit
import ApplicationServices
import Combine

final class PermissionGate: ObservableObject {
    @Published private(set) var granted = AXIsProcessTrusted()

    private var timer: Timer?

    /// Re-reads the grant now and polls only until it is granted. Callers run
    /// this again when the person opens Settings or the panel, so a revoke is
    /// still noticed without polling all day.
    func start() {
        granted = AXIsProcessTrusted()
        timer?.invalidate()
        timer = nil
        guard !granted else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] timer in
            guard let self else { return }
            let value = AXIsProcessTrusted()
            if value != self.granted {
                self.granted = value
            }
            if value {
                timer.invalidate()
                self.timer = nil
            }
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    func request() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        openSettings()
    }

    func openSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") else {
            return
        }
        NSWorkspace.shared.open(url)
    }

    deinit {
        timer?.invalidate()
    }
}
