import MacPadCore
import SwiftUI

/// A short loop that shows the corner double-tap and its HUD confirmation.
struct CornerTutorialView: View {
    var action: CornerAction = .mute

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var phase = Phase.idle

    private enum Phase {
        case idle
        case reach
        case tapOne
        case tapTwo
        case fired
    }

    var body: some View {
        GeometryReader { proxy in
            let corner = CGPoint(x: proxy.size.width - 22, y: 22)
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color(nsColor: .underPageBackgroundColor))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(Color.primary.opacity(0.10), lineWidth: 1)
                    )

                cornerMark.position(x: 22, y: 22)
                cornerMark.position(x: proxy.size.width - 22, y: 22)
                cornerMark.position(x: 22, y: proxy.size.height - 22)
                cornerMark.position(x: proxy.size.width - 22, y: proxy.size.height - 22)

                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(appleGreen.opacity(phase == .fired ? 0.30 : 0))
                    .frame(width: 40, height: 40)
                    .position(corner)

                if phase == .tapOne || phase == .tapTwo {
                    PulseRing().id(phase).position(corner)
                }

                Circle()
                    .fill(Color.primary.opacity(0.85))
                    .frame(width: 12, height: 12)
                    .position(phase == .idle
                              ? CGPoint(x: proxy.size.width * 0.5, y: proxy.size.height * 0.58)
                              : corner)
                    .opacity(phase == .idle ? 0 : 1)

                HStack(spacing: 6) {
                    Image(systemName: action.symbolName)
                        .font(.system(size: 11, weight: .semibold))
                    Text(hudLabel)
                        .font(.system(size: 11, weight: .semibold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Capsule().fill(Color.black.opacity(0.82)))
                .opacity(phase == .fired ? 1 : 0)
                .offset(y: proxy.size.height * 0.26)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Corner double-tap: the HUD shows \(hudLabel).")
        .task { await play() }
    }

    private var cornerMark: some View {
        RoundedRectangle(cornerRadius: 5, style: .continuous)
            .fill(Color.secondary.opacity(0.18))
            .frame(width: 14, height: 14)
    }

    private var hudLabel: String {
        switch action {
        case .mute: return "Muted"
        case .lock: return "Locked"
        case .sleepDisplay: return "Sleeping"
        case .screenshot: return "Screenshot"
        case .shortcut: return "Shortcut"
        case .keyCombo: return "Key combo"
        case .muteMicrophone: return "Mic muted"
        case .nextOutput: return "Next output"
        case .missionControl: return "Mission Control"
        case .screenSaver: return "Screen saver"
        case .playPause: return "Play/Pause"
        case .nextTrack: return "Next track"
        case .previousTrack: return "Previous track"
        }
    }

    private func play() async {
        guard !reduceMotion else {
            phase = .fired
            return
        }
        while !Task.isCancelled {
            phase = .idle
            try? await Task.sleep(for: .milliseconds(450))
            withAnimation(.easeOut(duration: 0.22)) { phase = .reach }
            try? await Task.sleep(for: .milliseconds(500))
            withAnimation(.easeOut(duration: 0.10)) { phase = .tapOne }
            try? await Task.sleep(for: .milliseconds(280))
            withAnimation(.easeOut(duration: 0.10)) { phase = .tapTwo }
            try? await Task.sleep(for: .milliseconds(320))
            withAnimation(.easeOut(duration: 0.20)) { phase = .fired }
            try? await Task.sleep(for: .milliseconds(1600))
        }
    }
}

/// One tap ripple. A new instance per tap restarts the animation.
private struct PulseRing: View {
    @State private var expanded = false

    var body: some View {
        Circle()
            .stroke(appleGreen, lineWidth: 1.5)
            .frame(width: 22, height: 22)
            .scaleEffect(expanded ? 2.0 : 0.7)
            .opacity(expanded ? 0 : 0.7)
            .onAppear {
                withAnimation(.easeOut(duration: 0.4)) { expanded = true }
            }
    }
}
