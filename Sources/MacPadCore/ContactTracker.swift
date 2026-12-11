/// Turns the filtered contacts of each hardware frame into began, moved and
/// ended samples. The hardware reports only who is touching now.
public struct ContactTracker: Sendable {
    private var activeIDs: Set<Int32> = []
    private var lastPoints: [Int32: (x: Float, y: Float)] = [:]

    public init() {}

    /// `contacts` holds the surviving contacts of one frame; their `phase`
    /// is ignored and replaced. Returns nil when the frame has no samples.
    public mutating func update(contacts: [TouchSample], timestamp: Double) -> TouchFrame? {
        var samples: [TouchSample] = []
        var newIDs: Set<Int32> = []

        for contact in contacts {
            var sample = contact
            sample.phase = activeIDs.contains(contact.id) ? .moved : .began
            newIDs.insert(contact.id)
            lastPoints[contact.id] = (contact.x, contact.y)
            samples.append(sample)
        }

        for id in activeIDs.subtracting(newIDs) {
            if let point = lastPoints[id] {
                samples.append(TouchSample(
                    id: id,
                    phase: .ended,
                    x: point.x,
                    y: point.y,
                    minorAxis: 0,
                    timestamp: timestamp
                ))
            }
            lastPoints[id] = nil
        }

        activeIDs = newIDs
        return samples.isEmpty ? nil : TouchFrame(samples: samples, timestamp: timestamp)
    }
}
