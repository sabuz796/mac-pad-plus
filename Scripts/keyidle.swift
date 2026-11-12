import CoreGraphics
import Foundation

for _ in 0..<40 {
    let idle = CGEventSource.secondsSinceLastEventType(
        .combinedSessionState,
        eventType: .keyDown
    )
    print(String(format: "%.3f", idle))
    Thread.sleep(forTimeInterval: 0.5)
}
