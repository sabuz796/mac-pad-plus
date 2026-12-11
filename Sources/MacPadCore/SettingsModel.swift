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
    case showDesktop
    case openApp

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
        case .showDesktop: return "Show Desktop"
        case .openApp: return "Open app"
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

    /// The HUD word after a double-tap. Mute, Toggle mic and Open app show a
    /// more exact word when they run; the onboarding demo shows this one.
    public var hudText: String {
        switch self {
        case .mute: return "Muted"
        case .lock: return "Locked"
        case .sleepDisplay: return "Sleeping"
        case .muteMicrophone: return "Mic muted"
        // The same double-tap also brings the windows back.
        case .showDesktop: return "Desktop"
        default: return displayName
        }
    }

    /// The HUD message for an action that cannot run yet, or nil when it can.
    /// An empty slot would otherwise read as a run that failed.
    public func missingSetup(in settings: AppSettings) -> String? {
        switch self {
        case .shortcut where settings.shortcutName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty:
            return "No shortcut set"
        case .keyCombo where settings.keyComboModifiers == 0:
            return "No key combo set"
        case .openApp where settings.appPath.isEmpty:
            return "No app set"
        default:
            return nil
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
        case .showDesktop: return "menubar.dock.rectangle"
        case .openApp: return "arrow.up.forward.app"
        }
    }
}

/// The one rule for a key combo, shared by the recorder and the sender:
/// settings.json can be edited outside the app, so the sender checks it again.
public enum KeyComboRule {
    // NSEvent.ModifierFlags raw values; MacPadCore has no AppKit import.
    private static let control: UInt = 1 << 18
    private static let option: UInt = 1 << 19
    private static let command: UInt = 1 << 20

    /// `character` is the letter macOS matches the Command shortcut against,
    /// not the key code, so the rule holds on every layout.
    public static func allows(character: String?, modifiers: UInt) -> Bool {
        guard modifiers & (control | option | command) != 0 else { return false }
        let letter = character?.lowercased()
        return !(modifiers & command != 0 && (letter == "q" || letter == "w"))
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
    /// The app the Open app corner opens, as a file path.
    public var appPath: String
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
        appPath = ""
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
        case appPath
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
        appPath = try container.decodeIfPresent(String.self, forKey: .appPath) ?? defaults.appPath
        keyComboKeyCode = try container.decodeIfPresent(Int.self, forKey: .keyComboKeyCode) ?? defaults.keyComboKeyCode
        keyComboModifiers = try container.decodeIfPresent(UInt.self, forKey: .keyComboModifiers) ?? defaults.keyComboModifiers
        launchAtLogin = try container.decodeIfPresent(Bool.self, forKey: .launchAtLogin) ?? defaults.launchAtLogin
        hasCompletedOnboarding = try container.decodeIfPresent(Bool.self, forKey: .hasCompletedOnboarding) ?? defaults.hasCompletedOnboarding
    }
}
