import SwiftUI

/// Shared visual tokens. Every screen reads these; colours and radii live here.
enum Theme {
    static let panelRadius: CGFloat = 14
    static let cardRadius: CGFloat = 12
    static let tileRadius: CGFloat = 8
    static let tileSize: CGFloat = 28

    static let surface = Color.primary.opacity(0.05)

    static let valueFont = Font.system(size: 26, weight: .semibold, design: .rounded)
    static let unitFont = Font.system(size: 12, weight: .semibold, design: .rounded)
    static let titleFont = Font.system(size: 13, weight: .semibold)
    static let labelFont = Font.system(size: 11, weight: .medium)
}

enum Motion {
    static let snap = Animation.easeOut(duration: 0.16)
    static let glide = Animation.spring(response: 0.3, dampingFraction: 0.88)
    static let knob = Animation.spring(response: 0.22, dampingFraction: 0.8)
}

/// The rounded tile that carries a row's symbol.
struct IconTile: View {
    let symbol: String
    var tint: Color = appleGreen

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: Theme.tileSize, height: Theme.tileSize)
            .background(
                RoundedRectangle(cornerRadius: Theme.tileRadius, style: .continuous)
                    .fill(tint.opacity(0.14))
            )
    }
}
