import MacPadCore
import SwiftUI

struct MenuBarView: View {
    @ObservedObject var model: AppModel

    let onToggle: (Bool) -> Void
    let onSettings: () -> Void
    let onQuit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header

            LevelCard(brightness: model.brightness, volume: model.volume)

            if !model.gestureAvailable || !model.permissionGranted {
                warnings
            }

            features

            footer
        }
        .padding(16)
        .frame(width: 320)
        .tint(appleGreen)
        .background(
            RoundedRectangle(cornerRadius: Theme.panelRadius, style: .continuous)
                .fill(.regularMaterial)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.panelRadius, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.10), lineWidth: 1)
        )
        .clipShape(
            RoundedRectangle(cornerRadius: Theme.panelRadius, style: .continuous)
        )
    }

    private var header: some View {
        HStack(spacing: 8) {
            RailMark()

            Text("MacPad+")
                .font(.system(.headline, design: .rounded).weight(.semibold))

            statusPill

            Spacer()

            MenuSwitch(isOn: model.isEnabled, label: "Enable MacPad+") {
                onToggle(!model.isEnabled)
            }
        }
    }

    private var statusPill: some View {
        Text(model.isEnabled ? "On" : "Off")
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(model.isEnabled ? appleGreen : Color.secondary)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(
                Capsule().fill((model.isEnabled ? appleGreen : Color.secondary).opacity(0.14))
            )
            .accessibilityLabel("MacPad+ is \(model.isEnabled ? "on" : "off")")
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
                // The guard sees key presses only with Accessibility.
                status: model.permissionGranted ? "Always on" : "Needs Accessibility"
            )
            .opacity(0.5)
        }
    }

    private func featureRow(
        icon: String,
        name: String,
        help: String = "",
        status: String
    ) -> some View {
        HStack(spacing: 8) {
            IconTile(symbol: icon, tint: .secondary)

            HStack(spacing: 4) {
                Text(name)
                    .font(.callout)
                if !help.isEmpty {
                    InfoBadge(text: help)
                }
            }

            Spacer()

            Text(status)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 5)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityHint(help)
        .accessibilityValue(status)
    }

    private var footer: some View {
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
