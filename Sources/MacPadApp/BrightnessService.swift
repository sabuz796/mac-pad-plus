import CoreGraphics
import Foundation

private typealias GetBrightness = @convention(c) (UInt32, UnsafeMutablePointer<Float>) -> Int32
private typealias SetBrightness = @convention(c) (UInt32, Float) -> Int32

final class BrightnessService {
    private let framework = PrivateFramework(
        "/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices"
    )
    private let getBrightness: GetBrightness?
    private let setBrightness: SetBrightness?

    var isAvailable: Bool {
        getBrightness != nil && setBrightness != nil
    }

    init() {
        getBrightness = framework.symbol("DisplayServicesGetBrightness", as: GetBrightness.self)
        setBrightness = framework.symbol("DisplayServicesSetBrightness", as: SetBrightness.self)
    }

    func current() -> Float {
        guard let getBrightness else { return 0.5 }
        var value: Float = 0
        return getBrightness(builtInDisplay(), &value) == 0 ? value : 0.5
    }

    func set(_ value: Float) {
        guard let setBrightness else { return }
        _ = setBrightness(builtInDisplay(), min(max(value, 0), 1))
    }

    /// The edge controls the built-in screen even when an external display is
    /// main. Looked up per call, because displays come and go at runtime.
    private func builtInDisplay() -> CGDirectDisplayID {
        var count: UInt32 = 0
        guard CGGetOnlineDisplayList(0, nil, &count) == .success, count > 0 else {
            return CGMainDisplayID()
        }
        var displays = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetOnlineDisplayList(count, &displays, &count) == .success else {
            return CGMainDisplayID()
        }
        return displays.prefix(Int(count)).first { CGDisplayIsBuiltin($0) != 0 } ?? CGMainDisplayID()
    }
}
