import MacPadCore
import SwiftUI

struct TrackpadMapView: View {
    let edgeWidth: Float
    let activeArea: ActiveArea
    let swapSides: Bool
    let mediaStrip: Bool
    let keyboardEdge: Bool

    private var leftTint: Color {
        swapSides ? Color.primary : Color(nsColor: .systemYellow)
    }

    private var rightTint: Color {
        swapSides ? Color(nsColor: .systemYellow) : Color.primary
    }

    var body: some View {
        GeometryReader { proxy in
            let rail = max(6, proxy.size.width * CGFloat(edgeWidth))
            let usableHeight = max(20, proxy.size.height - 16)
            let railHeight = usableHeight * CGFloat(activeArea.maxY)

            ZStack {
                RoundedRectangle(cornerRadius: 18)
                    .fill(Color(nsColor: .controlBackgroundColor))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18)
                            .stroke(Color.primary.opacity(0.08), lineWidth: 1)
                    )

                // Keyboard backlight is a light level, so it shares brightness's yellow.
                Capsule()
                    .fill(keyboardEdge ? Color(nsColor: .systemYellow) : Color.secondary.opacity(0.18))
                    .frame(height: 4)
                    .padding(.horizontal, keyboardEdge ? cornerInset(proxy.size.width) : 20)
                    .frame(maxHeight: .infinity, alignment: .top)
                    .padding(.top, 8)

                Capsule()
                    .fill(mediaStrip ? Color.accentColor : Color.secondary.opacity(0.18))
                    .frame(height: 4)
                    .padding(.horizontal, mediaStrip ? cornerInset(proxy.size.width) : 20)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, 8)

                RoundedRectangle(cornerRadius: rail / 2)
                    .fill(
                        LinearGradient(
                            colors: [leftTint.opacity(0.95), leftTint.opacity(0.35)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: rail, height: railHeight)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                    .padding(.leading, 8)
                    .padding(.bottom, 8)

                RoundedRectangle(cornerRadius: rail / 2)
                    .fill(
                        LinearGradient(
                            colors: [rightTint.opacity(0.95), rightTint.opacity(0.35)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: rail, height: railHeight)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    .padding(.trailing, 8)
                    .padding(.bottom, 8)
            }
        }
        .frame(height: 170)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Trackpad edge map")
        .accessibilityValue(
            "Left edge \(swapSides ? "volume" : "brightness"), right edge \(swapSides ? "brightness" : "volume")"
                + (keyboardEdge ? ", top edge keyboard backlight" : "")
                + (mediaStrip ? ", bottom edge media" : "")
        )
    }

    /// The corners keep their own zone, so a top or bottom strip stops short of them.
    private func cornerInset(_ width: CGFloat) -> CGFloat {
        width * CGFloat(EdgeZone().cornerSize) + 8
    }

}
