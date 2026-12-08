import Foundation
import MacPadCore
import SwiftUI

/// One settings pane as a grouped form. `SettingsWindow` shows the four
/// panes in a toolbar, as Mac settings windows do.
struct SettingsView: View {
    @ObservedObject var store: SettingsStore
    @ObservedObject var model: AppModel

    let onLaunchAtLoginChange: (Bool) -> Void
    /// The pane this view shows: 0 General, 1 Edges, 2 Corners, 3 Feedback.
    private let tab: Int

    static let sections: [(name: String, icon: String)] = [
        ("General", "gearshape"),
        ("Edges", "rectangle.on.rectangle"),
        ("Corners", "square.grid.2x2"),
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
                edges
            case 2:
                corners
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
                "MacPad+ keeps your trackpad data on this Mac. It has no analytics, no account, and no network requests."
            )
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Edges

    @ViewBuilder
    private var edges: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                TrackpadMapView(
                    edgeWidth: store.settings.edgeWidth,
                    activeArea: store.settings.activeArea,
                    swapSides: store.settings.swapSides,
                    mediaStrip: store.settings.mediaStripEnabled,
                    keyboardEdge: keyboardEdgeOn
                )

                HStack(spacing: 14) {
                    HStack(spacing: 5) {
                        RailGlyph(edge: .left, tint: Color(nsColor: .systemYellow))
                        Text(store.settings.swapSides ? "Volume" : "Brightness")
                    }
                    HStack(spacing: 5) {
                        RailGlyph(edge: .right, tint: .primary)
                        Text(store.settings.swapSides ? "Brightness" : "Volume")
                    }
                    if keyboardEdgeOn {
                        HStack(spacing: 5) {
                            RailGlyph(edge: .top, tint: Color(nsColor: .systemYellow))
                            Text("Keyboard")
                        }
                    }
                    if store.settings.mediaStripEnabled {
                        HStack(spacing: 5) {
                            RailGlyph(edge: .bottom, tint: .accentColor)
                            Text("Media")
                        }
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            .padding(.vertical, 4)
        }

        Section("Edge area") {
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

            LabeledContent("Active area") {
                SegmentPicker(
                    title: "Active area",
                    options: ActiveArea.allCases,
                    selection: $store.settings.activeArea,
                    label: { $0.displayName }
                )
            }
        }

        Section("Behavior") {
            toggleRow(
                "Swap sides",
                detail: "Use the left edge for volume and the right edge for brightness.",
                isOn: $store.settings.swapSides
            )
            toggleRow(
                "Require Fn or Option",
                detail: "A slide only works while you hold Fn or Option.",
                isOn: $store.settings.requireModifier
            )
            toggleRow(
                "Freeze pointer",
                detail: "The pointer hides and stays still while you slide.",
                isOn: $store.settings.cursorFreeze
            )
            toggleRow(
                "Precise sliding",
                detail: "Every slide moves in fine steps, so the slide must be longer.",
                isOn: $store.settings.preciseSliding
            )
            if model.keyboardAvailable {
                toggleRow(
                    "Keyboard backlight",
                    detail: "Pull down from the top edge. The distance from the edge sets the level.",
                    isOn: $store.settings.keyboardEdgeEnabled
                )
            }
        }

        Section("Bottom edge") {
            toggleRow(
                "Media strip",
                detail: "Swipe the bottom middle for the next or previous track, or to skip 10 s on YouTube. Double-tap it to play or pause.",
                isOn: $store.settings.mediaStripEnabled
            )
        }
    }

    private var keyboardEdgeOn: Bool {
        model.keyboardAvailable && store.settings.keyboardEdgeEnabled
    }

    /// The assigned actions that cannot run until Accessibility is on.
    private var accessibilityActions: [CornerAction] {
        CornerAction.allCases.filter {
            $0.needsAccessibility && store.settings.cornerActions.values.contains($0)
        }
    }

    private var shortcutOwner: Corner? {
        Corner.allCases.first { store.settings.cornerActions[$0.rawValue] == .shortcut }
    }

