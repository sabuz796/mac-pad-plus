import MacPadCore
import SwiftUI

struct MenuBarView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var store: SettingsStore

    let onToggle: (Bool) -> Void
    let onSettings: () -> Void
    let onQuit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header

            LiveTrackpadView(model: model, settings: store.settings)
                .frame(width: 288, height: 178)
                .opacity(model.isEnabled ? 1 : 0.4)

            if SetupCard.isNeeded(model) {
                SetupCard(model: model)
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

    private var features: some View {
        VStack(spacing: 2) {
            featureRow(
                name: "Typing guard",
                help: "Edge slides are ignored for 0.8 seconds after a key press.",
                // The guard sees key presses only with Accessibility, and does
                // nothing while MacPad+ is off. The card above says why.
                status: model.isEnabled && model.permissionGranted ? "Always on" : "Off"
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
                PanelMenuRow(title: "Settings…", action: onSettings)
                PanelMenuRow(title: "Quit MacPad+", action: onQuit)
            }
        }
    }
}

/// A full-width row in the menu style. The hover fill reaches past the
/// text into the panel's padding, so the text lines up with the rows above.
private struct PanelMenuRow: View {
    let title: String
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack {
                // No ⌘ hints: the panel never becomes key, so the keys would
                // reach the app in front, not MacPad+.
                Text(title)
                Spacer()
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

/// One card for both setup steps. It names the step that blocks and
/// gives the one button that fixes it. The panel and Settings > Trackpad
/// show it, so the step is in view wherever the user looks.
struct SetupCard: View {
    @ObservedObject var model: AppModel

    static func isNeeded(_ model: AppModel) -> Bool {
        !model.gestureAvailable || !model.permissionGranted
    }

    var body: some View {
        let trackpadReady = model.gestureAvailable
        let detail: String
        if !trackpadReady {
            detail = model.lastError ?? "MacPad+ cannot read the trackpad."
        } else if model.permissionRequested {
            // After an update macOS keeps the switch on for the old build, and
            // turning it off and on does not help.
            detail = "Turn on MacPad+ under Privacy & Security > Accessibility. Already on? Remove it with − and add it again."
        } else {
            detail = "Corner actions, the media strip, the typing guard and the pointer freeze need Accessibility."
        }

        // Orange marks only the icon; the text stays primary and secondary so
        // it keeps full contrast in both appearances.
        return HStack(alignment: .top, spacing: 8) {
            Image(systemName: trackpadReady ? "hand.raised.fill" : "exclamationmark.triangle.fill")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color(nsColor: .systemOrange))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                Text(trackpadReady ? "Finish setup" : "Trackpad unavailable")
                    .font(.callout.weight(.semibold))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                // No user step fixes the hardware, so the steps show only when
                // the trackpad reads.
                if trackpadReady {
                    HStack(spacing: 10) {
                        setupStep(1, "Trackpad", done: trackpadReady)
                        setupStep(2, "Accessibility", done: model.permissionGranted)
                    }
                    .padding(.top, 2)
                }

                Group {
                    if trackpadReady {
                        Button("Open Accessibility Settings") {
                            model.onRequestPermission?()
                        }
                    } else {
                        Button("Try Again") {
                            model.onRetryTrackpad?()
                        }
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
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

    // Numbered, not empty circles, so the steps don't read as radio buttons.
    private func setupStep(_ number: Int, _ name: String, done: Bool) -> some View {
        HStack(spacing: 4) {
            Image(systemName: done ? "checkmark.circle.fill" : "\(number).circle")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(done ? appleGreen : Color.secondary)
            Text(name)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name), \(done ? "done" : "not done")")
    }
}
