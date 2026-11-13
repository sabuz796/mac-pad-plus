import Foundation
import MacPadCore
import SwiftUI

/// Settings page in the menu panel's design language:
/// grouped cards, rail glyphs, green MenuSwitch controls.
struct SettingsView: View {
    @ObservedObject var store: SettingsStore
    @ObservedObject var model: AppModel

    let onLaunchAtLoginChange: (Bool) -> Void
    @State private var selectedTab: Int
    @Namespace private var sidebarSelection
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(
        store: SettingsStore,
        model: AppModel,
        onLaunchAtLoginChange: @escaping (Bool) -> Void,
        initialTab: Int = 0
    ) {
        self.store = store
        self.model = model
        self.onLaunchAtLoginChange = onLaunchAtLoginChange
        _selectedTab = State(initialValue: initialTab)
    }

    var body: some View {
        HStack(spacing: 0) {
            sidebar

            Divider()

            ScrollView {
                Group {
                    switch selectedTab {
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
                .padding(18)
                .animation(.easeInOut(duration: 0.14), value: selectedTab)
            }
        }
        .frame(width: 720, height: 520)
        .tint(appleGreen)
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(Self.sections.indices, id: \.self) { index in
                SidebarRow(
                    name: Self.sections[index].name,
                    icon: Self.sections[index].icon,
                    selected: selectedTab == index,
                    namespace: sidebarSelection
                ) {
                    selectedTab = index
                }
            }

            Spacer()
        }
        .padding(10)
        .frame(width: 172)
        .background(.regularMaterial)
        .animation(reduceMotion ? nil : Motion.snap, value: selectedTab)
    }

    private static let sections: [(name: String, icon: String)] = [
        ("General", "gearshape"),
        ("Edges", "rectangle.on.rectangle"),
        ("Corners", "square.grid.2x2"),
        ("Feedback", "waveform")
    ]

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.top, 2)
    }

    // MARK: General

    private var general: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionTitle("App")

            SettingCard {
                SettingToggleRow(
                    icon: "arrow.right.circle",
                    name: "Launch at login",
                    isOn: store.settings.launchAtLogin
                ) {
                    store.settings.launchAtLogin.toggle()
                    onLaunchAtLoginChange(store.settings.launchAtLogin)
                }

                Divider().opacity(0.6)

                HStack(spacing: 10) {
                    IconTile(symbol: "checkmark.circle.fill")
                    Text("Running on this Mac")
                        .font(Theme.titleFont)
                    Spacer()
                    Text(AppInfo.version)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
            }

            if let error = model.lastError {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(warningOrange)
                    .fixedSize(horizontal: false, vertical: true)
            }

            sectionTitle("Project")

            SettingCard {
                LinkRow(icon: "curlybraces.square", name: "Source code", url: AppInfo.repositoryURL)
                Divider().opacity(0.6)
                LinkRow(icon: "ladybug.fill", name: "Report an issue", url: AppInfo.issuesURL)
            }

            sectionTitle("Privacy")

            SettingCard {
                Text(
                    "MacPad+ keeps your trackpad data on this Mac. It has no analytics, no account, and no network requests."
                )
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: Edges

    private var edges: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionTitle("Trackpad map")

            SettingCard {
                TrackpadMapView(
                    edgeWidth: store.settings.edgeWidth,
                    activeArea: store.settings.activeArea,
                    swapSides: store.settings.swapSides
                )
                .padding(.bottom, 6)

                HStack(spacing: 14) {
                    HStack(spacing: 5) {
                        RailGlyph(edge: .left, tint: Color(nsColor: .systemYellow))
                        Text(store.settings.swapSides ? "Volume" : "Brightness")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    HStack(spacing: 5) {
                        RailGlyph(edge: .right, tint: Color(nsColor: .white))
                        Text(store.settings.swapSides ? "Brightness" : "Volume")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }

                if store.settings.mediaStripEnabled {
                    Text("Bottom middle: swipe to skip a track, double-tap to play or pause.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }

            sectionTitle("Edge area")

            SettingCard {
                HStack(spacing: 10) {
                    Text("Edge width")
                        .font(.callout)
                        .frame(width: 88, alignment: .leading)

                    Slider(
                        value: Binding(
                            get: { Double(store.settings.edgeWidth) },
                            set: { store.settings.edgeWidth = Float($0) }
                        ),
                        in: 0.03...0.15,
                        step: 0.01
                    )

                    Text("\(Int((store.settings.edgeWidth * 100).rounded()))%")
                        .font(.system(.callout, design: .monospaced))
                        .frame(width: 44, alignment: .trailing)
                }

                Divider().opacity(0.6)

                HStack(spacing: 10) {
                    Text("Active area")
                        .font(.callout)
                        .frame(width: 88, alignment: .leading)

                    Picker("", selection: $store.settings.activeArea.animation(.easeInOut(duration: 0.14))) {
                        ForEach(ActiveArea.allCases, id: \.self) { area in
                            Text(area.displayName).tag(area)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .controlSize(.small)
                }
            }

            sectionTitle("Behavior")

            SettingCard {
                SettingToggleRow(
                    icon: "arrow.left.arrow.right.square",
                    name: "Swap sides",
                    help: "Use the left edge for volume and the right edge for brightness.",
                    isOn: store.settings.swapSides
                ) {
                    store.settings.swapSides.toggle()
                }

                Divider().opacity(0.6)

                SettingToggleRow(
                    icon: "keyboard",
                    name: "Require Fn or Option",
                    help: "A slide only works while you hold Fn or Option.",
                    isOn: store.settings.requireModifier
                ) {
                    store.settings.requireModifier.toggle()
                }

                Divider().opacity(0.6)

                SettingToggleRow(
                    icon: "cursorarrow.rays",
                    name: "Freeze pointer",
                    help: "The pointer hides and stays still while you slide.",
                    isOn: store.settings.cursorFreeze
                ) {
                    store.settings.cursorFreeze.toggle()
                }

                Divider().opacity(0.6)

                SettingToggleRow(
                    icon: "slider.horizontal.3",
                    name: "Precise sliding",
                    help: "Every slide moves in fine steps, so the slide must be longer.",
                    isOn: store.settings.preciseSliding
                ) {
                    store.settings.preciseSliding.toggle()
                }

                if model.keyboardAvailable {
                    Divider().opacity(0.6)

                    SettingToggleRow(
                        icon: "keyboard.fill",
                        name: "Keyboard backlight",
                        help: "Slide down from the top edge to brighten the keyboard light.",
                        isOn: store.settings.keyboardEdgeEnabled
                    ) {
                        store.settings.keyboardEdgeEnabled.toggle()
                    }
                }

                Divider().opacity(0.6)

                SettingToggleRow(
                    icon: "forward.fill",
                    name: "Media strip",
                    help: "Bottom middle: swipe to skip a track, double-tap to play or pause.",
                    isOn: store.settings.mediaStripEnabled
                ) {
                    store.settings.mediaStripEnabled.toggle()
                }
            }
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
        case .lock: return "Needs Accessibility."
        case .sleepDisplay: return "Sleeps the whole Mac."
        case .screenshot: return "Needs Accessibility."
        case .shortcut: return "Needs the Shortcuts app."
        case .keyCombo: return "Needs Accessibility."
        case .muteMicrophone: return "Toggles the input device mute."
        case .nextOutput: return "Switches the default output device."
        case .missionControl, .screenSaver, .playPause, .nextTrack, .previousTrack: return nil
        }
    }

    // MARK: Corners

    private var corners: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionTitle("Corner actions")

            SettingCard {
                VStack(spacing: 8) {
                    CornerTutorialView(
                        action: store.settings.cornerActions[Corner.topRight.rawValue] ?? .mute
                    )
                    .frame(width: 380, height: 150)

                    Text("Double-tap any corner to run its action.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)

                Divider().opacity(0.6)

                ForEach(Corner.allCases, id: \.self) { corner in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 10) {
                            Text(corner.displayName)
                                .font(.callout)
                                .frame(width: 88, alignment: .leading)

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
                            .labelsHidden()
                            .controlSize(.small)
                        }

                        if let action = store.settings.cornerActions[corner.rawValue],
                           let note = cornerNote(action) {
                            HStack(spacing: 8) {
                                Text(note)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)

                                if action == .shortcut, corner == shortcutOwner {
                                    TextField(
                                        "Shortcut name",
                                        text: $store.settings.shortcutName,
                                        prompt: Text("Shortcut name")
                                    )
                                    .textFieldStyle(.roundedBorder)
                                    .controlSize(.small)
                                    .frame(width: 170)
                                } else if action == .keyCombo, corner == comboOwner {
                                    KeyComboRecorder(
                                        keyCode: $store.settings.keyComboKeyCode,
                                        modifiers: $store.settings.keyComboModifiers
                                    )
                                }

                                Spacer(minLength: 0)
                            }
                        }
                    }

                    if corner != Corner.allCases.last {
                        Divider().opacity(0.6)
                    }
                }
            }
        }
    }

    // MARK: Feedback

    private var feedback: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionTitle("Haptics")

            SettingCard {
                HStack(spacing: 10) {
                    Text("Strength")
                        .font(.callout)
                        .frame(width: 88, alignment: .leading)

                    Picker("", selection: $store.settings.haptics.animation(.easeInOut(duration: 0.14))) {
                        ForEach(HapticStrength.allCases, id: \.self) { strength in
                            Text(strength.displayName).tag(strength)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .controlSize(.small)
                }

                Divider().opacity(0.6)

                SettingToggleRow(
                    icon: "waveform",
                    name: "Buzz on mute",
                    detail: "A firmer click when you mute",
                    isOn: store.settings.muteBuzz
                ) {
                    store.settings.muteBuzz.toggle()
                }
            }

            sectionTitle("On-screen display")

            SettingCard {
                HStack(spacing: 10) {
                    Text("Hide after")
                        .font(.callout)
                        .frame(width: 88, alignment: .leading)

                    Slider(value: $store.settings.hudDuration, in: 0.4...2.0, step: 0.1)
                        .disabled(!store.settings.hudEnabled)

                    Text("\(String(format: "%.1f", store.settings.hudDuration)) s")
                        .font(.system(.callout, design: .monospaced))
                        .frame(width: 44, alignment: .trailing)
                        .opacity(store.settings.hudEnabled ? 1 : 0.4)
                }
                .opacity(store.settings.hudEnabled ? 1 : 0.5)

                Divider().opacity(store.settings.hudEnabled ? 0.6 : 0.2)

                SettingToggleRow(
                    icon: "menubar.dock.rectangle",
                    name: "Show HUD",
                    detail: "Levels appear at the bottom of the pointer's screen",
                    isOn: store.settings.hudEnabled
                ) {
                    store.settings.hudEnabled.toggle()
                }
            }

            sectionTitle("Try it")

            SettingCard {
                HStack(spacing: 10) {
                    Button {
                        HapticService.shared.tick(
                            strength: store.settings.haptics,
                            atLimit: false
                        )
                    } label: {
                        Label("Test haptics", systemImage: "waveform.path.ecg")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)

                    Button {
                        PointerFreezeTester.shared.run()
                    } label: {
                        Label("Pointer freeze (3 s)", systemImage: "cursorarrow.rays")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
    }
}

// MARK: Shared pieces

/// One sidebar row. Selection and hover share one background.
private struct SidebarRow: View {
    let name: String
    let icon: String
    let selected: Bool
    let namespace: Namespace.ID
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .medium))
                    .frame(width: 18)
                Text(name)
                    .font(.callout)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background {
                if selected {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(Color.primary.opacity(0.09))
                        .matchedGeometryEffect(id: "sidebarSelection", in: namespace)
                } else if hovering {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(Color.primary.opacity(0.04))
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.12), value: hovering)
    }
}

/// A quiet grouped card, matching the menu panel's level card.
struct SettingCard<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 10) {
            content
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                .fill(Theme.surface)
        )
    }
}

/// Labeled toggle row using the menu panel's green switch.
struct SettingToggleRow: View {
    let icon: String
    let name: String
    var help: String = ""
    var detail: String = ""
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            IconTile(symbol: icon)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(name)
                        .font(Theme.titleFont)
                    if !help.isEmpty {
                        InfoBadge(text: help)
                    }
                }
                if !detail.isEmpty {
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            MenuSwitch(isOn: isOn, label: name, action: action)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityHint(help)
        .accessibilityValue(isOn ? "On" : "Off")
    }
}

/// Project link row.
struct LinkRow: View {
    let icon: String
    let name: String
    let url: URL

    var body: some View {
        Button {
            NSWorkspace.shared.open(url)
        } label: {
            HStack(spacing: 10) {
                IconTile(symbol: icon)

                Text(name)
                    .font(Theme.titleFont)
                    .foregroundStyle(.tint)

                Spacer()

                Image(systemName: "arrow.up.right")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.tertiary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .hoverHighlight()
        // No accessibilityElement(children: .ignore) here: it replaces the
        // Button's element and can drop its button trait and action.
        .accessibilityLabel(name)
        .accessibilityHint("Opens in your browser")
    }
}
