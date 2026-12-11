import Foundation
import MacPadCore
import SwiftUI

/// One settings pane as a grouped form. `SettingsWindow` shows the three
/// panes in a toolbar, as Mac settings windows do.
struct SettingsView: View {
    @ObservedObject var store: SettingsStore
    @ObservedObject var model: AppModel
    @ObservedObject private var updater = Updater.shared

    let onLaunchAtLoginChange: (Bool) -> Void
    /// The pane this view shows: 0 General, 1 Trackpad, 2 Feedback.
    private let tab: Int
    /// The edge or corner the Trackpad pane edits.
    @State private var selection: PadPart? = .edge(.left)

    static let sections: [(name: String, icon: String)] = [
        ("General", "gearshape"),
        ("Trackpad", "rectangle.and.hand.point.up.left"),
        ("Feedback", "waveform")
    ]

    /// Every pane has the same size, so the window doesn't jump between panes.
    static let paneSize = NSSize(width: 560, height: 560)

    init(
        store: SettingsStore,
        model: AppModel,
        onLaunchAtLoginChange: @escaping (Bool) -> Void,
        initialTab: Int = 0
    ) {
        self.store = store
        self.model = model
        self.onLaunchAtLoginChange = onLaunchAtLoginChange
        tab = initialTab
    }

    var body: some View {
        Form {
            switch tab {
            case 0:
                general
            case 1:
                trackpad
            default:
                feedback
            }
        }
        .formStyle(.grouped)
        .frame(width: Self.paneSize.width, height: Self.paneSize.height)
    }

    /// A mini switch with its help text in view, not behind a popover.
    private func toggleRow(_ title: String, detail: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .toggleStyle(.switch)
        .controlSize(.mini)
        // Green means "on" across the app, matching the menu panel switch.
        .tint(appleGreen)
    }