    private var comboOwner: Corner? {
        Corner.allCases.first { store.settings.cornerActions[$0.rawValue] == .keyCombo }
    }

    private func cornerNote(_ action: CornerAction?) -> String? {
        guard let action else { return nil }
        switch action {
        case .mute: return "Toggles the system mute."
        case .sleepDisplay: return "Sleeps the whole Mac."
        case .shortcut: return "Needs the Shortcuts app."
        case .keyCombo: return "Sends the recorded keys."
        case .muteMicrophone: return "Toggles the input device mute."
        case .nextOutput: return "Switches the default output device."
        case .lock, .screenshot, .missionControl, .screenSaver, .playPause, .nextTrack, .previousTrack: return nil
        }
    }

    // MARK: Corners

    @ViewBuilder
    private var corners: some View {
        Section {
            VStack(spacing: 8) {
                CornerPadView(actions: $store.settings.cornerActions)
                    .frame(width: 400, height: 170)

                Text("Click a corner to choose its action. Double-tap that corner on the trackpad to run it.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
        }

        // One notice for the page instead of a line under each corner.
        if !model.permissionGranted, !accessibilityActions.isEmpty {
            Section {
                Label("\(ListFormatter.localizedString(byJoining: accessibilityActions.map(\.displayName))) \(accessibilityActions.count == 1 ? "needs" : "need") Accessibility. Turn it on in System Settings > Privacy & Security > Accessibility.", systemImage: "hand.raised.fill")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }

        Section("Corner actions") {
            ForEach(Corner.allCases, id: \.self) { corner in
                VStack(alignment: .leading, spacing: 6) {
                    Picker(corner.displayName, selection: Binding(
                        get: { store.settings.cornerActions[corner.rawValue] },
                        set: { store.settings.cornerActions[corner.rawValue] = $0 }
                    )) {
                        Label("None", systemImage: "minus.circle")
                            .tag(CornerAction?.none)
                        ForEach(CornerAction.allCases, id: \.self) { action in
                            Label(action.displayName, systemImage: action.symbolName)
                                .tag(action as CornerAction?)
                        }
                    }

                    if let action = store.settings.cornerActions[corner.rawValue],
                       let note = cornerNote(action) {
                        HStack(spacing: 8) {
                            Text(note)
                                .font(.caption)
                                .foregroundStyle(.secondary)

                            Spacer(minLength: 0)

                            if action == .shortcut, corner == shortcutOwner {
                                TextField(
                                    "Shortcut name",
                                    text: $store.settings.shortcutName,
                                    prompt: Text("Shortcut name")
                                )
                                .labelsHidden()
                                .textFieldStyle(.roundedBorder)
                                .controlSize(.small)
                                .frame(width: 170)
                            } else if action == .keyCombo, corner == comboOwner {
                                KeyComboRecorder(
                                    keyCode: $store.settings.keyComboKeyCode,
                                    modifiers: $store.settings.keyComboModifiers
                                )
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: Feedback

    @ViewBuilder
    private var feedback: some View {
        Section("Haptics") {
            LabeledContent("Strength") {
                SegmentPicker(
                    title: "Haptic strength",
                    options: HapticStrength.allCases,
                    selection: $store.settings.haptics,
                    label: { $0.displayName }
                )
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
                detail: "Levels appear at the bottom of the pointer's screen.",
                isOn: $store.settings.hudEnabled
            )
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
            .disabled(!store.settings.hudEnabled)
        }

        Section("Try it") {
            HStack(spacing: 10) {
                Button {
                    HapticService.shared.tick(
                        strength: store.settings.haptics,
                        atLimit: false
                    )
                } label: {
                    Label("Test haptics", systemImage: "waveform.path.ecg")
                }

                Button {
                    PointerFreezeTester.shared.run()
                } label: {
                    Label("Pointer freeze (3 s)", systemImage: "cursorarrow.rays")
                }

                Spacer(minLength: 0)
            }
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
