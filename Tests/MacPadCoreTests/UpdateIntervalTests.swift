@testable import MacPadCore
import XCTest

final class UpdateIntervalTests: XCTestCase {
    func testEveryChoiceRoundTrips() {
        for interval in UpdateInterval.allCases {
            XCTAssertEqual(UpdateInterval(seconds: interval.seconds), interval)
        }
    }

    func testOddValuesPickTheNearestChoice() {
        XCTAssertEqual(UpdateInterval(seconds: 3_600), .day)
        XCTAssertEqual(UpdateInterval(seconds: 5 * 86_400), .week)
        XCTAssertEqual(UpdateInterval(seconds: 365 * 86_400), .month)
    }

    func testSecondsMatchTheDays() {
        XCTAssertEqual(UpdateInterval.week.seconds, 604_800)
    }
}
