import XCTest
@testable import MacPadCore

// NSEvent.ModifierFlags.command; the test target has no AppKit import.
private let NSEventModifierCommand: UInt = 1 << 20

final class SettingsModelTests: XCTestCase {
    func testRoundTrip() throws {
        let original = AppSettings()
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(AppSettings.self, from: data)
        XCTAssertEqual(decoded, original)
    }

    func testMissingFieldsUseDefaults() throws {
        let data = Data("{}".utf8)
        let decoded = try JSONDecoder().decode(AppSettings.self, from: data)
        XCTAssertEqual(decoded, AppSettings())
    }

    func testFreshInstallDefaults() throws {
        let decoded = try JSONDecoder().decode(AppSettings.self, from: Data("{}".utf8))
        XCTAssertEqual(decoded.cornerActions, ["topLeft": .sleepDisplay, "topRight": .screenSaver, "bottomRight": .lock])
        XCTAssertEqual(decoded.edgeWidth, 0.09)
        XCTAssertEqual(decoded.activeHeight, 1)
    }

    func testKeyboardEdgeDefaultsOn() throws {
        let decoded = try JSONDecoder().decode(AppSettings.self, from: Data("{}".utf8))
        XCTAssertTrue(decoded.keyboardEdgeEnabled)
    }

    func testShortcutAndKeyComboDefaultEmpty() throws {
        let decoded = try JSONDecoder().decode(AppSettings.self, from: Data("{}".utf8))
        XCTAssertEqual(decoded.shortcutName, "")
        XCTAssertEqual(decoded.keyComboKeyCode, 0)
        XCTAssertEqual(decoded.keyComboModifiers, 0)
        XCTAssertEqual(decoded.appPath, "")
    }

    func testAppPathRoundTrips() throws {
        var original = AppSettings()
        original.cornerActions = ["bottomLeft": .openApp]
        original.appPath = "/Applications/Safari.app"
        let decoded = try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(original))
        XCTAssertEqual(decoded, original)
    }

    // Play/Pause, Next track and Previous track were removed; corners saved with them become empty.
    func testRemovedMediaActionsLoadAsNone() throws {
        let json = #"{"cornerActions":{"topLeft":"playPause","topRight":"nextTrack","bottomLeft":"previousTrack","bottomRight":"showDesktop"}}"#
        let decoded = try JSONDecoder().decode(AppSettings.self, from: Data(json.utf8))
        XCTAssertEqual(decoded.cornerActions, ["bottomRight": .showDesktop])
    }

    func testCornerActionsRoundTrip() throws {
        var original = AppSettings()
        original.cornerActions = ["bottomLeft": .screenshot, "topRight": .lock]
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(AppSettings.self, from: data)
        XCTAssertEqual(decoded.cornerActions, original.cornerActions)
    }

    func testUnknownCornerActionKeepsOtherSettings() throws {
        let json = #"{"cornerActions":{"topLeft":"lock","bottomRight":"removedAction"},"hudEnabled":false}"#
        let decoded = try JSONDecoder().decode(AppSettings.self, from: Data(json.utf8))
        XCTAssertEqual(decoded.cornerActions, ["topLeft": .lock])
        XCTAssertFalse(decoded.hudEnabled)
    }

    func testEveryCornerActionRoundTripsThroughJSON() throws {
        let data = try JSONEncoder().encode(CornerAction.allCases)
        let decoded = try JSONDecoder().decode([CornerAction].self, from: data)
        XCTAssertEqual(decoded.map(\.rawValue), CornerAction.allCases.map(\.rawValue))
    }

    // A corner that needs setup must say so instead of reporting a run.
    func testMissingSetupNamesEachUnsetAction() {
        var settings = AppSettings()
        settings.shortcutName = "  "
        XCTAssertEqual(CornerAction.shortcut.missingSetup(in: settings), "No shortcut set")
        XCTAssertEqual(CornerAction.keyCombo.missingSetup(in: settings), "No key combo set")
        XCTAssertEqual(CornerAction.openApp.missingSetup(in: settings), "No app set")
        XCTAssertNil(CornerAction.lock.missingSetup(in: settings))

        settings.shortcutName = "Focus"
        settings.keyComboModifiers = NSEventModifierCommand
        settings.appPath = "/Applications/Safari.app"
        for action in CornerAction.allCases {
            XCTAssertNil(action.missingSetup(in: settings), "\(action)")
        }
    }

    // settings.json can be edited outside the app, so the sender applies the
    // recorder's rule too: Control, Option or Command, and never Command-Q or -W.
    func testKeyComboRuleMatchesTheRecorder() {
        let shift: UInt = 1 << 17
        let control: UInt = 1 << 18
        XCTAssertTrue(KeyComboRule.allows(character: "v", modifiers: NSEventModifierCommand))
        XCTAssertTrue(KeyComboRule.allows(character: "q", modifiers: control))
        XCTAssertFalse(KeyComboRule.allows(character: "q", modifiers: NSEventModifierCommand))
        XCTAssertFalse(KeyComboRule.allows(character: "W", modifiers: NSEventModifierCommand | shift))
        XCTAssertFalse(KeyComboRule.allows(character: "a", modifiers: shift))
        XCTAssertFalse(KeyComboRule.allows(character: "a", modifiers: 0))
    }

    // The Corners page and the gesture controller both read this list, so a
    // new key-posting action must be added here on purpose.
    func testOnlyKeyPostingActionsNeedAccessibility() {
        let needing = CornerAction.allCases.filter(\.needsAccessibility)
        XCTAssertEqual(Set(needing), [.lock, .screenshot, .keyCombo])
    }
}

