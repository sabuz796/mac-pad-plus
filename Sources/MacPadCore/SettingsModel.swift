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
        case .screenSaver: return "sparkles.tv"
        case .showDesktop: return "menubar.dock.rectangle"
        case .openApp: return "arrow.up.forward.app"
        }
    }
}

/// The key that must be held while Require a key is on.
public enum RequiredKey: String, CaseIterable, Codable, Hashable, Sendable {
    case fnOrOption
    case fn
    case option
    case control
    case command
    case shift

    public var displayName: String {
        switch self {
        case .fnOrOption: return "Fn or Option"
        case .fn: return "Fn"
        case .option: return "Option"
        case .control: return "Control"
        case .command: return "Command"
        case .shift: return "Shift"
        }
    }

    /// `flags` is a CGEventFlags raw value; MacPadCore has no CoreGraphics event import.
    public func isHeld(flags: UInt64) -> Bool {
        let shift: UInt64 = 1 << 17, control: UInt64 = 1 << 18, option: UInt64 = 1 << 19
        let command: UInt64 = 1 << 20, fn: UInt64 = 1 << 23
        let mask: UInt64
        switch self {
        case .fnOrOption: mask = fn | option
        case .fn: mask = fn
        case .option: mask = option
        case .control: mask = control
        case .command: mask = command
        case .shift: mask = shift
        }
        return flags & mask != 0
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
    public static let edgeWidthRange: ClosedRange<Float> = 0.03...0.15
    public static let hudDurationRange: ClosedRange<Double> = 0.4...2.0

    public var edgeWidth: Float
    /// Share of the side edges, from the bottom, where a slide can start.
    public var activeHeight: Float
    public var swapSides: Bool
    public var requireModifier: Bool
    public var requiredKey: RequiredKey
    public var cursorFreeze: Bool
    public var preciseSliding: Bool
    public var keyboardEdgeEnabled: Bool
    public var haptics: HapticStrength
    public var hudEnabled: Bool
    public var hudDuration: Double
    public var hudPosition: HUDPosition
    public var muteBuzz: Bool
    public var mediaStripEnabled: Bool
    /// Media on the top edge and the keyboard light on the bottom.
    public var swapTopBottom: Bool
    /// Share of the top and the bottom edge, centered, that works.
    public var topActiveWidth: Float
    public var bottomActiveWidth: Float
    /// How far a bottom swipe seeks on YouTube: one of `skipChoices`.
    public var skipSeconds: Int
    public var cornerActions: [String: CornerAction]
    public var shortcutName: String
    /// The app the Open app corner opens, as a file path.
    public var appPath: String
    public var keyComboKeyCode: Int
    public var keyComboModifiers: UInt
    public var launchAtLogin: Bool
    public var hasCompletedOnboarding: Bool

    public static let skipChoices = [10, 15, 30]

    public var keyboardEdge: Edge { swapTopBottom ? .bottom : .top }
    public var mediaEdge: Edge { swapTopBottom ? .top : .bottom }

    public init() {
        edgeWidth = 0.09
        activeHeight = 1
        swapSides = false
        requireModifier = false
        requiredKey = .fnOrOption
        cursorFreeze = true
        preciseSliding = false
        keyboardEdgeEnabled = true
        haptics = .medium
        hudEnabled = true
        hudDuration = 0.9
        hudPosition = .bottom
        muteBuzz = true
        mediaStripEnabled = true
        swapTopBottom = false
        topActiveWidth = 1
        bottomActiveWidth = 1
        skipSeconds = 10
        cornerActions = ["topLeft": .sleepDisplay, "topRight": .screenSaver, "bottomRight": .lock]
        shortcutName = ""
        appPath = ""
        keyComboKeyCode = 0
        keyComboModifiers = 0
        launchAtLogin = false
        hasCompletedOnboarding = false
    }

    private enum CodingKeys: String, CodingKey {
        case edgeWidth
        case activeHeight
        case swapSides
        case requireModifier
        case requiredKey
        case cursorFreeze
        case preciseSliding
        case keyboardEdgeEnabled
        case haptics
        case hudEnabled
        case hudDuration
        case hudPosition
        case muteBuzz
        case mediaStripEnabled
        case swapTopBottom
        case topActiveWidth
        case bottomActiveWidth
        case skipSeconds
        case cornerActions
        case shortcutName
        case appPath
        case keyComboKeyCode
        case keyComboModifiers
        case launchAtLogin
        case hasCompletedOnboarding
    }

    /// Keys older builds wrote; read once so their choice carries over.
    private enum LegacyKeys: String, CodingKey {
        case activeArea
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = AppSettings()
        // Hand edits could cover the pad with side zones, so the width is clamped.
        let width = try container.decodeIfPresent(Float.self, forKey: .edgeWidth) ?? defaults.edgeWidth
        edgeWidth = min(max(width, Self.edgeWidthRange.lowerBound), Self.edgeWidthRange.upperBound)
        // settings.json can be edited by hand, so the height is clamped.
        let legacy = try decoder.container(keyedBy: LegacyKeys.self)
        let oldArea = try legacy.decodeIfPresent(String.self, forKey: .activeArea).flatMap(ActiveArea.init(rawValue:))
        let height = try container.decodeIfPresent(Float.self, forKey: .activeHeight) ?? oldArea?.maxY ?? defaults.activeHeight
        activeHeight = min(max(height, ActiveArea.minimumHeight), 1)
        swapSides = try container.decodeIfPresent(Bool.self, forKey: .swapSides) ?? defaults.swapSides
        requireModifier = try container.decodeIfPresent(Bool.self, forKey: .requireModifier) ?? defaults.requireModifier
        requiredKey = try container.decodeIfPresent(String.self, forKey: .requiredKey)
            .flatMap(RequiredKey.init(rawValue:)) ?? defaults.requiredKey
        cursorFreeze = try container.decodeIfPresent(Bool.self, forKey: .cursorFreeze) ?? defaults.cursorFreeze
        preciseSliding = try container.decodeIfPresent(Bool.self, forKey: .preciseSliding) ?? defaults.preciseSliding
        keyboardEdgeEnabled = try container.decodeIfPresent(Bool.self, forKey: .keyboardEdgeEnabled) ?? defaults.keyboardEdgeEnabled
        haptics = try container.decodeIfPresent(HapticStrength.self, forKey: .haptics) ?? defaults.haptics
        hudEnabled = try container.decodeIfPresent(Bool.self, forKey: .hudEnabled) ?? defaults.hudEnabled
        let duration = try container.decodeIfPresent(Double.self, forKey: .hudDuration) ?? defaults.hudDuration
        hudDuration = min(max(duration, Self.hudDurationRange.lowerBound), Self.hudDurationRange.upperBound)
        // Decoded as text, so a value from another build falls back alone.
        hudPosition = try container.decodeIfPresent(String.self, forKey: .hudPosition)
            .flatMap(HUDPosition.init(rawValue:)) ?? defaults.hudPosition
        muteBuzz = try container.decodeIfPresent(Bool.self, forKey: .muteBuzz) ?? defaults.muteBuzz
        mediaStripEnabled = try container.decodeIfPresent(Bool.self, forKey: .mediaStripEnabled) ?? defaults.mediaStripEnabled
        swapTopBottom = try container.decodeIfPresent(Bool.self, forKey: .swapTopBottom) ?? defaults.swapTopBottom
        // Edited by hand, a width could leave no room or overflow the edge.
        let strip = { (width: Float?) in min(max(width ?? 1, StripArea.minimumWidth), 1) }
        topActiveWidth = strip(try container.decodeIfPresent(Float.self, forKey: .topActiveWidth))
        bottomActiveWidth = strip(try container.decodeIfPresent(Float.self, forKey: .bottomActiveWidth))
        skipSeconds = try container.decodeIfPresent(Int.self, forKey: .skipSeconds)
            .flatMap { Self.skipChoices.contains($0) ? $0 : nil } ?? defaults.skipSeconds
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
