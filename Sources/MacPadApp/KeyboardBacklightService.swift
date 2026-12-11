import AppKit
import Foundation
import ObjectiveC

/// Keyboard backlight control.
///
/// Reading and smooth writing use `CoreBrightness` `KeyboardBrightnessClient`.
/// The private setter is ignored while the backlight is suppressed, so the
/// system illumination keys stay as the fallback.
final class KeyboardBacklightService {
    private typealias GetBrightness = @convention(c) (AnyObject, Selector, UInt32) -> Float
    private typealias SetBrightness = @convention(c) (AnyObject, Selector, Float, UInt32) -> Bool
    private typealias GetFlag = @convention(c) (AnyObject, Selector, UInt32) -> Bool

    private let client: NSObject?
    private let keyboardID: UInt32
    private let getBrightness: GetBrightness?
    private let setBrightness: SetBrightness?
    private let isSuppressed: GetFlag?
    private let setSelector = NSSelectorFromString("setBrightness:forKeyboard:")
    private let suppressedSelector = NSSelectorFromString("isBacklightSuppressedOnKeyboard:")
    private let getSelector = NSSelectorFromString("brightnessForKeyboard:")
    private let idsSelector = NSSelectorFromString("copyKeyboardBacklightIDs")

    init() {
        _ = dlopen(
            "/System/Library/PrivateFrameworks/CoreBrightness.framework/CoreBrightness",
            RTLD_NOW
        )
        guard let cls = NSClassFromString("KeyboardBrightnessClient") as? NSObject.Type else {
            client = nil
            keyboardID = 0
            getBrightness = nil
            setBrightness = nil
            isSuppressed = nil
            return
        }

        let object = cls.init()
        // perform raises on a missing selector, so it must be checked first.
        guard object.responds(to: idsSelector), object.responds(to: getSelector) else {
            client = nil
            keyboardID = 0
            getBrightness = nil
            setBrightness = nil
            isSuppressed = nil
            return
        }
        client = object
        let ids = (object.perform(idsSelector)?
            .takeRetainedValue() as? [NSNumber]) ?? []
        keyboardID = ids.first?.uint32Value ?? 0
        getBrightness = class_getMethodImplementation(cls, getSelector)
            .map { unsafeBitCast($0, to: GetBrightness.self) }
        // A missing selector would crash the call, so each is checked first.
        setBrightness = object.responds(to: setSelector)
            ? class_getMethodImplementation(cls, setSelector).map { unsafeBitCast($0, to: SetBrightness.self) }
            : nil
        isSuppressed = object.responds(to: suppressedSelector)
            ? class_getMethodImplementation(cls, suppressedSelector).map { unsafeBitCast($0, to: GetFlag.self) }
            : nil
    }

    var isAvailable: Bool {
        client != nil && keyboardID != 0 && getBrightness != nil
    }

    func current() -> Float {
        guard let client, let getBrightness else { return 0 }
        return getBrightness(client, getSelector, keyboardID)
    }

    /// Whether `set` can work now, so the slide needs no Accessibility.
    var canSet: Bool {
        guard let client, setBrightness != nil else { return false }
        if let isSuppressed { return !isSuppressed(client, suppressedSelector, keyboardID) }
        return true
    }

    /// Sets any level at once. Returns false when the setter is missing or the
    /// light is suppressed, so the caller can post keys instead.
    func set(_ value: Float) -> Bool {
        guard let client, let setBrightness else { return false }
        if let isSuppressed, isSuppressed(client, suppressedSelector, keyboardID) {
            return false
        }
        return setBrightness(client, setSelector, min(max(value, 0), 1), keyboardID)
    }

    func step(up: Bool) {
        // 21 is illumination up, 22 is illumination down.
        postSystemKey(up ? 21 : 22)
    }
}
