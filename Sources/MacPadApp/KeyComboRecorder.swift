import AppKit
import Carbon.HIToolbox
import Combine
import SwiftUI

/// Records one key press with Control, Option, or Command.
struct KeyComboRecorder: View {
    @Binding var keyCode: Int
    @Binding var modifiers: UInt

    @State private var recording = false
    @State private var monitor: Any?

    var body: some View {
        Button {
            if recording {
                stop()
            } else {
                start()
            }
        } label: {
            Text(label)
                .font(.system(.caption, design: .monospaced))
                .frame(minWidth: 90)
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
        .accessibilityLabel(label)
        .accessibilityHint("Press a key with Control, Option, or Command.")
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.willCloseNotification)) { _ in
            stop()
        }
        .onDisappear { stop() }
    }

    private var label: String {
        if recording { return "Press keys…" }
        guard modifiers != 0 else { return "Record" }
        let flags = NSEvent.ModifierFlags(rawValue: modifiers)
            .intersection([.control, .option, .shift, .command])
        return Self.symbols(for: flags) + Self.name(for: keyCode)
    }

    private func start() {
        guard monitor == nil else { return }
        recording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            capture(event)
            return nil
        }
    }

    private func stop() {
        recording = false
        if let monitor {
            NSEvent.removeMonitor(monitor)
        }
        monitor = nil
    }

    private func capture(_ event: NSEvent) {
        if event.keyCode == 53 {
            stop()
            return
        }
        let flags = event.modifierFlags
            .intersection([.control, .option, .shift, .command])
        // A plain key or Shift alone is not a combo.
        guard flags.contains(.control) || flags.contains(.option) || flags.contains(.command) else { return }
        // Compare letters, not key codes, so the rule holds on every layout.
        let typed = event.charactersIgnoringModifiers?.lowercased()
        guard !(flags.contains(.command) && (typed == "q" || typed == "w")) else { return }
        keyCode = Int(event.keyCode)
        modifiers = flags.rawValue
        stop()
    }

    private static func symbols(for flags: NSEvent.ModifierFlags) -> String {
        var text = ""
        if flags.contains(.control) { text += "⌃" }
        if flags.contains(.option) { text += "⌥" }
        if flags.contains(.shift) { text += "⇧" }
        if flags.contains(.command) { text += "⌘" }
        return text
    }

    private static func name(for keyCode: Int) -> String {
        switch keyCode {
        case 36: return "↩"
        case 48: return "⇥"
        case 49: return "Space"
        case 51: return "⌫"
        case 76: return "⌤"
        case 117: return "⌦"
        case 123: return "←"
        case 124: return "→"
        case 125: return "↓"
        case 126: return "↑"
        default: break
        }

        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
              let property = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else {
            return "Key \(keyCode)"
        }
        let data = Unmanaged<CFData>.fromOpaque(property).takeUnretainedValue()
        guard let bytes = CFDataGetBytePtr(data) else { return "Key \(keyCode)" }
        let layout = UnsafeRawPointer(bytes).assumingMemoryBound(to: UCKeyboardLayout.self)
        var deadKey: UInt32 = 0
        var characters = [UniChar](repeating: 0, count: 4)
        var length = 0
        let status = UCKeyTranslate(
            layout,
            UInt16(keyCode),
            UInt16(kUCKeyActionDisplay),
            0,
            UInt32(LMGetKbdType()),
            OptionBits(kUCKeyTranslateNoDeadKeysMask),
            &deadKey,
            characters.count,
            &length,
            &characters
        )
        guard status == noErr, length > 0 else { return "Key \(keyCode)" }
        let text = String(utf16CodeUnits: characters, count: length).uppercased()
        let category = text.unicodeScalars.first?.properties.generalCategory
        guard category != .control, category != .privateUse else {
            return "Key \(keyCode)"
        }
        return text
    }
}
