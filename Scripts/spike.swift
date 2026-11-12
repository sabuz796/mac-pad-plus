import Foundation
import CoreFoundation
import CoreGraphics
import Darwin

typealias MTDeviceRef = UnsafeMutableRawPointer

struct MTPoint {
    var x: Float
    var y: Float
}

struct MTContact {
    var frame: Int32
    var timestamp: Double
    var identifier: Int32
    var state: Int32
    var foo3: Int32
    var foo4: Int32
    var normalized: MTPoint
    var size: Float
    var zero1: Int32
    var angle: Float
    var majorAxis: Float
    var minorAxis: Float
    var absolute: MTPoint
    var zero2a: Int32
    var zero2b: Int32
    var density: Float
}

typealias MTContactCallback = @convention(c) (MTDeviceRef?, UnsafeMutableRawPointer?, Int32, Double, Int32) -> Void
typealias MTDeviceCreateListFunc = @convention(c) () -> Unmanaged<CFArray>?
typealias MTRegisterContactFrameCallbackFunc = @convention(c) (MTDeviceRef, MTContactCallback) -> Void
typealias MTDeviceStartFunc = @convention(c) (MTDeviceRef, Int32) -> Void
typealias MTDeviceStopFunc = @convention(c) (MTDeviceRef) -> Void

let frameworkPath = "/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport"

guard let handle = dlopen(frameworkPath, RTLD_NOW) else {
    print("dlopen failed: \(String(cString: dlerror()))")
    exit(1)
}

func loadSymbol<T>(_ name: String, as type: T.Type) -> T? {
    guard let pointer = dlsym(handle, name) else { return nil }
    return unsafeBitCast(pointer, to: T.self)
}

guard let createList = loadSymbol("MTDeviceCreateList", as: MTDeviceCreateListFunc.self),
      let register = loadSymbol("MTRegisterContactFrameCallback", as: MTRegisterContactFrameCallbackFunc.self),
      let start = loadSymbol("MTDeviceStart", as: MTDeviceStartFunc.self),
      let stop = loadSymbol("MTDeviceStop", as: MTDeviceStopFunc.self) else {
    print("missing symbols")
    exit(1)
}

print("symbols loaded")
print("MTContact size: \(MemoryLayout<MTContact>.size)")

let callback: MTContactCallback = { _, contacts, count, timestamp, frame in
    guard let contacts, count > 0 else { return }
    let buffer = UnsafeBufferPointer(
        start: contacts.assumingMemoryBound(to: MTContact.self),
        count: Int(count)
    )
    for contact in buffer {
        print(String(
            format: "frame=%d t=%.3f id=%d state=%d x=%.3f y=%.3f size=%.3f abs=(%.1f, %.1f)",
            frame,
            timestamp,
            contact.identifier,
            contact.state,
            contact.normalized.x,
            contact.normalized.y,
            contact.size,
            contact.absolute.x,
            contact.absolute.y
        ))
    }
}

guard let listRef = createList() else {
    print("no device list")
    exit(1)
}

let list = listRef.takeRetainedValue()
let count = CFArrayGetCount(list)
print("devices: \(count)")

for index in 0..<count {
    let pointer = CFArrayGetValueAtIndex(list, index)
    let device = unsafeBitCast(pointer, to: MTDeviceRef.self)
    register(device, callback)
    start(device, 0)
    print("started device \(index)")
}

print("touch the trackpad for 10 seconds...")
RunLoop.current.run(until: Date().addingTimeInterval(10))

for index in 0..<count {
    let pointer = CFArrayGetValueAtIndex(list, index)
    let device = unsafeBitCast(pointer, to: MTDeviceRef.self)
    stop(device)
}

print("done")