    /// A gesture with its symbol. With isOn it has a switch; without, it is always on.
    @ViewBuilder
    private func gestureRow(_ symbol: String, _ title: String, detail: String, isOn: Binding<Bool>? = nil) -> some View {
        let label = HStack(spacing: 10) {
            Image(systemName: symbol)
                .foregroundStyle(symbol == "sun.max.fill" ? Color(nsColor: .systemYellow) : Color.primary)
                .frame(width: 20)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        if let isOn {
            Toggle(isOn: isOn) { label }
                .toggleStyle(.switch)
                .controlSize(.mini)
                .tint(appleGreen)
        } else {
            LabeledContent {
                Text("Always on").foregroundStyle(.secondary)
            } label: {
                label
            }
        }
    }

    // MARK: General

    @ViewBuilder
    private var general: some View {
        Section {
            Toggle("Launch at login", isOn: Binding(
                get: { store.settings.launchAtLogin },
                set: { value in
                    store.settings.launchAtLogin = value
                    onLaunchAtLoginChange(value)
                }
            ))
            .toggleStyle(.switch)
            .controlSize(.mini)
            .tint(appleGreen)

            LabeledContent("Version") {
                Text(AppInfo.version)
                    .monospacedDigit()
                    .textSelection(.enabled)
            }

            if let error = model.lastError {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(warningOrange)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }

        Section("Updates") {
            toggleRow(
                "Check for updates automatically",
                detail: "MacPad+ asks GitHub for a newer version. It sends nothing about you or this Mac.",
                isOn: $updater.checksAutomatically
            )

            LabeledContent("Check every") {
                SegmentPicker(
                    title: "Check every",
                    options: UpdateInterval.allCases,
                    selection: $updater.interval,
                    label: { $0.displayName }
                )
            }
            .disabled(!updater.checksAutomatically)

            toggleRow(
                "Install updates automatically",
                detail: "Downloads a new version in the background and installs it when MacPad+ quits.",
                isOn: $updater.installsAutomatically
            )
            .disabled(!updater.checksAutomatically)

            Button("Check for Updates Now") { updater.checkNow() }
                .disabled(!updater.isAvailable)
        }
        .onAppear { updater.refresh() }

        Section("Project") {
            Link(destination: AppInfo.repositoryURL) {
                Label("Source code", systemImage: "chevron.left.forwardslash.chevron.right")
            }
            Link(destination: AppInfo.issuesURL) {
                Label("Report an issue", systemImage: "ladybug")
            }
        }

        Section("Privacy") {
            Text(
                "MacPad+ keeps your trackpad data on this Mac. It has no analytics and no account. Its only network request is the update check, which you can turn off."
            )
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Trackpad

    @ViewBuilder
    private var trackpad: some View {
        // The four gestures come first, so the top and bottom ones are seen
        // without finding their thin bars on the map.
        Section("Gestures") {
            ForEach(["Left", "Right"], id: \.self) { side in
                let brightness = (side == "Left") != store.settings.swapSides
                gestureRow(
                    brightness ? "sun.max.fill" : "speaker.wave.2.fill",
                    "\(side) edge · \(brightness ? "Brightness" : "Volume")",
                    detail: "Slide up or down."
                )
            }
            gestureRow(
                "keyboard",
                "Top middle · Keyboard light",
                detail: model.keyboardAvailable
                    ? "Pull down from the top. The light follows your finger: the lower, the brighter."
                    : "This Mac has no keyboard light.",
                isOn: $store.settings.keyboardEdgeEnabled
            )
            .disabled(!model.keyboardAvailable)
            gestureRow(
                "playpause.fill",
                "Bottom middle · Media",
                detail: "While something plays, swipe for the next or previous track, or to skip on YouTube. Double-tap to play or pause.",
                isOn: $store.settings.mediaStripEnabled
            )
            if store.settings.mediaStripEnabled {
                LabeledContent {
                    SegmentPicker(
                        title: "Video skip",
                        options: AppSettings.skipChoices,
                        selection: $store.settings.skipSeconds,
                        label: { "\($0) s" }
                    )
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Video skip")
                        Text("How far a swipe jumps in a YouTube video.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }

        Section {
            VStack(spacing: 8) {
                LiveTrackpadView(
                    model: model,
                    settings: store.settings,
                    selection: $selection,
                    cornerEditor: { AnyView(cornerEditor($0)) },
                    activeHeight: $store.settings.activeHeight,
                    edgeWidth: $store.settings.edgeWidth
                )
                    .frame(width: 340, height: 210)

                Text("Click an edge or a corner to change it. Drag the blue handles to set the active area and the edge width.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
        }

        // Always shown: hidden after a click on the top bar, bottom bar or a
        // corner, Active area and Slide style were hard to find.
        sideEdgeInspector

        // These apply to every edge and corner, so every selection shows them.
        behavior
    }

    @ViewBuilder
    private var behavior: some View {
        Section("Behavior") {
            LabeledContent("Edge width") {
                HStack(spacing: 10) {
                    Slider(
                        value: Binding(
                            get: { Double(store.settings.edgeWidth) },
                            // Rounded here, not with step:, which draws a tick per step.
                            set: { store.settings.edgeWidth = Float(($0 * 100).rounded() / 100) }
                        ),
                        in: 0.03...0.15
                    )
                    .labelsHidden()

                    Text("\(Int((store.settings.edgeWidth * 100).rounded()))%")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .frame(width: 36, alignment: .trailing)
                }
            }
            toggleRow(
                "Require a key",
                detail: "Edges, corners and the strip work only while you hold the key you pick.",
                isOn: $store.settings.requireModifier
            )
            if store.settings.requireModifier {
                Picker("Key to hold", selection: $store.settings.requiredKey) {
                    ForEach(RequiredKey.allCases, id: \.self) { key in
                        Text(key.displayName).tag(key)
                    }
                }
                .pickerStyle(.menu)
            }
            toggleRow(
                "Precise sliding",
                detail: "Every slide moves in fine steps, so the slide must be longer.",
                isOn: $store.settings.preciseSliding
            )
            toggleRow(
                "Freeze pointer",
                detail: "The pointer hides and stays still while you slide.",
                isOn: $store.settings.cursorFreeze
            )
            LabeledContent("Test the pointer freeze") {
                Button("Freeze for 3 s") {
                    PointerFreezeTester.shared.run()
                }
            }
        }
    }

    @ViewBuilder
    private var sideEdgeInspector: some View {
        Section("Side edges") {
            toggleRow(
                "Swap sides",
                detail: "Use the left edge for volume and the right edge for brightness.",
                isOn: $store.settings.swapSides
            )

            LabeledContent {
                SegmentPicker(
                    title: "Slide style",
                    options: SlideStyle.allCases,
                    selection: $store.settings.slideStyle,
                    label: { $0.displayName }
                )
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Slide style")
                    Text(store.settings.slideStyle == .fingerPosition
                         ? "Bottom of the active area is 0%, the top is 100%."
                         : "The level moves from where it is, as far as you slide.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            LabeledContent {
                // The presets and the map handle edit one value. A dragged
                // height in between selects no preset.
                SegmentPicker(
                    title: "Active area",
                    options: ActiveArea.allCases.map { Optional($0) },
                    selection: Binding(
                        get: { ActiveArea.preset(for: store.settings.activeHeight) },
                        set: { if let area = $0 { store.settings.activeHeight = area.maxY } }
                    ),
                    label: { $0?.displayName ?? "" }
                )
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Active area")
                    Text(activeAreaText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }
        }
    }

    private var activeAreaText: String {
        let percent = Int((store.settings.activeHeight * 100).rounded())
        return percent >= 100 ? "Whole side edges" : "Lower \(percent)% of the side edges"
    }

    /// The popover from a corner dot: every action in one list, then what the picked one needs.
    private func cornerEditor(_ corner: Corner) -> some View {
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
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: "hand.raised.fill")
                        .foregroundStyle(Color(nsColor: .systemOrange))
                        .accessibilityHidden(true)
                    Text("\(action.displayName) needs Accessibility.")
                    Spacer(minLength: 0)
                    Button("Open Settings") {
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

    // MARK: Feedback

    @ViewBuilder
    private var feedback: some View {
        Section("Haptics") {
            LabeledContent("Strength") {
                HStack(spacing: 8) {
                    SegmentPicker(
                        title: "Haptic strength",
                        options: HapticStrength.allCases,
                        selection: $store.settings.haptics,
                        label: { $0.displayName }
                    )
                    Button("Test") {
                        HapticService.shared.tick(strength: store.settings.haptics, atLimit: false)
                    }
                    .disabled(store.settings.haptics == .off)
                }
            }
            toggleRow(
                "Buzz on mute",
                detail: "A firmer click when you mute.",
                isOn: $store.settings.muteBuzz
            )
        }

        Section("On-screen display") {
            toggleRow(
                "Show HUD",
                detail: "Levels appear on the screen with the pointer.",
                isOn: $store.settings.hudEnabled
            )
            Group {
                LabeledContent("Position") {
                    SegmentPicker(
                        title: "HUD position",
                        options: HUDPosition.allCases,
                        selection: $store.settings.hudPosition,
                        label: { $0.displayName }
                    )
                }
                LabeledContent("Hide after") {
                    HStack(spacing: 10) {
                        Slider(
                            value: Binding(
                                get: { store.settings.hudDuration },
                                set: { store.settings.hudDuration = ($0 * 10).rounded() / 10 }
                            ),
                            in: 0.4...2.0
                        )
                            .labelsHidden()
                        Text("\(String(format: "%.1f", store.settings.hudDuration)) s")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .frame(width: 36, alignment: .trailing)
                    }
                }
            }
            .disabled(!store.settings.hudEnabled)
        }
    }
}

/// The raised fill under the selected segment: white on light, a soft
/// lift on dark, like the system segmented control.
private let segmentSelectedFill: Color = Color(nsColor: NSColor(name: nil) { appearance in
    appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        ? NSColor(white: 1, alpha: 0.20)
        : NSColor.white
})

/// A segmented control whose selected option is bold. The system control
/// marks the selection by fill alone, which reads weakly in dark mode.
struct SegmentPicker<Value: Hashable>: View {
    let title: String
    let options: [Value]
    @Binding var selection: Value
    let label: (Value) -> String

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.self) { option in
                segment(option)
            }
        }
        .padding(2)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(Color.primary.opacity(0.07))
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }

    private func segment(_ option: Value) -> some View {
        let selected = option == selection
        return Button {
            withAnimation(reduceMotion ? nil : Motion.snap) {
                selection = option
            }
        } label: {
            // The hidden bold copy reserves the bold width, so the row
            // doesn't shift when the selection moves.
            Text(label(option))
                .fontWeight(.semibold)
                .hidden()
                .overlay(
                    Text(label(option))
                        .fontWeight(selected ? .semibold : .regular)
                        .foregroundStyle(selected ? .primary : .secondary)
                )
                .font(.system(size: 11))
                .padding(.horizontal, 10)
                .padding(.vertical, 3)
                .background {
                    if selected {
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(segmentSelectedFill)
                            .overlay(
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5)
                            )
                            .shadow(color: .black.opacity(0.10), radius: 1, y: 0.5)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label(option))
        .accessibilityAddTraits(selected ? .isSelected : [])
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
