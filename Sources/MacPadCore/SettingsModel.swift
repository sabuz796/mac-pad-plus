import Foundation

public enum HapticStrength: String, CaseIterable, Codable, Hashable, Sendable {
    case off
    case light
    case medium
    case strong

    public var displayName: String {
        switch self {
        case .off: return "Off"
        case .light: return "Light"
        case .medium: return "Medium"
        case .strong: return "Strong"
        }
    }
}

/// Where the level HUD appears on screen.
public enum HUDPosition: String, CaseIterable, Codable, Hashable, Sendable {
    case bottom
    case besideEdge

    public var displayName: String {
        switch self {
        case .bottom: return "Bottom"
        case .besideEdge: return "Beside the edge"
        }
    }

    /// The screen side for the HUD. `edge` is the trackpad edge being slid,
    /// or nil for messages that come from no edge.
    public func placement(for edge: Edge?) -> Edge {
        switch self {
        case .bottom: return .bottom
        case .besideEdge: return edge ?? .bottom
        }
    }
}

public enum CornerAction: String, CaseIterable, Codable, Hashable, Sendable {
    case mute
    case lock
    /// Sleeps the whole Mac. The raw value stays "sleepDisplay" so stored settings still decode.
    case sleepDisplay
    case screenshot
    case shortcut
    case keyCombo
    case muteMicrophone
    case nextOutput
    case missionControl
    case screenSaver
    case playPause
    case nextTrack
    case previousTrack

    public var displayName: String {
        switch self {
        case .mute: return "Mute"
        case .lock: return "Lock screen"
        case .sleepDisplay: return "Sleep Mac"
        case .screenshot: return "Screenshot"
        case .shortcut: return "Shortcut"
        case .keyCombo: return "Key combo"
        case .muteMicrophone: return "Toggle mic"
        case .nextOutput: return "Next output"
        case .missionControl: return "Mission Control"
        case .screenSaver: return "Screen saver"
        case .playPause: return "Play/Pause"
        case .nextTrack: return "Next track"
        case .previousTrack: return "Previous track"
        }
    }

    /// Actions that post keys, which macOS allows only with Accessibility.
    /// Mission Control is a Dock notification, not a posted key.
    public var needsAccessibility: Bool {
        switch self {
        case .lock, .keyCombo, .screenshot: return true
        default: return false
        }
    }

    public var symbolName: String {
        switch self {
        case .mute: return "speaker.slash.fill"
        case .lock: return "lock.fill"
        case .sleepDisplay: return "moon.fill"
        case .screenshot: return "camera.fill"
        case .shortcut: return "bolt.fill"
        case .keyCombo: return "command"
        case .muteMicrophone: return "mic.slash.fill"
        case .nextOutput: return "hifispeaker.fill"
        case .missionControl: return "rectangle.3.group"
        case .screenSaver: return "moon.stars.fill"
        case .playPause: return "playpause.fill"
        case .nextTrack: return "forward.end.fill"
        case .previousTrack: return "backward.end.fill"
        }
    }
}

public struct AppSettings: Codable, Equatable, Sendable {
    public var edgeWidth: Float
    public var activeArea: ActiveArea
    public var swapSides: Bool
    public var requireModifier: Bool
    public var cursorFreeze: Bool
    public var preciseSliding: Bool
    public var keyboardEdgeEnabled: Bool
    public var haptics: HapticStrength
    public var hudEnabled: Bool
    public var hudDuration: Double
    public var hudPosition: HUDPosition
    public var muteBuzz: Bool
    public var mediaStripEnabled: Bool
    public var cornerActions: [String: CornerAction]
    public var shortcutName: String
    public var keyComboKeyCode: Int
    public var keyComboModifiers: UInt
    public var launchAtLogin: Bool
    public var hasCompletedOnboarding: Bool

