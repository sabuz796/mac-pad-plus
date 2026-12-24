import AppKit
import MacPadCore
import SwiftUI

/// A corner action as a colored tile with a white glyph: a circle on the
/// trackpad map, a rounded square in the action list. No action is gray.
/// Open app shows the icon of the app at `appPath` instead, if it is there.
struct ActionBadge: View {
    let action: CornerAction?
    var isRound = false
    var appPath = ""

    var body: some View {
        if action == .openApp, FileManager.default.fileExists(atPath: appPath) {
            // App icons have a clear margin, so 26 pt looks as big as the 22 pt tiles.
            Image(nsImage: NSWorkspace.shared.icon(forFile: appPath))
                .resizable()
                .frame(width: 26, height: 26)
                .frame(width: 22, height: 22)
                .accessibilityHidden(true)
        } else {
            tile
        }
    }

    private var tile: some View {
        let shape = RoundedRectangle(cornerRadius: isRound ? 11 : 6.5, style: isRound ? .circular : .continuous)
        return ZStack {
            shape.fill(LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom))
            shape.strokeBorder(
                LinearGradient(colors: [.white.opacity(0.45), .white.opacity(0.05)], startPoint: .top, endPoint: .bottom),
                lineWidth: 0.75
            )
            Image(systemName: action?.symbolName ?? "minus.circle")
                .font(.system(size: isWide ? 9 : 10.5, weight: .semibold))
                .foregroundStyle(.white)
        }
        .frame(width: 22, height: 22)
        .shadow(color: .black.opacity(0.25), radius: 1, y: 0.5)
        .accessibilityHidden(true)
    }

    /// These glyphs are wider than the rest at the same point size.
    private var isWide: Bool {
        switch action {
        case .screenSaver, .showDesktop, .missionControl, .keyCombo: return true
        default: return false
        }
    }

    /// Top and bottom of the gradient. White on the middle of each pair has a
    /// contrast of at least 3:1.
    private var colors: [Color] {
        switch action {
        case nil: return [rgb(0x92969E), rgb(0x62676F)]
        case .mute: return [rgb(0xFF6FA3), rgb(0xD81E6B)]
        case .lock: return [rgb(0xF59A17), rgb(0xC25400)]
        case .sleepDisplay: return [rgb(0x8F86FF), rgb(0x4A3BD9)]
        case .screenshot: return [rgb(0x22B8A6), rgb(0x087A82)]
        case .shortcut: return [rgb(0xF07BFA), rgb(0xA21CBF)]
        case .keyCombo: return [rgb(0x8C9BB5), rgb(0x4C5A73)]
        case .muteMicrophone: return [rgb(0xFF7A73), rgb(0xD42A34)]
        case .nextOutput: return [rgb(0xF58550), rgb(0xBF4218)]
        case .missionControl: return [rgb(0x5FA3FF), rgb(0x1D57E0)]
        case .screenSaver: return [rgb(0xC993FF), rgb(0x7A35E0)]
        case .showDesktop: return [rgb(0x3DBE68), rgb(0x0F7F3B)]
        case .openApp: return [rgb(0x2FAEEB), rgb(0x0867BC)]
        }
    }

    private func rgb(_ hex: UInt32) -> Color {
        Color(
            red: Double(hex >> 16 & 0xFF) / 255,
            green: Double(hex >> 8 & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}
