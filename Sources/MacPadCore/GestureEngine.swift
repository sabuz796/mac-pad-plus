import CoreGraphics
import Foundation

public enum MediaDirection: String, Equatable, Sendable {
    case next
    case previous
}

public enum GestureEvent: Equatable, Sendable {
    case began(Edge)
    case moved(edge: Edge, delta: Float, fine: Bool)
    case ended(Edge)
    case cancelled
    case cornerDoubleTap(Corner)
    case mediaSwipe(MediaDirection)
    case mediaDoubleTap
}

public final class GestureEngine {
    private struct Tracked {
        var id: Int32
        var edge: Edge
        var start: CGPoint
        var last: CGPoint
        var startTime: Double
        var axisLocked: Bool?
    }

    private enum State {
        case idle
        case tracking(Tracked)
    }

    private var state: State = .idle
    private var lastTypingTime: Double = -.infinity
    private var pendingCornerTap: (corner: Corner, time: Double, point: CGPoint)?
    private var lastBottomTapTime: Double = -.infinity

    public var typingCooldown: Double = 0.80
    public var cornerDoubleTapWindow: Double = 0.35
    public var bottomTapWindow: Double = 0.40
    public var minimumTapGap: Double = 0.08
    public var bottomSwipeThreshold: Float = 0.08
    public var tapMovementThreshold: Float = 0.02
    public var tapDuration: Double = 0.30
    public var axisLockThreshold: Float = 0.012
    public var warmupDuration: Double = 0.06
    public var warmupDistance: Float = 0.05
    public var palmMinorLimit: Float = 6.5
    public var palmMajorLimit: Float = 9.2

    private func isLikelyPalm(_ touch: TouchSample) -> Bool {
        if touch.minorAxis <= 0 || touch.majorAxis <= 0 {
            return false
        }
        if touch.minorAxis < palmMinorLimit, touch.majorAxis > palmMajorLimit {
            return true
        }
        return false
    }

    public init() {}

    public func noteTyping(at timestamp: Double) {
        lastTypingTime = timestamp
    }

    public func reset() {
        state = .idle
    }

    public func process(frame: TouchFrame, fine: Bool, edges: EdgeZone) -> [GestureEvent] {
        if frame.timestamp - lastTypingTime < typingCooldown {
            let wasTracking: Bool
            if case .tracking = state {
                wasTracking = true
            } else {
                wasTracking = false
            }
            state = .idle
            return wasTracking ? [.cancelled] : []
        }

        if let pending = pendingCornerTap,
           frame.timestamp - pending.time > cornerDoubleTapWindow {
            pendingCornerTap = nil
        }

        let active = frame.samples.filter {
            $0.phase == .began || $0.phase == .moved
        }

        switch state {
        case .idle:
            guard active.count == 1, let touch = active.first else {
                return []
            }

            let point = CGPoint(x: CGFloat(touch.x), y: CGFloat(touch.y))

            // Palm-heel contacts read narrow and long. A light deliberate
            // slide can read small too, so palm detection needs both.
            if isLikelyPalm(touch) {
                return []
            }

            if let corner = edges.corner(at: point) {
                if let pending = pendingCornerTap,
                   pending.corner == corner,
                   frame.timestamp - pending.time >= minimumTapGap,
                   frame.timestamp - pending.time <= cornerDoubleTapWindow,
                   distance(pending.point, point) <= 0.05 {
                    pendingCornerTap = nil
                    return [.cornerDoubleTap(corner)]
                }
                pendingCornerTap = (corner, frame.timestamp, point)
                return []
            }

            guard let edge = edges.edge(at: point) else {
                return []
            }

            state = .tracking(Tracked(
                id: touch.id,
                edge: edge,
                start: point,
                last: point,
                startTime: frame.timestamp,
                axisLocked: nil
            ))
            return [.began(edge)]

        case .tracking(var tracked):
            guard let sample = frame.samples.first(where: { $0.id == tracked.id }) else {
                state = .idle
                return [.cancelled]
            }

            let point = CGPoint(x: CGFloat(sample.x), y: CGFloat(sample.y))
            let dx = Float(point.x - tracked.start.x)
            let dy = Float(point.y - tracked.start.y)
            tracked.last = point

            if sample.phase == .cancelled {
                state = .idle
                return [.cancelled]
            }

            if sample.phase == .ended {
                state = .idle
                return finish(tracked: tracked, dx: dx, dy: dy, at: frame.timestamp)
            }

            if active.count > 1 {
                state = .idle
                return [.cancelled]
            }

            if tracked.edge == .bottom {
                state = .tracking(tracked)
                return []
            }

            if tracked.axisLocked == nil {
                if abs(dx) >= axisLockThreshold, abs(dx) > abs(dy) * 1.2 {
                    state = .idle
                    return [.cancelled]
                }

                if abs(dy) >= warmupDistance,
                   abs(dy) >= abs(dx) * 1.2,
                   frame.timestamp - tracked.startTime >= warmupDuration {
                    tracked.axisLocked = true
                }
            }

            state = .tracking(tracked)

            if tracked.axisLocked == true, abs(dy) >= warmupDistance {
                // Hold the start value until the finger passes the dead zone.
                let d: Float
                if dy > warmupDistance {
                    d = dy - warmupDistance
                } else if dy < -warmupDistance {
                    d = dy + warmupDistance
                } else {
                    d = 0
                }
                if d != 0 {
                    return [.moved(edge: tracked.edge, delta: d, fine: fine)]
                }
            }
            return []
        }
    }

    private func finish(tracked: Tracked, dx: Float, dy: Float, at timestamp: Double) -> [GestureEvent] {
        guard tracked.edge == .bottom else {
            return [.ended(tracked.edge)]
        }

        if abs(dx) >= bottomSwipeThreshold, abs(dx) > abs(dy) {
            return [.mediaSwipe(dx > 0 ? .next : .previous)]
        }

        let duration = timestamp - tracked.startTime
        if abs(dx) < tapMovementThreshold,
           abs(dy) < tapMovementThreshold,
           duration < tapDuration {
            let gap = timestamp - lastBottomTapTime
            if gap >= minimumTapGap, gap <= bottomTapWindow {
                lastBottomTapTime = -.infinity
                return [.mediaDoubleTap]
            }
            lastBottomTapTime = timestamp
            return []
        }

        return [.ended(.bottom)]
    }

    private func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
        hypot(a.x - b.x, a.y - b.y)
    }
}
