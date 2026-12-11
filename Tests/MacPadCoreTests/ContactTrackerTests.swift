import XCTest
@testable import MacPadCore

final class ContactTrackerTests: XCTestCase {
    private func contact(_ id: Int32, x: Float, y: Float = 0.5) -> TouchSample {
        TouchSample(id: id, phase: .moved, x: x, y: y, minorAxis: 3, majorAxis: 4, timestamp: 0)
    }

    func testOneFingerBeganMovedEndedThenNil() {
        var tracker = ContactTracker()
        let began = tracker.update(contacts: [contact(1, x: 0.1)], timestamp: 1)
        XCTAssertEqual(began?.samples.map(\.phase), [.began])
        let moved = tracker.update(contacts: [contact(1, x: 0.2)], timestamp: 2)
        XCTAssertEqual(moved?.samples.map(\.phase), [.moved])

        let lift = tracker.update(contacts: [], timestamp: 3)
        XCTAssertEqual(lift?.samples.count, 1)
        XCTAssertEqual(lift?.samples.first?.phase, .ended)
        XCTAssertEqual(lift?.samples.first?.x, 0.2)
        XCTAssertEqual(lift?.samples.first?.minorAxis, 0)
        XCTAssertNil(tracker.update(contacts: [], timestamp: 4))
    }

    func testOneFingerLeavesWhileOtherStays() {
        var tracker = ContactTracker()
        _ = tracker.update(contacts: [contact(1, x: 0.1), contact(2, x: 0.2)], timestamp: 1)
        let frame = tracker.update(contacts: [contact(2, x: 0.25)], timestamp: 2)
        let samples = frame?.samples ?? []
        XCTAssertEqual(samples.count, 2)
        XCTAssertEqual(samples.filter { $0.id == 2 }.map(\.phase), [.moved])
        let ended = samples.filter { $0.phase == .ended }
        XCTAssertEqual(ended.map(\.id), [1])
        XCTAssertEqual(ended.first?.x, 0.1)
    }

    func testEverySequenceOfUpToFourFrames() {
        let ids: [Int32] = [1, 2, 3]
        let subsets: [[Int32]] = (0..<8).map { mask in ids.enumerated().filter { mask & (1 << $0.offset) != 0 }.map(\.element) }

        func run(_ sequence: [[Int32]]) {
            var tracker = ContactTracker()
            var previous: [Int32: Float] = [:]
            for (index, subset) in sequence.enumerated() {
                let y = Float(index) * 0.1
                // Distinct non-zero values, so a zeroed or dropped field fails the equality below.
                let inputs = subset.map { id -> TouchSample in
                    var input = contact(id, x: Float(id) * 0.1 + 0.05, y: y)
                    input.minorAxis = Float(id) + 1
                    input.majorAxis = Float(id) + 5
                    input.timestamp = 10 + Double(index)
                    return input
                }
                let frame = tracker.update(contacts: inputs, timestamp: Double(index))
                let samples = frame?.samples ?? []
                let seen = samples.map(\.id)
                XCTAssertEqual(Set(seen).count, seen.count, "\(sequence)")
                if previous.isEmpty && subset.isEmpty { XCTAssertNil(frame, "\(sequence)") }

                for id in subset {
                    let phase = samples.first { $0.id == id }?.phase
                    XCTAssertEqual(phase, previous[id] == nil ? .began : .moved, "\(sequence)")
                    var output = samples.first { $0.id == id }
                    output?.phase = .moved
                    var expected = inputs.first { $0.id == id }
                    expected?.phase = .moved
                    XCTAssertEqual(output, expected, "\(sequence)")
                }
                for sample in samples where sample.phase == .ended {
                    XCTAssertNotNil(previous[sample.id], "\(sequence)")
                    XCTAssertFalse(subset.contains(sample.id), "\(sequence)")
                    XCTAssertEqual(sample.y, previous[sample.id], "\(sequence)")
                }
                for id in previous.keys where !subset.contains(id) {
                    XCTAssertEqual(samples.filter { $0.id == id && $0.phase == .ended }.count, 1, "\(sequence)")
                }
                previous = Dictionary(uniqueKeysWithValues: subset.map { ($0, y) })
            }
        }

        var level: [[[Int32]]] = [[]]
        var sequences: [[[Int32]]] = []
        for _ in 0..<4 {
            level = level.flatMap { base in subsets.map { base + [$0] } }
            sequences += level
        }
        XCTAssertEqual(sequences.count, 8 + 64 + 512 + 4096)
        sequences.forEach(run)
    }
}
