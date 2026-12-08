import XCTest
@testable import MacPadCore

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

    func testCornerActionDefaultsToTopRightMute() throws {
        let data = Data("{}".utf8)
        let decoded = try JSONDecoder().decode(AppSettings.self, from: data)
        XCTAssertEqual(decoded.cornerActions, ["topRight": .mute])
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

    // The Corners page and the gesture controller both read this list, so a
    // new key-posting action must be added here on purpose.
    func testOnlyKeyPostingActionsNeedAccessibility() {
        let needing = CornerAction.allCases.filter(\.needsAccessibility)
        XCTAssertEqual(Set(needing), [.lock, .screenshot, .keyCombo])
    }
}
