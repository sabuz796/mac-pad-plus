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

    public func quantized(_ value: Float, steps: Int) -> Float {
        let count = Float(max(steps, 1))
        return (value * count).rounded() / count
    }

    /// The keyboard light from a pull at the top edge, moved from `start`.
    /// `rise` is how far the finger is above where the slide locked: below
    /// is brighter at the side edges' rate. Above, `room` is all the pad left
    /// up to its rim, so the rate grows until the rim is off.
    public func keyboardLevel(start: Float, rise: Float, room: Float) -> Float {
        let rate = rise > 0 ? max(sensitivity, start / max(room, 0.02)) : sensitivity
        return min(max(start - rise * rate, 0), 1)
    }

    public func segment(_ value: Float) -> Int {
        min(max(Int((value * Float(segments)).rounded()), 0), segments)
    }
}
