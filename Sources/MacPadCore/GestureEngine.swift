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
        var startTime: Double
        var axisLocked: Bool?
    }

    private enum State {
        case idle
        case tracking(Tracked)
    }

    private var state: State = .idle {
        didSet { if case .idle = state { slideY = nil } }
    }

    /// Where the finger of the current slide is now, or nil with no slide.
    public private(set) var slideY: Float?

    /// True while a finger that landed in an edge is followed. A media tap
    /// can end with no event, so the app watches this to release the pointer.
    public var isTracking: Bool {
        if case .tracking = state { return true }
        return false
    }

    private var lastTypingTime: Double = -.infinity
    private var pendingCornerTap: (corner: Corner, contactID: Int32, beganTime: Double, lastSeenTime: Double, point: CGPoint)?
    private var lastBottomTapTime: Double = -.infinity
    // The contact that completed the last corner double tap. Its remaining
    // frames are ignored until it lifts, so a third tap cannot fire again.
    private var lastFiredContactID: Int32?
    // A finger that landed on the end of a side edge, which may still turn
    // out to be a corner tap.
    private var sideEndTouch: (id: Int32, edge: Edge, start: CGPoint, startTime: Double)?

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
    /// How far a finger that landed on the end of a side edge must move up
    /// or down before it is a slide, not a corner tap (about 4 mm).
    public var sideEndStartDistance: Float = 0.05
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
        // Half-completed taps must not survive a reset, or the first tap
        // before it pairs with one after it.
        pendingCornerTap = nil
        lastBottomTapTime = -.infinity
        lastFiredContactID = nil
        sideEndTouch = nil
    }

    public func process(frame: TouchFrame, fine: Bool, edges: EdgeZone) -> [GestureEvent] {
        if frame.timestamp - lastTypingTime < typingCooldown {
            // Like a side slide, an edge-end finger must land after typing.
            sideEndTouch = nil
            let wasTracking: Bool
            if case .tracking = state {
                wasTracking = true
            } else {
                wasTracking = false
            }
            state = .idle
            return wasTracking ? [.cancelled] : []
        }

        let active = frame.samples.filter {
            $0.phase == .began || $0.phase == .moved
        }

        // A pending tap expires once its finger has been unseen longer than
        // the window. A contact still in the frame keeps its pending tap: a
        // sparse frame stream would otherwise re-arm it as fresh and reset
        // beganTime, so a long hold could still end in a fresh-looking tap.
        if let pending = pendingCornerTap,
           frame.timestamp - pending.lastSeenTime > cornerDoubleTapWindow,
           !active.contains(where: { $0.id == pending.contactID }) {
            pendingCornerTap = nil
        }

        switch state {
        case .idle:
            guard active.count == 1, let touch = active.first else {
                sideEndTouch = nil
                return []
            }

            let point = CGPoint(x: CGFloat(touch.x), y: CGFloat(touch.y))

            // Palm-heel contacts read narrow and long. A light deliberate
            // slide can read small too, so palm detection needs both.
            if isLikelyPalm(touch) {
                return []
            }

            if touch.phase == .began {
                sideEndTouch = edges.sideEnd(at: point).map { (touch.id, $0, point, frame.timestamp) }
            } else if let end = sideEndTouch, end.id == touch.id, touch.id != lastFiredContactID {
                let dx = Float(point.x - end.start.x)
                let dy = Float(point.y - end.start.y)
                // A clear move up or down: a slide, and no longer a tap.
                if abs(dy) >= sideEndStartDistance, abs(dy) >= abs(dx) * 1.2 {
                    sideEndTouch = nil
                    if pendingCornerTap?.contactID == touch.id { pendingCornerTap = nil }
                    slideY = Float(point.y)
                    // Locked at once and measured from the landing spot, so
                    // the level moves on from here with no second warm-up.
                    state = .tracking(Tracked(
                        id: touch.id,
                        edge: end.edge,
                        start: end.start,
                        startTime: end.startTime,
                        axisLocked: true
                    ))
                    return [.began(end.edge)]
                }
            }

            if let corner = edges.corner(at: point) {
                if touch.phase == .began {
                    // A new contact ends the suppression of the contact that
                    // completed the previous double tap.
                    lastFiredContactID = nil

                    // Only a newly begun contact completes the pending tap; a
                    // contact that slid into the corner starts its own instead.
                    // The duplicate guard counts from the first touch-down: a
                    // real fast double-tap can lift and land again within 80 ms.
                    if let pending = pendingCornerTap,
                       pending.corner == corner,
                       frame.timestamp - pending.beganTime >= minimumTapGap,
                       frame.timestamp - pending.lastSeenTime <= cornerDoubleTapWindow,
                       pending.lastSeenTime - pending.beganTime <= tapDuration,
                       distance(pending.point, point) <= 0.05 {
                        pendingCornerTap = nil
                        lastFiredContactID = touch.id
                        return [.cornerDoubleTap(corner)]
                    }
                    pendingCornerTap = (corner, touch.id, frame.timestamp, frame.timestamp, point)
                    return []
                }

                // The contact that owns the pending tap is still down: hold
                // it open so a long rest never looks like a fresh tap.
                if let pending = pendingCornerTap,
                   pending.contactID == touch.id {
                    pendingCornerTap?.lastSeenTime = frame.timestamp
                    pendingCornerTap?.point = point
                    return []
                }

                if touch.id == lastFiredContactID {
                    return []
                }

                pendingCornerTap = (corner, touch.id, frame.timestamp, frame.timestamp, point)
                return []
            }

            // Only a finger that lands in an edge starts a slide. Pointer
            // movement that drifts in, or a contact a cancel left behind,
            // must not.
            guard touch.phase == .began else { return [] }

            guard let edge = edges.edge(at: point) else {
                return []
            }

            slideY = Float(point.y)
            state = .tracking(Tracked(
                id: touch.id,
                edge: edge,
                start: point,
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
            slideY = Float(point.y)
            let dx = Float(point.x - tracked.start.x)
            let dy = Float(point.y - tracked.start.y)

            if sample.phase == .ended {
                state = .idle
                return finish(tracked: tracked, dx: dx, dy: dy, at: frame.timestamp, mediaEdge: edges.mediaEdge)
            }

            if active.count > 1 {
                state = .idle
                return [.cancelled]
            }

            if tracked.edge == edges.mediaEdge {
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

            if tracked.axisLocked == true {
                // The delta holds at 0 inside the dead zone around the start.
                // Every locked frame is still sent: a keyboard slide reads
                // the finger's spot and must follow it through that zone.
                let d: Float
                if dy > warmupDistance {
                    d = dy - warmupDistance
                } else if dy < -warmupDistance {
                    d = dy + warmupDistance
                } else {
                    d = 0
                }
                return [.moved(edge: tracked.edge, delta: d, fine: fine)]
            }
            return []
        }
    }

    private func finish(tracked: Tracked, dx: Float, dy: Float, at timestamp: Double, mediaEdge: Edge) -> [GestureEvent] {
        guard tracked.edge == mediaEdge else {
            return [.ended(tracked.edge)]
        }

        if abs(dx) >= bottomSwipeThreshold, abs(dx) > abs(dy) {
            // A swipe ends any pending tap; a later tap is not its pair.
            lastBottomTapTime = -.infinity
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

        // A held or moving contact is not a tap; it also ends the pending tap.
        lastBottomTapTime = -.infinity
        return [.ended(mediaEdge)]
    }

    private func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
        hypot(a.x - b.x, a.y - b.y)
    }
}
