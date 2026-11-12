import CoreFoundation
import Darwin
import Foundation
import MacPadCore

private typealias MTDeviceRef = UnsafeMutableRawPointer
private typealias MTContactCallback = @convention(c) (
    MTDeviceRef?,
    UnsafeMutableRawPointer?,
    Int32,
    Double,
    Int32
) -> Void
private typealias MTDeviceCreateListFunc = @convention(c) () -> Unmanaged<CFArray>?
private typealias MTRegisterContactFrameCallbackFunc = @convention(c) (MTDeviceRef, MTContactCallback) -> Void
private typealias MTUnregisterContactFrameCallbackFunc = @convention(c) (MTDeviceRef, MTContactCallback) -> Void
private typealias MTDeviceStartFunc = @convention(c) (MTDeviceRef, Int32) -> Void
private typealias MTDeviceStopFunc = @convention(c) (MTDeviceRef) -> Void
private typealias MTDeviceIDFunc = @convention(c) (MTDeviceRef, UnsafeMutablePointer<UInt64>) -> Int32
private typealias MTDeviceDimensionsFunc = @convention(c) (
    MTDeviceRef,
    UnsafeMutablePointer<Int32>,
    UnsafeMutablePointer<Int32>
) -> Int32

private struct MTPoint {
    var x: Float
    var y: Float
}

private struct MTVector {
    var position: MTPoint
    var velocity: MTPoint
}

private struct MTContact {
    var frame: Int32
    var timestamp: Double
    var pathIndex: Int32
    var state: Int32
    var fingerID: Int32
    var handID: Int32
    var normalized: MTVector
    var zTotal: Float
    var unknown2: Int32
    var angle: Float
    var majorAxis: Float
    var minorAxis: Float
    var absolute: MTVector
    var unknown3: Int32
    var unknown4: Int32
    var zDensity: Float
}

private let contactCallback: MTContactCallback = { _, contacts, count, timestamp, _ in
    guard let source = MultitouchSource.shared else { return }
    source.handle(contacts: contacts, count: count, timestamp: timestamp)
}

final class MultitouchSource {
    fileprivate static var shared: MultitouchSource?

    private var framework: PrivateFramework?
    private var devices: [MTDeviceRef] = []
    private var unregister: MTUnregisterContactFrameCallbackFunc?
    private var stopDevice: MTDeviceStopFunc?
    private var onFrame: ((TouchFrame) -> Void)?
    private var isRunning = false
    private var activeIDs: Set<Int32> = []
    private var lastPoints: [Int32: MTPoint] = [:]

    private(set) var lastError: String?
    private(set) var deviceID: UInt64 = 0

