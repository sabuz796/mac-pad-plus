import AppKit
import Foundation
import ObjectiveC

/// Keyboard backlight control.
///
/// Reading uses `CoreBrightness` `KeyboardBrightnessClient`. Writing posts the
/// system illumination keys, because the private setter is ignored while the
/// backlight is suppressed.
final class KeyboardBacklightService {
    private typealias GetBrightness = @convention(c) (AnyObject, Selector, UInt32) -> Float

    private let client: NSObject?
    private let keyboardID: UInt32
    private let getBrightness: GetBrightness?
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
            return
        }

        let object = cls.init()
        // perform raises on a missing selector, so it must be checked first.
        guard object.responds(to: idsSelector), object.responds(to: getSelector) else {
            client = nil
            keyboardID = 0
            getBrightness = nil
            return
        }
        client = object
        let ids = (object.perform(idsSelector)?
            .takeRetainedValue() as? [NSNumber]) ?? []
        keyboardID = ids.first?.uint32Value ?? 0
        getBrightness = class_getMethodImplementation(cls, getSelector)
            .map { unsafeBitCast($0, to: GetBrightness.self) }
    }

    var isAvailable: Bool {
        client != nil && keyboardID != 0 && getBrightness != nil
    }

    func current() -> Float {
        guard let client, let getBrightness else { return 0 }
        return getBrightness(client, getSelector, keyboardID)
    }

    func step(up: Bool) {
        // 21 is illumination up, 22 is illumination down.
        postKey(up ? 21 : 22)
    }

    private func postKey(_ key: Int) {
        for isDown in [true, false] {
            let data1 = (key << 16) | ((isDown ? 0x0A : 0x0B) << 8)
            guard let event = NSEvent.otherEvent(
                with: .systemDefined,
                location: .zero,
                modifierFlags: [],
                timestamp: 0,
                windowNumber: 0,
                context: nil,
                subtype: 8,
                data1: Int(data1),
                data2: -1
            ) else {
                continue
            }
            event.cgEvent?.post(tap: .cghidEventTap)
        }
    }
}
