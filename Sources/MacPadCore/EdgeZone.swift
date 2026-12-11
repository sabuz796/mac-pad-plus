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

    /// The lowest active height the map handle allows; below it a side slide has no room.
    public static let minimumHeight: Float = 0.2

    /// The preset this height matches, or nil for a height dragged on the map.
    public static func preset(for height: Float) -> ActiveArea? {
        allCases.first { abs($0.maxY - height) < 0.005 }
    }

    /// Clamps a dragged height and pulls it onto a preset within 3%, so the
    /// presets are easy to hit with the handle.
    public static func snap(_ height: Float) -> Float {
        let clamped = min(max(height, minimumHeight), 1)
        if let near = allCases.first(where: { abs($0.maxY - clamped) < 0.03 }) {
            return near.maxY
        }
        return (clamped * 100).rounded() / 100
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

/// How much of the top or bottom edge works, centered: the ends do nothing.
public enum StripArea: String, CaseIterable, Hashable, Sendable {
    case full
    case middleThreeQuarters
    case middleHalf

    /// Below this a swipe has no room.
    public static let minimumWidth: Float = 0.25

    public var share: Float {
        switch self {
        case .full: return 1
        case .middleThreeQuarters: return 0.75
        case .middleHalf: return 0.5
        }
    }

    public var displayName: String {
        switch self {
        case .full: return "Full edge"
        case .middleThreeQuarters: return "Middle 3/4"
        case .middleHalf: return "Middle 1/2"
        }
    }

    /// The preset this share matches, or nil for one edited by hand.
    public static func preset(for share: Float) -> StripArea? {
        allCases.first { abs($0.share - share) < 0.005 }
    }
}

public struct EdgeZone: Equatable, Sendable {
    public var width: Float
    /// Share of each side edge, from the bottom, where a slide can start.
    public var activeHeight: Float
    public var cornerSize: Float
    /// Share of the top and the bottom edge, centered, that works.
    public var topActiveWidth: Float
    public var bottomActiveWidth: Float
    /// The edge that swipes and double-taps media; the other of top and
    /// bottom slides the keyboard light (Swap top and bottom).
    public var mediaEdge: Edge

    public init(
        width: Float = 0.05,
        activeHeight: Float = 1,
        cornerSize: Float = 0.08,
        topActiveWidth: Float = 1,
        bottomActiveWidth: Float = 1,
        mediaEdge: Edge = .bottom
    ) {
        self.width = width
        self.activeHeight = activeHeight
        self.cornerSize = cornerSize
        self.topActiveWidth = topActiveWidth
        self.bottomActiveWidth = bottomActiveWidth
        self.mediaEdge = mediaEdge
    }

    public init(width: Float = 0.05, activeArea: ActiveArea, cornerSize: Float = 0.08) {
        self.init(width: width, activeHeight: activeArea.maxY, cornerSize: cornerSize)
    }

    /// Free pad between a corner and a side slide, so a corner tap that
    /// lands a little off never starts a slide.
    public static let cornerGap: Float = 0.04

    /// Where a side slide can start, from the bottom of the pad: above the
    /// bottom corner, up to the active height but below the top corner. The
    /// Settings map draws its rails over this band.
    public var sideBand: ClosedRange<Float> {
        let low = cornerSize + Self.cornerGap
        return low...max(low, min(activeHeight, 1 - cornerSize - Self.cornerGap))
    }

    public func edge(at point: CGPoint) -> Edge? {
        let x = Float(point.x)
        let y = Float(point.y)

        if x <= width, sideBand.contains(y) {
            return .left
        }
        if x >= 1 - width, sideBand.contains(y) {
            return .right
        }
        if y >= 1 - width {
            return Self.inMiddle(x, share: topActiveWidth) ? .top : nil
        }
        if y <= width {
            return Self.inMiddle(x, share: bottomActiveWidth) ? .bottom : nil
        }
        return nil
    }

    private static func inMiddle(_ x: Float, share: Float) -> Bool {
        abs(x - 0.5) <= share / 2
    }

    /// The ends of a side edge, past the side band: the corner and the gap
    /// above or below it, in the side column only, up to the active height.
    /// A finger here may be a corner tap, so it starts a side slide only once
    /// it clearly moves up or down (GestureEngine).
    public func sideEnd(at point: CGPoint) -> Edge? {
        let x = Float(point.x)
        let y = Float(point.y)
        guard y <= activeHeight, !sideBand.contains(y) else { return nil }
        if x <= width { return .left }
        if x >= 1 - width { return .right }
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
