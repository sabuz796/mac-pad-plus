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
    // An edge is always selected, so the editor under the map is never empty.
    @State private var selection: PadPart? = .edge(.left)

    static let sections: [(name: String, icon: String)] = [
        ("General", "gearshape"),
        ("Trackpad", "rectangle.and.hand.point.up.left"),
        ("Feedback", "waveform")
    ]

    /// Every pane has the same size, so the window doesn't jump between panes.
    /// Trackpad is taller, so the Behavior header shows under the map and its editor.
    static func paneSize(tab: Int) -> NSSize {
        NSSize(width: 560, height: tab == 1 ? 660 : 560)
    }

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
        .frame(width: Self.paneSize(tab: tab).width, height: Self.paneSize(tab: tab).height)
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
    private func gestureRow(_ symbol: String, _ title: String, detail: String, isOn: Binding<Bool>? = nil, status: String = "Always on") -> some View {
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
                Text(status).foregroundStyle(.secondary)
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
                detail: "Downloads a new version in the background and installs it when MacPad+ quits. After each update, remove MacPad+ from Accessibility with − and add it again.",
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
        // Gestures need this step, so it shows above the map like in the panel.
        if SetupCard.isNeeded(model) {
            Section { SetupCard(model: model) }
        }

        // The map first, fully in view when the pane opens.
        Section {
            VStack(spacing: 8) {
                LiveTrackpadView(
                    model: model,
                    settings: store.settings,
                    selection: $selection,
                    cornerEditor: { AnyView(CornerEditor(corner: $0, model: model, store: store)) },
                    activeHeight: $store.settings.activeHeight,
                    edgeWidth: $store.settings.edgeWidth
                )
                    .frame(width: 380, height: 235)

                Text("Click an edge or corner to change it. Point at the map to drag the handles.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
        }

        // What the map selects, edited here: one place per setting.
        partEditor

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
                        in: Double(AppSettings.edgeWidthRange.lowerBound)...Double(AppSettings.edgeWidthRange.upperBound)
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
                detail: "The pointer hides and stays still while you slide or swipe an edge, media included.",
                isOn: $store.settings.cursorFreeze
            )
            LabeledContent("Test the pointer freeze") {
                Button("Freeze for 3 s") {
                    PointerFreezeTester.shared.run()
                }
            }
        }
    }

    private var selectedEdge: MacPadCore.Edge {
        if case .edge(let edge) = selection { return edge }
        return .left
    }

    @ViewBuilder
    private var partEditor: some View {
        switch selectedEdge {
        case .left, .right:
            let brightness = (selectedEdge == .left) != store.settings.swapSides
            Section("\(selectedEdge == .left ? "Left" : "Right") edge") {
                gestureRow(
                    brightness ? "sun.max.fill" : "speaker.wave.2.fill",
                    brightness ? "Brightness" : "Volume",
                    detail: "Slide up or down."
                )
                toggleRow(
                    "Swap sides",
                    detail: "Use the left edge for volume and the right edge for brightness.",
                    isOn: $store.settings.swapSides
                )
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
        case .top, .bottom:
            let edge = selectedEdge
            Section(edge == .top ? "Top edge" : "Bottom edge") {
                let isKeyboard = edge == store.settings.keyboardEdge
                if isKeyboard {
                    keyboardRow
                } else {
                    mediaRow
                }
                // Right under the edge's own row, so the swap is in view.
                toggleRow(
                    "Swap top and bottom",
                    detail: "Use the top edge for media and the bottom edge for the keyboard light.",
                    isOn: $store.settings.swapTopBottom
                )
                stripAreaRow(edge == .top ? $store.settings.topActiveWidth : $store.settings.bottomActiveWidth)
                if !isKeyboard, store.settings.mediaStripEnabled {
                    videoSkipRow
                }
            }
        }
    }

    private var keyboardRow: some View {
        gestureRow(
            "keyboard",
            "Keyboard light",
            detail: model.keyboardAvailable
                ? (store.settings.keyboardEdge == .top
                    ? "Pull down from the top to brighten the light, push back up to dim it."
                    : "Push up from the bottom to brighten the light, pull back down to dim it.")
                : "This Mac has no keyboard light.",
            // No switch that reads On for a light that is not there.
            isOn: model.keyboardAvailable ? $store.settings.keyboardEdgeEnabled : nil,
            status: "Not available"
        )
    }

    private var mediaRow: some View {
        gestureRow(
            "playpause.fill",
            "Media",
            detail: "While something plays, swipe for the next or previous track, or to skip on YouTube. Double-tap to play or pause.",
            isOn: $store.settings.mediaStripEnabled
        )
    }

    private var videoSkipRow: some View {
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

    /// The top or bottom edge's active area: the middle share works, the ends do nothing.
    private func stripAreaRow(_ width: Binding<Float>) -> some View {
        LabeledContent {
            SegmentPicker(
                title: "Active area",
                options: StripArea.allCases.map { Optional($0) },
                selection: Binding(
                    get: { StripArea.preset(for: width.wrappedValue) },
                    set: { if let area = $0 { width.wrappedValue = area.share } }
                ),
                label: { $0?.displayName ?? "" }
            )
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text("Active area")
                Text(width.wrappedValue >= 1 ? "Whole edge" : "Middle \(Int((width.wrappedValue * 100).rounded()))% of the edge")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
    }

    private var activeAreaText: String {
        let percent = Int((store.settings.activeHeight * 100).rounded())
        return percent >= 100 ? "Whole side edges" : "Lower \(percent)% of the side edges"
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
                "Firmer click on mute",
                detail: "A stronger click when you mute.",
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
                            in: AppSettings.hudDurationRange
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
