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
        return getBrightness(CGMainDisplayID(), &value) == 0 ? value : 0.5
    }

    func set(_ value: Float) {
        guard let setBrightness else { return }
        _ = setBrightness(CGMainDisplayID(), min(max(value, 0), 1))
    }
}
