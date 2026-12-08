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

    /// Pick-up rule for the backlight slide. Every slide starts at 0, so
    /// following at once would drop the backlight. The slide follows only
    /// after the finger's step reaches the current step, then keeps following.
    public func keyboardFollows(step: Int, currentStep: Int, pickedUp: Bool) -> Bool {
        pickedUp || step >= currentStep
    }

    public func segment(_ value: Float) -> Int {
        min(max(Int((value * Float(segments)).rounded()), 0), segments)
    }
}