final class HUDPositionTests: XCTestCase {
    func testHUDPositionDefaultsToBottom() throws {
        let decoded = try JSONDecoder().decode(AppSettings.self, from: Data("{}".utf8))
        XCTAssertEqual(decoded.hudPosition, .bottom)
    }

    func testHUDPositionRoundTrips() throws {
        var original = AppSettings()
        original.hudPosition = .besideEdge
        let data = try JSONEncoder().encode(original)
        XCTAssertEqual(try JSONDecoder().decode(AppSettings.self, from: data).hudPosition, .besideEdge)
    }

    func testUnknownHUDPositionKeepsOtherSettings() throws {
        let json = #"{"hudPosition":"floating","hudEnabled":false}"#
        let decoded = try JSONDecoder().decode(AppSettings.self, from: Data(json.utf8))
        XCTAssertEqual(decoded.hudPosition, .bottom)
        XCTAssertFalse(decoded.hudEnabled)
    }

    func testBottomAlwaysPlacesAtBottom() {
        for edge in [Edge.left, .right, .top, .bottom, nil] {
            XCTAssertEqual(HUDPosition.bottom.placement(for: edge), .bottom)
        }
    }

    func testBesideEdgeFollowsTheEdge() {
        XCTAssertEqual(HUDPosition.besideEdge.placement(for: .left), .left)
        XCTAssertEqual(HUDPosition.besideEdge.placement(for: .right), .right)
        XCTAssertEqual(HUDPosition.besideEdge.placement(for: .top), .top)
        XCTAssertEqual(HUDPosition.besideEdge.placement(for: .bottom), .bottom)
        // Corner and media messages have no edge, so they stay at the bottom.
        XCTAssertEqual(HUDPosition.besideEdge.placement(for: nil), .bottom)
    }
}

final class NewSettingsTests: XCTestCase {
    private func decode(_ json: String) throws -> AppSettings {
        try JSONDecoder().decode(AppSettings.self, from: Data(json.utf8))
    }

