import CoreFoundation
import Darwin
import Foundation

typealias MTDeviceRef = UnsafeMutableRawPointer
typealias ContactCallback = @convention(c) (
    MTDeviceRef?,
    UnsafeMutableRawPointer?,
    Int32,
    Double,
    Int32
) -> Void
typealias CreateList = @convention(c) () -> Unmanaged<CFArray>?
typealias RegisterCallback = @convention(c) (MTDeviceRef, ContactCallback) -> Void
typealias StartDevice = @convention(c) (MTDeviceRef, Int32) -> Void
typealias StopDevice = @convention(c) (MTDeviceRef) -> Void
typealias GetDimensions = @convention(c) (
    MTDeviceRef,
    UnsafeMutablePointer<Int32>,
    UnsafeMutablePointer<Int32>
) -> Int32

struct Point {
    var x: Float
    var y: Float
}

struct Vector {
    var position: Point
    var velocity: Point
}

struct Contact {
    var frame: Int32
    var timestamp: Double
    var pathIndex: Int32
    var state: Int32
    var fingerID: Int32
    var handID: Int32
    var normalized: Vector
    var zTotal: Float
    var unknown2: Int32
    var angle: Float
    var majorAxis: Float
    var minorAxis: Float
    var absolute: Vector
    var unknown3: Int32
    var unknown4: Int32
    var zDensity: Float
}

let path = "/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport"
guard let handle = dlopen(path, RTLD_NOW) else {
    print("dlopen failed")
    exit(1)
}

func symbol<T>(_ name: String, as type: T.Type) -> T? {
    guard let pointer = dlsym(handle, name) else { return nil }
    return unsafeBitCast(pointer, to: T.self)
}

guard let create = symbol("MTDeviceCreateList", as: CreateList.self),
      let register = symbol("MTRegisterContactFrameCallback", as: RegisterCallback.self),
      let start = symbol("MTDeviceStart", as: StartDevice.self),
      let stop = symbol("MTDeviceStop", as: StopDevice.self),
      let dimensions = symbol("MTDeviceGetSensorSurfaceDimensions", as: GetDimensions.self) else {
    print("symbols missing")
    exit(1)
}

let callback: ContactCallback = { _, contacts, count, timestamp, _ in
    guard let contacts, count > 0 else { return }
    let buffer = UnsafeBufferPointer(
        start: contacts.assumingMemoryBound(to: Contact.self),
        count: Int(count)
    )
    for contact in buffer {
        guard contact.state != 0, contact.pathIndex != 0 else { continue }
        print(String(
            format: "t=%.2f id=%d st=%d x=%.3f y=%.3f z=%.3f ang=%.1f maj=%.3f min=%.3f dens=%.3f",
            timestamp,
            contact.pathIndex,
            contact.state,
            contact.normalized.position.x,
            contact.normalized.position.y,
            contact.zTotal,
            contact.angle,
            contact.majorAxis,
            contact.minorAxis,
            contact.zDensity
        ))
    }
}

guard let listRef = create() else {
    print("no list")
    exit(1)
}

let list = listRef.takeRetainedValue()
var deviceRef: MTDeviceRef?
for index in 0..<CFArrayGetCount(list) {
    guard let pointer = CFArrayGetValueAtIndex(list, index) else { continue }
    let candidate = UnsafeMutableRawPointer(mutating: pointer)
    var first: Int32 = 0
    var second: Int32 = 0
    dimensions(candidate, &first, &second)
    print("device \(index): \(first) x \(second)")
    if min(first, second) > 1000 {
        deviceRef = candidate
    }
}

guard let device = deviceRef else {
    print("no trackpad selected")
    exit(1)
}

register(device, callback)
start(device, 0)
print("listening for 50 seconds... type, slide, then double-tap now")

RunLoop.current.run(until: Date().addingTimeInterval(50))
stop(device)
print("done")