    func start(onFrame: @escaping (TouchFrame) -> Void) -> Bool {
        if isRunning {
            self.onFrame = onFrame
            return true
        }

        self.onFrame = onFrame

        let framework = PrivateFramework(
            "/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport"
        )

        guard let create = framework.symbol("MTDeviceCreateList", as: MTDeviceCreateListFunc.self),
              let register = framework.symbol("MTRegisterContactFrameCallback", as: MTRegisterContactFrameCallbackFunc.self),
              let startDevice = framework.symbol("MTDeviceStart", as: MTDeviceStartFunc.self),
              let stopDevice = framework.symbol("MTDeviceStop", as: MTDeviceStopFunc.self) else {
            lastError = "Trackpad input is unavailable on this Mac."
            return false
        }

        guard let listRef = create() else {
            lastError = "No trackpad was found."
            return false
        }

        let list = listRef.takeRetainedValue()
        let count = CFArrayGetCount(list)
        guard count > 0 else {
            lastError = "No trackpad was found."
            return false
        }

        var devices: [MTDeviceRef] = []
        for index in 0..<count {
            guard let pointer = CFArrayGetValueAtIndex(list, index) else { continue }
            devices.append(UnsafeMutableRawPointer(mutating: pointer))
        }

        guard !devices.isEmpty else {
            lastError = "No trackpad was found."
            return false
        }

        // The list can include the Touch Bar. A real trackpad has a
        // substantial second dimension; the Touch Bar is a thin strip.
        let getDimensions = framework.symbol(
            "MTDeviceGetSensorSurfaceDimensions",
            as: MTDeviceDimensionsFunc.self
        )
        var selected: MTDeviceRef?
        var bestMinimum: Int32 = -1
        if let getDimensions {
            for device in devices {
                var first: Int32 = 0
                var second: Int32 = 0
                guard getDimensions(device, &first, &second) == 0 else { continue }
                let minimum = min(first, second)
                if minimum > bestMinimum {
                    bestMinimum = minimum
                    selected = device
                }
            }
        }

        guard let selected = selected ?? devices.last else {
            lastError = "No trackpad was found."
            return false
        }
        devices = [selected]
        if let getDeviceID = framework.symbol("MTDeviceGetDeviceID", as: MTDeviceIDFunc.self) {
            var value: UInt64 = 0
            if getDeviceID(selected, &value) == 0 {
                deviceID = value
            }
        }

        let unregister = framework.symbol(
            "MTUnregisterContactFrameCallback",
            as: MTUnregisterContactFrameCallbackFunc.self
        )

        self.framework = framework
        self.devices = devices
        self.unregister = unregister
        self.stopDevice = stopDevice
        activeIDs = []
        lastPoints = [:]

        MultitouchSource.shared = self
        isRunning = true
        for device in devices {
            register(device, contactCallback)
            startDevice(device, 0)
        }
        lastError = nil
        return true
    }

    func stop() {
        if let stopDevice {
            for device in devices {
                unregister?(device, contactCallback)
                stopDevice(device)
            }
        }
        devices = []
        unregister = nil
        stopDevice = nil
        framework = nil
        onFrame = nil
        isRunning = false
        activeIDs = []
        lastPoints = [:]
        MultitouchSource.shared = nil
    }

    fileprivate func handle(
        contacts: UnsafeMutableRawPointer?,
        count: Int32,
        timestamp: Double
    ) {
        guard isRunning, let onFrame else { return }

        guard let contacts, count > 0 else {
            emitLift(onFrame: onFrame, timestamp: timestamp)
            return
        }

        let buffer = UnsafeBufferPointer(
            start: contacts.assumingMemoryBound(to: MTContact.self),
            count: Int(count)
        )

        var samples: [TouchSample] = []
        var newIDs: Set<Int32> = []

        for contact in buffer {
            guard contact.state != 0, contact.pathIndex != 0 else { continue }

            let point = contact.normalized.position
            guard point.x >= -0.05, point.x <= 1.05,
                  point.y >= -0.05, point.y <= 1.05 else {
                continue
            }

            let phase: TouchSample.Phase = activeIDs.contains(contact.pathIndex) ? .moved : .began
            newIDs.insert(contact.pathIndex)
            lastPoints[contact.pathIndex] = point

            samples.append(TouchSample(
                id: contact.pathIndex,
                phase: phase,
                x: point.x,
                y: point.y,
                minorAxis: contact.minorAxis,
                majorAxis: contact.majorAxis,
                timestamp: timestamp
            ))
        }

        if newIDs.isEmpty {
            emitLift(onFrame: onFrame, timestamp: timestamp)
            return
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
        guard !samples.isEmpty else { return }
        onFrame(TouchFrame(samples: samples, timestamp: timestamp))
    }

    private func emitLift(onFrame: (TouchFrame) -> Void, timestamp: Double) {
        guard !activeIDs.isEmpty else { return }

        var samples: [TouchSample] = []
        for id in activeIDs {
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
        }

        activeIDs = []
        lastPoints = [:]
        guard !samples.isEmpty else { return }
        onFrame(TouchFrame(samples: samples, timestamp: timestamp))
    }
}
