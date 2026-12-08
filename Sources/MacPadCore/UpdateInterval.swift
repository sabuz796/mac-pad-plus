import Foundation

/// How often MacPad+ looks for a new version.
public enum UpdateInterval: Int, CaseIterable, Hashable, Sendable {
    case day = 1
    case week = 7
    case month = 30

    public var seconds: TimeInterval { TimeInterval(rawValue) * 86_400 }

    public var displayName: String {
        rawValue == 1 ? "1 day" : "\(rawValue) days"
    }

    /// The updater stores seconds, and an older or hand-edited value may sit
    /// between the choices, so this picks the nearest one.
    public init(seconds: TimeInterval) {
        self = Self.allCases.min { abs($0.seconds - seconds) < abs($1.seconds - seconds) } ?? .week
    }
}
