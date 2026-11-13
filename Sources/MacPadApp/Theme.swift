import SwiftUI

/// Shared visual tokens. Every screen reads these; colours and radii live here.
enum Theme {
    static let panelRadius: CGFloat = 14
    static let cardRadius: CGFloat = 12

    static let surface = Color.primary.opacity(0.05)

    static let valueFont = Font.system(size: 26, weight: .semibold, design: .rounded)
    static let unitFont = Font.system(size: 12, weight: .semibold, design: .rounded)
    static let labelFont = Font.system(size: 11, weight: .medium)
}

enum Motion {
    static let snap = Animation.easeOut(duration: 0.16)
    static let glide = Animation.spring(response: 0.3, dampingFraction: 0.88)
    static let knob = Animation.spring(response: 0.22, dampingFraction: 0.8)
}
