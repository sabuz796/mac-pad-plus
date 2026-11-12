import CoreGraphics
import Foundation

final class PointerFreezeTester {
    static let shared = PointerFreezeTester()

    private var workItem: DispatchWorkItem?

    private init() {}

    func run() {
        workItem?.cancel()
        CursorFreeze.shared.start()
        CursorFreeze.shared.setFrozen(true)

        let work = DispatchWorkItem {
            CursorFreeze.shared.setFrozen(false)
        }
        workItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 3, execute: work)
    }
}
