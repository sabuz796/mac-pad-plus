import Foundation

public struct TouchSample: Equatable, Sendable {
    public enum Phase: Int, Sendable {
        case began = 1
        case moved = 2
        case ended = 3
        case cancelled = 4
    }

    public var id: Int32
    public var phase: Phase
    public var x: Float
    public var y: Float
    public var minorAxis: Float
    public var majorAxis: Float
    public var timestamp: Double

    public init(
        id: Int32,
        phase: Phase,
        x: Float,
        y: Float,
        minorAxis: Float = 0,
        majorAxis: Float = 0,
        timestamp: Double
    ) {
        self.id = id
        self.phase = phase
        self.x = x
        self.y = y
        self.minorAxis = minorAxis
        self.majorAxis = majorAxis
        self.timestamp = timestamp
    }
}

public struct TouchFrame: Sendable {
    public var samples: [TouchSample]
    public var timestamp: Double

    public init(samples: [TouchSample], timestamp: Double) {
        self.samples = samples
        self.timestamp = timestamp
    }
}
