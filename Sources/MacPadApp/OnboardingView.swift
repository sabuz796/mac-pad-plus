import MacPadCore
import SwiftUI

struct OnboardingView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var store: SettingsStore
    @ObservedObject var permission: PermissionGate

    let onFinish: () -> Void
    let onSkip: () -> Void

    @State private var page = 0
    /// The edges used on the Try it page. A check stays once earned.
    @State private var triedEdges: Set<MacPadCore.Edge> = []
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(
        model: AppModel,
        store: SettingsStore,
        permission: PermissionGate,
        onFinish: @escaping () -> Void,
        onSkip: @escaping () -> Void,
        initialPage: Int = 0
    ) {
        self.model = model
        self.store = store
        self.permission = permission
        self.onFinish = onFinish
        self.onSkip = onSkip
        _page = State(initialValue: initialPage)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("MacPad+")
                    .font(.system(.headline, design: .rounded).weight(.semibold))
                Spacer()
                // Hidden, not removed, on the last page, so the header keeps its height.
                Button("Skip", action: onSkip)
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("Skip onboarding")
                    .opacity(page == 4 ? 0 : 1)
                    .disabled(page == 4)
            }
            .padding(20)

            ZStack {
                switch page {
                case 0:
                    welcome
                case 1:
                    permissionPage
                case 2:
                    testPage
                case 3:
                    cornersPage
                default:
                    donePage
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, 32)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: page)

            HStack {
                HStack(spacing: 6) {
                    ForEach(0..<5, id: \.self) { index in
                        Circle()
                            .fill(index == page ? Color.accentColor : Color.secondary.opacity(0.25))
                            .frame(width: 7, height: 7)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Page \(page + 1) of 5")

                Spacer()

                OnboardingPrimaryButton(
                    title: page == 4 ? "Finish" : "Continue",
                    isDefault: true
                ) {
                    if page == 4 {
                        onFinish()
                    } else {
                        page += 1
                    }
                }
            }
            .padding(20)
        }
        .frame(width: 720, height: 480)
        .background(
            reduceTransparency
                ? AnyShapeStyle(Color(nsColor: .windowBackgroundColor))
                : AnyShapeStyle(.regularMaterial)
        )
    }

    private var welcome: some View {
        VStack(spacing: 22) {
            Text("Slide the edges")
                .font(.system(size: 28, weight: .semibold, design: .rounded))
                .multilineTextAlignment(.center)

            TrackpadDemoView()
                .frame(width: 340, height: 200)
                .accessibilityHidden(true)

            Grid(alignment: .leading, horizontalSpacing: 28, verticalSpacing: 6) {
                GridRow {
                    legend("sun.max.fill", "Left edge: brightness", yellow: true)
                    legend("speaker.wave.2.fill", "Right edge: volume")
                }
                GridRow {
                    if model.keyboardAvailable {
                        legend("keyboard", "Top edge: keyboard light")
                    }
                    legend("playpause.fill", "Bottom edge: media")
                }
            }

            Text("The middle of the trackpad works exactly as before.")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 500)
        }
    }

    private func legend(_ symbol: String, _ text: String, yellow: Bool = false) -> some View {
        Label {
            Text(text).foregroundStyle(.secondary)
        } icon: {
            Image(systemName: symbol)
                .foregroundStyle(yellow ? Color(nsColor: .systemYellow) : Color.primary)
        }
        .font(.callout)
    }

    private var permissionPage: some View {
        VStack(spacing: 18) {
            Image(systemName: permission.granted ? "checkmark.shield.fill" : "hand.raised.fill")
                .font(.system(size: 44))
                .foregroundStyle(permission.granted ? appleGreen : Color(nsColor: .systemOrange))
                .accessibilityHidden(true)

            Text(permission.granted ? "Access granted" : "MacPad+ needs Accessibility access")
                .font(.system(size: 24, weight: .semibold, design: .rounded))
                .multilineTextAlignment(.center)

            Text("Corner actions, the media strip, the typing guard and the pointer freeze need it.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 440)
                .fixedSize(horizontal: false, vertical: true)

            if permission.granted {
                Label("You can change this later in System Settings.", systemImage: "checkmark.circle")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                OnboardingPrimaryButton(title: "Open Accessibility Settings") {
                    permission.request()
                }

                Text("Turn on MacPad+ in Privacy & Security > Accessibility. Then come back here.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            // The privacy promise stays, as one quiet line under the action.
            Text("Without it, edge slides still change levels, but the pointer moves while you slide. MacPad+ reads a key combo only when you record one, and never looks at your screen.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 440)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var testPage: some View {
        VStack(spacing: 14) {
            Text("Try it now")
                .font(.system(size: 24, weight: .semibold, design: .rounded))

            Text(model.keyboardAvailable
                ? "Slide one finger up or down each side edge. Pull down from the top middle for the keyboard light. Swipe the bottom middle to skip, or double-tap it to play or pause."
                : "Slide one finger up or down each side edge. Swipe the bottom middle to skip, or double-tap it to play or pause.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            LiveTrackpadView(model: model, settings: store.settings)
                .frame(width: 340, height: 210)

            HStack(spacing: 18) {
                edgeCheck("Left edge", done: triedEdges.contains(.left))
                edgeCheck("Right edge", done: triedEdges.contains(.right))
                if model.keyboardAvailable {
                    edgeCheck("Keyboard light", done: triedEdges.contains(.top))
                }
                edgeCheck("Media", done: triedEdges.contains(.bottom))
            }

            // An error only when the trackpad really cannot be read. The line
            // keeps its height either way, so the page never shifts.
            HStack(spacing: 8) {
                Text(model.lastError ?? "MacPad+ cannot read the trackpad.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button("Try Again") { model.onRetryTrackpad?() }
                    .controlSize(.small)
            }
            .opacity(model.gestureAvailable ? 0 : 1)
            .accessibilityHidden(model.gestureAvailable)
        }
        .onReceive(model.$lastGestureEdge.compactMap { $0 }) { edge in
            triedEdges.insert(edge)
        }
    }

    private func edgeCheck(_ title: String, done: Bool) -> some View {
        HStack(spacing: 5) {
            Image(systemName: done ? "checkmark.circle.fill" : "circle.dashed")
                .foregroundStyle(done ? appleGreen : Color.secondary)
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title), \(done ? "done" : "not tried yet")")
    }

    private var cornersPage: some View {
        VStack(spacing: 18) {
            Text("Double-tap the corners")
                .font(.system(size: 24, weight: .semibold, design: .rounded))

            CornerTutorialView()
                .frame(width: 360, height: 170)

            Text("Double-tap a corner to run its action. Pick one per corner on the Trackpad page in Settings. Twelve actions include Mute, Lock screen, Screenshot, Open app, and Shortcuts. Top-right mutes by default.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 500)
        }
    }

    private var donePage: some View {
        // The check only when setup worked; otherwise the step still missing,
        // with the same one button the menu panel's card gives.
        let ready = model.gestureAvailable && permission.granted
        return VStack(spacing: 16) {
            Image(systemName: ready ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .font(.system(size: 48))
                .foregroundStyle(ready ? appleGreen : Color(nsColor: .systemOrange))
                .accessibilityHidden(true)

            Text(ready ? "You're set" : "Almost set")
                .font(.system(size: 24, weight: .semibold, design: .rounded))

            if !model.gestureAvailable {
                Text("MacPad+ cannot read the trackpad yet.")
                    .foregroundStyle(.secondary)
                Button("Try Again") { model.onRetryTrackpad?() }
                    .controlSize(.large)
            } else if !permission.granted {
                Text("Corner actions, the media strip, the typing guard and the pointer freeze need Accessibility.")
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 420)
                Button("Open Accessibility Settings") { permission.request() }
                    .controlSize(.large)
            }

            Text("MacPad+ lives in the menu bar. Click the icon to see levels, change settings, or quit.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)
        }
    }
}

private struct TrackpadDemoView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sliding = false

    // Scoped to the two dots. A withAnimation in onAppear ran during the
    // window's first layout, so the endless animation also moved other views:
    // the Continue label kept drifting off its capsule.
    private var slide: Animation? {
        reduceMotion ? nil : .easeInOut(duration: 1.6).repeatForever(autoreverses: true)
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                RoundedRectangle(cornerRadius: 22)
                    .fill(Color(nsColor: .controlBackgroundColor))
                    .overlay(
                        RoundedRectangle(cornerRadius: 22)
                            .stroke(Color.primary.opacity(0.08), lineWidth: 1)
                    )

                Capsule()
                    .fill(Color(nsColor: .systemYellow).opacity(0.85))
                    .frame(width: 6, height: proxy.size.height * 0.7)
                    .position(x: 18, y: proxy.size.height / 2)

                Capsule()
                    .fill(Color.primary.opacity(0.85))
                    .frame(width: 6, height: proxy.size.height * 0.7)
                    .position(x: proxy.size.width - 18, y: proxy.size.height / 2)

                Circle()
                    .fill(Color(nsColor: .systemYellow))
                    .frame(width: 18, height: 18)
                    .position(x: 18, y: proxy.size.height * (sliding ? 0.7 : 0.35))
                    .animation(slide, value: sliding)

                Circle()
                    .fill(Color.primary)
                    .frame(width: 18, height: 18)
                    .position(x: proxy.size.width - 18, y: proxy.size.height * (sliding ? 0.3 : 0.65))
                    .animation(slide, value: sliding)
            }
        }
        .onAppear {
            guard !reduceMotion else { return }
            sliding = true
        }
    }
}

/// The system bordered-prominent button drew its label outside its capsule in
/// the live onboarding window. This draws both in one SwiftUI view.
private struct OnboardingPrimaryButton: View {
    let title: String
    var isDefault = false
    let action: () -> Void

    var body: some View {
        if isDefault {
            base.keyboardShortcut(.defaultAction)
        } else {
            base
        }
    }

    private var base: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .frame(minHeight: 30)
                .background(Capsule().fill(Color.accentColor))
                .contentShape(Capsule())
        }
        .buttonStyle(OnboardingPrimaryButtonStyle())
        .accessibilityLabel(title)
    }
}

private struct OnboardingPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}
