import MacPadCore
import SwiftUI

struct MenuBarView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var store: SettingsStore

    let onToggle: (Bool) -> Void
    let onSettings: () -> Void
    let onQuit: () -> Void

    private var enabledBinding: Binding<Bool> {
        Binding(
            get: { model.isEnabled },
            set: { onToggle($0) }
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header

            LevelCard(brightness: model.brightness, volume: model.volume)

            if !model.gestureAvailable || !model.permissionGranted {
                warnings
            }

            features

            Footer
        }
        .padding(16)
        .frame(width: 320)
        .tint(appleGreen)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(.regularMaterial)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.10), lineWidth: 1)
        )
        .clipShape(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
        )
    }

    private var header: some View {
        HStack(spacing: 8) {
            RailMark()

            Text("MacPad+")
                .font(.system(.headline, design: .rounded).weight(.semibold))

            Text(model.isEnabled ? "On" : "Off")
                .font(.caption)
                .foregroundStyle(model.isEnabled ? appleGreen : Color.secondary)
                .accessibilityLabel("MacPad+ is \(model.isEnabled ? "on" : "off")")

            Spacer()

            MenuSwitch(isOn: model.isEnabled, label: "Enable MacPad+") {
                onToggle(!model.isEnabled)
            }
        }
    }

    @ViewBuilder
    private var warnings: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !model.gestureAvailable {
                Label(
                    model.lastError ?? "Trackpad input is unavailable.",
                    systemImage: "exclamationmark.triangle.fill"
                )
                .font(.caption)
                .foregroundStyle(warningOrange)
                .fixedSize(horizontal: false, vertical: true)
            }

            if !model.permissionGranted {
                HStack(spacing: 6) {
                    Label(
                        "Accessibility is off. The typing guard and media keys need it.",
                        systemImage: "hand.raised.fill"
                    )
                    .font(.caption)
                    .foregroundStyle(warningOrange)
                    .fixedSize(horizontal: false, vertical: true)

                    Spacer(minLength: 0)

                    Button("Enable") {
                        model.onRequestPermission?()
                    }
                    .buttonStyle(.borderless)
                    .font(.caption)
                    .foregroundStyle(.tint)
                    .hoverHighlight(radius: 5)
                }

                if model.permissionRequested {
                    Text("Turn on MacPad+ in the list. This panel updates by itself.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var features: some View {
        VStack(spacing: 2) {
            featureRow(
                icon: "textformat",
                name: "Typing guard",
                help: "Edge slides are ignored for 0.8 seconds after a key press.",
                isOn: true,
                disabled: true
            )
            .opacity(0.5)

            Divider()
                .opacity(0.6)

            featureRow(
                icon: "forward.fill",
                name: "Media strip",
                help: "Bottom edge: swipe to skip a track, double-tap to play or pause.",
                toggle: $store.settings.mediaStripEnabled
            )
        }
    }

    private func featureRow(
        icon: String,
        name: String,
        help: String = "",
        toggle: Binding<Bool>? = nil,
        isOn: Bool = false,
        disabled: Bool = false
    ) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 16)

            HStack(spacing: 4) {
                Text(name)
                    .font(.callout)
                if !help.isEmpty {
                    InfoBadge(text: help)
                }
            }

            Spacer()

            if let toggle {
                MenuSwitch(isOn: toggle.wrappedValue, label: name) {
                    toggle.wrappedValue.toggle()
                }
            } else {
                Text("Always on")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 5)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityHint(help)
        .accessibilityValue(disabled ? "Always on" : (toggle?.wrappedValue ?? false ? "On" : "Off"))
    }

    private var Footer: some View {
        HStack {
            Button("Settings…", action: onSettings)
                .buttonStyle(.borderless)
                .foregroundStyle(.tint)
                .hoverHighlight(radius: 5)

            Spacer()

            Button("Quit", action: onQuit)
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
                .hoverHighlight(radius: 5)
        }
        .font(.callout)
    }
}
