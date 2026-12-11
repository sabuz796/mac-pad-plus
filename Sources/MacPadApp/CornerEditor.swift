import AppKit
import MacPadCore
import SwiftUI

/// The popover from a corner dot: every action in one list, then what the
/// picked one needs. Settings and onboarding share it.
struct CornerEditor: View {
    let corner: Corner
    @ObservedObject var model: AppModel
    @ObservedObject var store: SettingsStore

    var body: some View {
        let action = store.settings.cornerActions[corner.rawValue]
        let choose = { (new: CornerAction?) in store.settings.cornerActions[corner.rawValue] = new }

        return VStack(alignment: .leading, spacing: 10) {
            Text("\(corner.displayName) corner · Double-tap")
                .font(.headline)

            VStack(spacing: 0) {
                CornerActionRow(title: "None", symbol: "minus.circle", isSelected: action == nil) { choose(nil) }
                ForEach(CornerAction.allCases, id: \.self) { option in
                    CornerActionRow(title: option.displayName, symbol: option.symbolName, isSelected: action == option) {
                        choose(option)
                    }
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Double-tap action")

            if let action, let note = cornerNote(action) {
                Text(note)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            // Every corner with this action shares one shortcut, one key combo and one app.
            if let action, [.shortcut, .keyCombo, .openApp].contains(action),
               let other = Corner.allCases.first(where: { $0 != corner && store.settings.cornerActions[$0.rawValue] == action }) {
                Text("Shared with the \(other.displayName.lowercased()) corner.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if action == .shortcut {
                TextField("Shortcut name", text: $store.settings.shortcutName, prompt: Text("Shortcut name"))
                    .textFieldStyle(.roundedBorder)
            } else if action == .keyCombo {
                LabeledContent("Keys") {
                    KeyComboRecorder(
                        keyCode: $store.settings.keyComboKeyCode,
                        modifiers: $store.settings.keyComboModifiers
                    )
                }
            } else if action == .openApp {
                LabeledContent("App") {
                    HStack(spacing: 6) {
                        if !store.settings.appPath.isEmpty {
                            Image(nsImage: NSWorkspace.shared.icon(forFile: store.settings.appPath))
                                .resizable()
                                .frame(width: 16, height: 16)
                                .accessibilityHidden(true)
                            Text(URL(fileURLWithPath: store.settings.appPath).deletingPathExtension().lastPathComponent)
                                .lineLimit(1)
                        }
                        Button(store.settings.appPath.isEmpty ? "Choose…" : "Change…") { chooseApp() }
                    }
                }
            }

            if let action, action.needsAccessibility, !model.permissionGranted {
                // Stacked: side by side, both were cut off in the 280 pt popover.
                VStack(alignment: .leading, spacing: 6) {
                    Label {
                        Text("\(action.displayName) needs Accessibility.")
                    } icon: {
                        Image(systemName: "hand.raised.fill")
                            .foregroundStyle(Color(nsColor: .systemOrange))
                    }
                    Button("Open Accessibility Settings") {
                        model.onRequestPermission?()
                    }
                }
                .font(.callout)
            }
        }
        .padding(14)
        .frame(width: 280)
    }

    private func chooseApp() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.prompt = "Choose"
        if panel.runModal() == .OK, let url = panel.url {
            store.settings.appPath = url.path
        }
    }

    private func cornerNote(_ action: CornerAction) -> String? {
        switch action {
        case .mute: return "Toggles the system mute."
        case .sleepDisplay: return "Sleeps the whole Mac."
        case .shortcut: return "Runs a shortcut from the Shortcuts app."
        case .keyCombo: return "Sends the recorded keys."
        case .muteMicrophone: return "Toggles the input device mute."
        case .nextOutput: return "Switches the default output device."
        case .showDesktop: return "Moves every window aside. Double-tap again to bring them back."
        case .openApp: return "Opens the app, or brings it to the front."
        case .lock, .screenshot, .missionControl, .screenSaver: return nil
        }
    }
}

/// One action in a corner popover: icon, name and a checkmark.
private struct CornerActionRow: View {
    let title: String
    let symbol: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: symbol)
                    .frame(width: 18)
                    .foregroundStyle(.secondary)
                Text(title)
                    .fontWeight(isSelected ? .semibold : .regular)
                Spacer(minLength: 0)
                if isSelected {
                    Image(systemName: "checkmark")
                        .fontWeight(.semibold)
                        .foregroundStyle(Color.accentColor)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .contentShape(Rectangle())
            .hoverHighlight()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
