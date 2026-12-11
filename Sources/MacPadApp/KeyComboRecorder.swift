import AppKit
import Carbon.HIToolbox
import Combine
import MacPadCore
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
        // A plain key, Shift alone, Command-Q and Command-W are not combos.
        guard KeyComboRule.allows(character: Self.shortcutCharacter(for: Int(event.keyCode)), modifiers: flags.rawValue) else { return }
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

        guard let text = character(for: keyCode)?.uppercased() else { return "Key \(keyCode)" }
        return text
    }

    /// The key's character on the current layout, or nil when it has none.
    static func character(for keyCode: Int) -> String? {
        character(for: keyCode, in: TISCopyCurrentKeyboardLayoutInputSource(), modifierState: 0)
    }

    /// The letter macOS matches a Command shortcut against: a non-Latin layout
    /// falls back to its ASCII-capable layout, and Dvorak-QWERTY ⌘ switches to
    /// QWERTY while Command is down.
    static func shortcutCharacter(for keyCode: Int) -> String? {
        character(
            for: keyCode,
            in: TISCopyCurrentASCIICapableKeyboardLayoutInputSource(),
            modifierState: UInt32(cmdKey >> 8) & 0xFF
        )
    }

    private static func character(
        for keyCode: Int,
        in layoutSource: Unmanaged<TISInputSource>?,
        modifierState: UInt32
    ) -> String? {
        guard let source = layoutSource?.takeRetainedValue(),
              let property = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else {
            return nil
        }
        let data = Unmanaged<CFData>.fromOpaque(property).takeUnretainedValue()
        guard let bytes = CFDataGetBytePtr(data) else { return nil }
        let layout = UnsafeRawPointer(bytes).assumingMemoryBound(to: UCKeyboardLayout.self)
        var deadKey: UInt32 = 0
        var characters = [UniChar](repeating: 0, count: 4)
        var length = 0
        let status = UCKeyTranslate(
            layout,
            UInt16(keyCode),
            UInt16(kUCKeyActionDisplay),
            modifierState,
            UInt32(LMGetKbdType()),
            OptionBits(kUCKeyTranslateNoDeadKeysMask),
            &deadKey,
            characters.count,
            &length,
            &characters
        )
        guard status == noErr, length > 0 else { return nil }
        let text = String(utf16CodeUnits: characters, count: length)
        let category = text.unicodeScalars.first?.properties.generalCategory
        guard category != .control, category != .privateUse else {
            return nil
        }
        return text
    }
}
