import MacPadCore
import SwiftUI

/// The Settings map with rulers (design B). Each ruler uses the rail's own
/// scale, so its ticks, the active-area bracket and the live level mark line
/// up with the rail and the handles. A measure under the map shows Edge width.
struct RulerMap: View {
    @ObservedObject var model: AppModel
    @ObservedObject var store: SettingsStore
    @Binding var selection: PadPart?
    let cornerEditor: (Corner) -> AnyView

    static let mapSize = CGSize(width: 340, height: 210)
    private static let rulerWidth: CGFloat = 38

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let settings = store.settings
        VStack(spacing: 6) {
            HStack(spacing: 0) {
                ruler(leading: true, level: level(brightness: !settings.swapSides), tint: tint(brightness: !settings.swapSides))
                LiveTrackpadView(
                    model: model,
                    settings: settings,
                    selection: $selection,
                    cornerEditor: cornerEditor,
                    activeHeight: $store.settings.activeHeight,
                    edgeWidth: $store.settings.edgeWidth
                )
                .frame(width: Self.mapSize.width, height: Self.mapSize.height)
                ruler(leading: false, level: level(brightness: settings.swapSides), tint: tint(brightness: settings.swapSides))
            }
            widthMeasure
        }
    }

    // MARK: Parts

    private func ruler(leading: Bool, level: Float, tint: Color) -> some View {
        let height = Self.mapSize.height
        let share = CGFloat(store.settings.activeHeight)
        let inner: CGFloat = leading ? Self.rulerWidth - 4 : 4
        let percent = Int((share * 100).rounded())

        return ZStack {
            ForEach([0, 25, 50, 75, 100], id: \.self) { tick in
                let y = Self.railY(CGFloat(tick) / 100, height: height)
                Rectangle()
                    .fill(Color.primary.opacity(0.3))
                    .frame(width: 6, height: 1)
                    .position(x: leading ? inner - 9 : inner + 9, y: y)
                Text("\(tick)")
                    .font(.system(size: 9, weight: .medium).monospacedDigit())
                    .foregroundStyle(.tertiary)
                    .position(x: leading ? inner - 22 : inner + 22, y: y)
            }

            // The active area: from the bottom of the edge to the handle.
            let top = Self.railY(share, height: height)
            let bottom = Self.railY(0, height: height)
            Capsule()
                .fill(Color.accentColor)
                .frame(width: 3, height: bottom - top)
                .position(x: inner - (leading ? 1.5 : -1.5), y: (top + bottom) / 2)
            Text(percent >= 100 ? "Full" : "\(percent)%")
                .font(.system(size: 9, weight: .semibold).monospacedDigit())
                .foregroundStyle(Color.accentColor)
                .position(x: leading ? inner - 22 : inner + 22, y: max(top - 10, 6))

            // Live: where the level sits on the rail, so a key press or a
            // slide moves this mark with the rail fill.
            Image(systemName: leading ? "arrowtriangle.right.fill" : "arrowtriangle.left.fill")
                .font(.system(size: 8))
                .foregroundStyle(tint)
                .position(x: leading ? inner - 6 : inner + 6, y: Self.railY(share * CGFloat(min(max(level, 0), 1)), height: height))
                .animation(reduceMotion ? nil : Motion.glide, value: level)
        }
        .frame(width: Self.rulerWidth, height: height)
        .animation(reduceMotion ? nil : Motion.glide, value: share)
        .accessibilityHidden(true)
    }

    private var widthMeasure: some View {
        let width = Self.mapSize.width * CGFloat(store.settings.edgeWidth)
        let percent = Int((store.settings.edgeWidth * 100).rounded())
        return HStack(spacing: 6) {
            ZStack {
                Rectangle().fill(Color.accentColor).frame(height: 1.5)
                HStack {
                    Rectangle().fill(Color.accentColor).frame(width: 1.5, height: 9)
                    Spacer(minLength: 0)
                    Rectangle().fill(Color.accentColor).frame(width: 1.5, height: 9)
                }
            }
            .frame(width: width, height: 9)
            Text("Edge width \(percent)%")
                .font(.caption.monospacedDigit())
                .foregroundStyle(Color.accentColor)
            Spacer(minLength: 0)
        }
        // Starts under the map's left edge, so the measure matches the zone.
        .padding(.leading, Self.rulerWidth)
        .frame(width: Self.mapSize.width + 2 * Self.rulerWidth)
        .animation(reduceMotion ? nil : Motion.glide, value: width)
        .accessibilityHidden(true)
    }

    // MARK: Helpers

    /// The rail's scale: 0 at its bottom, 1 at the top of the full edge.
    static func railY(_ share: CGFloat, height: CGFloat) -> CGFloat {
        let inset: CGFloat = 8
        return height - inset - (height - 2 * inset) * share
    }

    private func level(brightness: Bool) -> Float {
        brightness ? model.brightness : (model.volumeMuted ? 0 : model.volume)
    }

    private func tint(brightness: Bool) -> Color {
        brightness ? Color(nsColor: .systemYellow) : Color.primary
    }
}
