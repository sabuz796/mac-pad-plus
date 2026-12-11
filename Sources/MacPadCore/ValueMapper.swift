import Foundation

public struct ValueMapper: Sendable {
    public var segments: Int
    public var sensitivity: Float

    public init(segments: Int = 16, sensitivity: Float = 1.4) {
        self.segments = max(segments, 1)
        self.sensitivity = sensitivity
    }

    public func value(start: Float, delta: Float, fine: Bool) -> Float {
        let scale: Float = fine ? 0.35 : 1
        return min(max(start + delta * sensitivity * scale, 0), 1)
    }

    /// A finger cannot reliably reach the very rim of the pad.
    public static let edgeMargin: Float = 0.03

    /// The level for a finger at `y` on a side edge: the active area is the
    /// whole range, bottom 0 and top full, so a spot always means one level.
    public func position(y: Float, activeHeight: Float) -> Float {
        let low = Self.edgeMargin
        let high = max(activeHeight - Self.edgeMargin, low + 0.05)
        return min(max((y - low) / (high - low), 0), 1)
    }

    public func quantized(_ value: Float, steps: Int) -> Float {
        let count = Float(max(steps, 1))
        return (value * count).rounded() / count
    }

    /// Maps a pull down from the top edge to a backlight level. A slide that
    /// starts at the inner border of the edge loses the edge width and the
    /// warm-up distance, so full is set at the longest pull every slide can reach.
    public func keyboardLevel(delta: Float, edgeWidth: Float, warmupDistance: Float) -> Float {
        min(max(-delta / (1 - edgeWidth - warmupDistance), 0), 1)
    }

    public func segment(_ value: Float) -> Int {
        min(max(Int((value * Float(segments)).rounded()), 0), segments)
    }
}