    func testOldActiveAreaBecomesHeight() throws {
        XCTAssertEqual(try decode(#"{"activeArea":"lowerHalf"}"#).activeHeight, 0.5)
        XCTAssertEqual(try decode("{}").activeHeight, 1)
    }

    func testHeightFromFileIsClamped() throws {
        XCTAssertEqual(try decode(#"{"activeHeight":0.01}"#).activeHeight, ActiveArea.minimumHeight)
        XCTAssertEqual(try decode(#"{"activeHeight":7}"#).activeHeight, 1)
    }

    func testSkipSecondsAcceptsOnlyOffered() throws {
        XCTAssertEqual(try decode("{}").skipSeconds, 10)
        XCTAssertEqual(try decode(#"{"skipSeconds":30}"#).skipSeconds, 30)
        XCTAssertEqual(try decode(#"{"skipSeconds":12}"#).skipSeconds, 10)
    }

    func testRequiredKeyDefaultsAndFallsBack() throws {
        XCTAssertEqual(try decode("{}").requiredKey, .fnOrOption)
        XCTAssertEqual(try decode(#"{"requiredKey":"control"}"#).requiredKey, .control)
        XCTAssertEqual(try decode(#"{"requiredKey":"hyper"}"#).requiredKey, .fnOrOption)
        XCTAssertFalse(try decode("{}").requireModifier)
    }

    func testNewFieldsRoundTrip() throws {
        var settings = AppSettings()
        settings.activeHeight = 0.62
        settings.skipSeconds = 15
        settings.requiredKey = .command
        let decoded = try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(settings))
        XCTAssertEqual(decoded, settings)
    }

    func testRequiredKeyReadsFlags() {
        // CGEventFlags raw values.
        let shift: UInt64 = 1 << 17, control: UInt64 = 1 << 18, option: UInt64 = 1 << 19
        let command: UInt64 = 1 << 20, fn: UInt64 = 1 << 23
        XCTAssertTrue(RequiredKey.fnOrOption.isHeld(flags: option))
        XCTAssertTrue(RequiredKey.fnOrOption.isHeld(flags: fn))
        XCTAssertFalse(RequiredKey.fnOrOption.isHeld(flags: control))
        XCTAssertTrue(RequiredKey.control.isHeld(flags: control | shift))
        XCTAssertFalse(RequiredKey.command.isHeld(flags: option))
        XCTAssertTrue(RequiredKey.command.isHeld(flags: command))
        XCTAssertTrue(RequiredKey.shift.isHeld(flags: shift))
        XCTAssertFalse(RequiredKey.fn.isHeld(flags: 0))
    }

    func testTopAndBottomDefaults() throws {
        let decoded = try JSONDecoder().decode(AppSettings.self, from: Data("{}".utf8))
        XCTAssertFalse(decoded.swapTopBottom)
        XCTAssertEqual(decoded.topActiveWidth, 1)
        XCTAssertEqual(decoded.bottomActiveWidth, 1)
        XCTAssertEqual(decoded.keyboardEdge, .top)
        XCTAssertEqual(decoded.mediaEdge, .bottom)
    }

    func testSwapMovesMediaToTheTop() {
        var settings = AppSettings()
        settings.swapTopBottom = true
        XCTAssertEqual(settings.keyboardEdge, .bottom)
        XCTAssertEqual(settings.mediaEdge, .top)
    }

    func testHandEditedStripWidthsAreClamped() throws {
        let json = #"{"topActiveWidth": 0.01, "bottomActiveWidth": 7}"#
        let decoded = try JSONDecoder().decode(AppSettings.self, from: Data(json.utf8))
        XCTAssertEqual(decoded.topActiveWidth, StripArea.minimumWidth)
        XCTAssertEqual(decoded.bottomActiveWidth, 1)
    }

    func testHandEditedEdgeWidthAndHudDurationAreClamped() throws {
        func decode(_ json: String) throws -> AppSettings {
            try JSONDecoder().decode(AppSettings.self, from: Data(json.utf8))
        }
        let high = try decode(#"{"edgeWidth": 0.6, "hudDuration": 99}"#)
        XCTAssertEqual(high.edgeWidth, AppSettings.edgeWidthRange.upperBound)
        XCTAssertEqual(high.hudDuration, AppSettings.hudDurationRange.upperBound)
        let low = try decode(#"{"edgeWidth": 0, "hudDuration": -1}"#)
        XCTAssertEqual(low.edgeWidth, AppSettings.edgeWidthRange.lowerBound)
        XCTAssertEqual(low.hudDuration, AppSettings.hudDurationRange.lowerBound)
    }

    func testStripAreaPresets() {
        XCTAssertEqual(StripArea.allCases.map(\.share), [1, 0.75, 0.5])
        XCTAssertEqual(StripArea.preset(for: 0.75), .middleThreeQuarters)
        XCTAssertNil(StripArea.preset(for: 0.6))
    }
}