    public init() {
        edgeWidth = 0.05
        activeArea = .full
        swapSides = false
        requireModifier = false
        cursorFreeze = true
        preciseSliding = false
        keyboardEdgeEnabled = true
        haptics = .medium
        hudEnabled = true
        hudDuration = 0.9
        hudPosition = .bottom
        muteBuzz = true
        mediaStripEnabled = true
        cornerActions = ["topRight": .mute]
        shortcutName = ""
        keyComboKeyCode = 0
        keyComboModifiers = 0
        launchAtLogin = false
        hasCompletedOnboarding = false
    }

    private enum CodingKeys: String, CodingKey {
        case edgeWidth
        case activeArea
        case swapSides
        case requireModifier
        case cursorFreeze
        case preciseSliding
        case keyboardEdgeEnabled
        case haptics
        case hudEnabled
        case hudDuration
        case hudPosition
        case muteBuzz
        case mediaStripEnabled
        case cornerActions
        case shortcutName
        case keyComboKeyCode
        case keyComboModifiers
        case launchAtLogin
        case hasCompletedOnboarding
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = AppSettings()
        edgeWidth = try container.decodeIfPresent(Float.self, forKey: .edgeWidth) ?? defaults.edgeWidth
        activeArea = try container.decodeIfPresent(ActiveArea.self, forKey: .activeArea) ?? defaults.activeArea
        swapSides = try container.decodeIfPresent(Bool.self, forKey: .swapSides) ?? defaults.swapSides
        requireModifier = try container.decodeIfPresent(Bool.self, forKey: .requireModifier) ?? defaults.requireModifier
        cursorFreeze = try container.decodeIfPresent(Bool.self, forKey: .cursorFreeze) ?? defaults.cursorFreeze
        preciseSliding = try container.decodeIfPresent(Bool.self, forKey: .preciseSliding) ?? defaults.preciseSliding
        keyboardEdgeEnabled = try container.decodeIfPresent(Bool.self, forKey: .keyboardEdgeEnabled) ?? defaults.keyboardEdgeEnabled
        haptics = try container.decodeIfPresent(HapticStrength.self, forKey: .haptics) ?? defaults.haptics
        hudEnabled = try container.decodeIfPresent(Bool.self, forKey: .hudEnabled) ?? defaults.hudEnabled
        hudDuration = try container.decodeIfPresent(Double.self, forKey: .hudDuration) ?? defaults.hudDuration
        // Decoded as text, so a value from another build falls back alone.
        hudPosition = try container.decodeIfPresent(String.self, forKey: .hudPosition)
            .flatMap(HUDPosition.init(rawValue:)) ?? defaults.hudPosition
        muteBuzz = try container.decodeIfPresent(Bool.self, forKey: .muteBuzz) ?? defaults.muteBuzz
        mediaStripEnabled = try container.decodeIfPresent(Bool.self, forKey: .mediaStripEnabled) ?? defaults.mediaStripEnabled
        // An action this build does not know (from a newer or older build) is
        // dropped alone, so it cannot reset every other setting.
        cornerActions = try container.decodeIfPresent([String: String].self, forKey: .cornerActions)?
            .compactMapValues(CornerAction.init(rawValue:)) ?? defaults.cornerActions
        shortcutName = try container.decodeIfPresent(String.self, forKey: .shortcutName) ?? defaults.shortcutName
        keyComboKeyCode = try container.decodeIfPresent(Int.self, forKey: .keyComboKeyCode) ?? defaults.keyComboKeyCode
        keyComboModifiers = try container.decodeIfPresent(UInt.self, forKey: .keyComboModifiers) ?? defaults.keyComboModifiers
        launchAtLogin = try container.decodeIfPresent(Bool.self, forKey: .launchAtLogin) ?? defaults.launchAtLogin
        hasCompletedOnboarding = try container.decodeIfPresent(Bool.self, forKey: .hasCompletedOnboarding) ?? defaults.hasCompletedOnboarding
    }
}
