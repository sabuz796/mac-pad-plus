import AppKit
import MacPadCore
import QuartzCore

final class HapticService {
    static let shared = HapticService()

    private typealias CreateActuator = @convention(c) (UInt64) -> UnsafeMutableRawPointer?
    private typealias OpenActuator = @convention(c) (UnsafeMutableRawPointer) -> Int32
    private typealias IsOpenActuator = @convention(c) (UnsafeMutableRawPointer) -> Bool
    private typealias ActuateActuator = @convention(c) (UnsafeMutableRawPointer, Int32) -> Int32
    private typealias CloseActuator = @convention(c) (UnsafeMutableRawPointer) -> Void

    private var actuator: UnsafeMutableRawPointer?
    private var actuate: ActuateActuator?
    private var closeActuator: CloseActuator?
    private var actuatorReady = false

    private var lastTime: CFTimeInterval = 0

    private init() {}

    /// Prepares the private actuator. It is the only feedback that reaches the
    /// trackpad while another app is front.
    func prepare(deviceID: UInt64) {
        guard actuator == nil, deviceID != 0 else { return }
        let path = "/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport"
        guard let handle = dlopen(path, RTLD_NOW),
              let createSym = dlsym(handle, "MTActuatorCreateFromDeviceID"),
              let openSym = dlsym(handle, "MTActuatorOpen"),
              let isOpenSym = dlsym(handle, "MTActuatorIsOpen"),
              let actuateSym = dlsym(handle, "MTActuatorActuate"),
              let closeSym = dlsym(handle, "MTActuatorClose") else {
            return
        }

        let create = unsafeBitCast(createSym, to: CreateActuator.self)
        guard let created = create(deviceID) else { return }
        let open = unsafeBitCast(openSym, to: OpenActuator.self)
        let isOpen = unsafeBitCast(isOpenSym, to: IsOpenActuator.self)
        _ = open(created)
        actuator = created
        actuate = unsafeBitCast(actuateSym, to: ActuateActuator.self)
        closeActuator = unsafeBitCast(closeSym, to: CloseActuator.self)
        actuatorReady = isOpen(created)
    }

    func tick(strength: HapticStrength, atLimit: Bool) {
        guard strength != .off else { return }

        let now = CACurrentMediaTime()
        guard now - lastTime >= 0.02 else { return }
        lastTime = now

        let pattern: NSHapticFeedbackManager.FeedbackPattern
        if atLimit {
            pattern = .levelChange
        } else {
            switch strength {
            case .off:
                return
            case .light:
                pattern = .generic
            case .medium:
                pattern = .alignment
            case .strong:
                pattern = .levelChange
            }
        }

        if !NSApp.isActive, actuatorReady, let actuator, let actuate {
            _ = actuate(actuator, atLimit ? 2 : 1)
            return
        }

        NSHapticFeedbackManager.defaultPerformer.perform(pattern, performanceTime: .now)
    }

    deinit {
        if let actuator, let closeActuator {
            closeActuator(actuator)
        }
    }
}
