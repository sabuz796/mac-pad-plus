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
                warningCard(
                    symbol: "exclamationmark.triangle.fill",
                    title: "Trackpad input is unavailable",
                    detail: model.lastError
                )
            }

            if !model.permissionGranted {
                warningCard(
                    symbol: "hand.raised.fill",
                    title: "Accessibility is off",
                    detail: model.permissionRequested
                        ? "Turn on MacPad+ in the list. This panel updates by itself."
                        : "The typing guard and media keys need it."
                ) {
                    Button("Open System Settings") {
                        model.onRequestPermission?()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
        }
    }

    // Orange marks only the icon; the text stays primary and secondary so
    // it keeps full contrast in both appearances.
    private func warningCard(
        symbol: String,
        title: String,
        detail: String?,
        @ViewBuilder action: () -> some View = { EmptyView() }
    ) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(warningOrange)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.callout.weight(.semibold))
                if let detail {
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                action()
                    .padding(.top, 3)
            }

            Spacer(minLength: 0)
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                .fill(Theme.surface)
        )
    }

    private var features: some View {
        VStack(spacing: 2) {
            featureRow(
                name: "Typing guard",
                help: "Edge slides are ignored for 0.8 seconds after a key press.",
                // The guard sees key presses only with Accessibility. The
                // card above already says why, so the row just reads Off.
                status: model.permissionGranted ? "Always on" : "Off"
            )
        }
    }

    private func featureRow(
        name: String,
        help: String = "",
        status: String
    ) -> some View {
        HStack(spacing: 8) {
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
        VStack(spacing: 6) {
            Divider()

            VStack(spacing: 2) {
                PanelMenuRow(title: "Settings…", shortcut: "⌘,", action: onSettings)
                PanelMenuRow(title: "Quit MacPad+", shortcut: "⌘Q", action: onQuit)
            }
        }
    }
}

/// A full-width row in the menu style. The hover fill reaches past the
/// text into the panel's padding, so the text lines up with the rows above.
private struct PanelMenuRow: View {
    let title: String
    let shortcut: String
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack {
                Text(title)
                Spacer()
                // A hint only: the panel does not handle these keys itself.
                Text(shortcut)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
            .font(.callout)
            .padding(.horizontal, 8)
            .frame(height: 28)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Color.primary.opacity(hovering ? 0.08 : 0))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, -8)
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.12), value: hovering)
        .accessibilityLabel(title)
    }
}
