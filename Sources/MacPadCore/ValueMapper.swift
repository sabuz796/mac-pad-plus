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

    public func segment(_ value: Float) -> Int {
        min(max(Int((value * Float(segments)).rounded()), 0), segments)
    }
}
