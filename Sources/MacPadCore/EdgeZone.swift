import CoreGraphics

public enum Edge: String, CaseIterable, Codable, Hashable, Sendable {
    case left
    case right
    case top
    case bottom
}

public enum Corner: String, CaseIterable, Codable, Hashable, Sendable {
    case topLeft
    case topRight
    case bottomLeft
    case bottomRight

    public var displayName: String {
        switch self {
        case .topLeft: return "Top left"
        case .topRight: return "Top right"
        case .bottomLeft: return "Bottom left"
        case .bottomRight: return "Bottom right"
        }
    }
}

public enum ActiveArea: String, CaseIterable, Codable, Hashable, Sendable {
    case full
    case lowerThreeQuarters
    case lowerHalf
    case lowerQuarter

    public var maxY: Float {
        switch self {
        case .full: return 1
        case .lowerThreeQuarters: return 0.75
        case .lowerHalf: return 0.5
        case .lowerQuarter: return 0.25
        }
    }

    public var displayName: String {
        switch self {
        case .full: return "Full edge"
        case .lowerThreeQuarters: return "Lower 3/4"
        case .lowerHalf: return "Lower 1/2"
        case .lowerQuarter: return "Lower 1/4"
        }
    }
}

public struct EdgeZone: Equatable, Sendable {
    public var width: Float
    public var activeArea: ActiveArea
    public var cornerSize: Float

    public init(width: Float = 0.05, activeArea: ActiveArea = .full, cornerSize: Float = 0.08) {
        self.width = width
        self.activeArea = activeArea
        self.cornerSize = cornerSize
    }

    public func edge(at point: CGPoint) -> Edge? {
        let x = Float(point.x)
        let y = Float(point.y)

        if x <= width, y <= activeArea.maxY {
            return .left
        }
        if x >= 1 - width, y <= activeArea.maxY {
            return .right
        }
        if y >= 1 - width {
            return .top
        }
        if y <= width {
            return .bottom
        }
        return nil
    }

    public func corner(at point: CGPoint) -> Corner? {
        let x = Float(point.x)
        let y = Float(point.y)
        let inLeft = x <= cornerSize
        let inRight = x >= 1 - cornerSize
        let inTop = y >= 1 - cornerSize
        let inBottom = y <= cornerSize

        if inLeft, inTop { return .topLeft }
        if inRight, inTop { return .topRight }
        if inLeft, inBottom { return .bottomLeft }
        if inRight, inBottom { return .bottomRight }
        return nil
    }
}
