import CoreGraphics
import Foundation

private let cursorTapCallback: CGEventTapCallBack = { _, type, event, _ in
    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
        CursorFreeze.shared.reEnable()
        return Unmanaged.passUnretained(event)
    }

    if CursorFreeze.shared.isFrozen {
        return nil
    }

    return Unmanaged.passUnretained(event)
}

final class CursorFreeze {
    static let shared = CursorFreeze()

    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var timer: Timer?
    private var frozenPoint: CGPoint = .zero
    private var cursorHidden = false
    private let lock = NSLock()
    private var frozen = false

    private init() {}

    @discardableResult
    func start() -> Bool {
        guard tap == nil else { return true }

        let mask = CGEventMask(1 << CGEventType.mouseMoved.rawValue)
        guard let tap = CGEvent.tapCreate(
            tap: .cghidEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: cursorTapCallback,
            userInfo: nil
        ) else {
            return false
        }

        guard let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0) else {
            CGEvent.tapEnable(tap: tap, enable: false)
            return false
        }

        self.tap = tap
        self.source = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        // An active tap puts every pointer move on the system through this
        // app's main thread, so it stays off until a slide freezes the pointer.
        CGEvent.tapEnable(tap: tap, enable: false)
        return true
    }

    func stop() {
        // Release through the same path as a normal unfreeze, so the cursor
        // is warped back and re-associated when the event tap was unavailable.
        // The timer marks an applied freeze. `frozen` cannot: setFrozen(false)
        // clears it at once but applies the release later on main, which a
        // quit never reaches.
        if timer != nil {
            applyFrozen(false)
        }
        timer?.invalidate()
        timer = nil
        showCursorIfNeeded()
        if let tap {
            CGEvent.tapEnable(tap: tap, enable: false)
        }
        if let source {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        }
        tap = nil
        source = nil
        lock.lock()
        frozen = false
        lock.unlock()
    }

    func setFrozen(_ value: Bool) {
        lock.lock()
        let changed = frozen != value
        frozen = value
        lock.unlock()

        guard changed else { return }
        DispatchQueue.main.async { [weak self] in
            self?.applyFrozen(value)
        }
    }

    var isFrozen: Bool {
        lock.lock()
        defer { lock.unlock() }
        return frozen
    }

    fileprivate func reEnable() {
        if let tap, isFrozen {
            CGEvent.tapEnable(tap: tap, enable: true)
        }
    }

    private func applyFrozen(_ value: Bool) {
        if value {
            guard let point = CGEvent(source: nil)?.location else { return }
            frozenPoint = point

            if let tap {
                CGEvent.tapEnable(tap: tap, enable: true)
            } else {
                CGAssociateMouseAndMouseCursorPosition(0)
            }

            if !cursorHidden {
                cursorHidden = CGDisplayHideCursor(CGMainDisplayID()) == .success
            }

            timer?.invalidate()
            timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
                self?.holdCursor()
            }
        } else {
            timer?.invalidate()
            timer = nil
            showCursorIfNeeded()
            CGWarpMouseCursorPosition(frozenPoint)

            if let tap {
                CGEvent.tapEnable(tap: tap, enable: false)
            } else {
                CGAssociateMouseAndMouseCursorPosition(1)
            }
        }
    }

    private func holdCursor() {
        guard isFrozen else { return }
        CGWarpMouseCursorPosition(frozenPoint)
    }

    private func showCursorIfNeeded() {
        guard cursorHidden else { return }
        CGDisplayShowCursor(CGMainDisplayID())
        cursorHidden = false
    }

    deinit {
        stop()
    }
}
