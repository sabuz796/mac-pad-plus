import CoreFoundation
import Darwin
import Foundation

typealias MTDeviceRef = UnsafeMutableRawPointer
typealias CreateList = @convention(c) () -> Unmanaged<CFArray>?
typealias GetDimensions = @convention(c) (MTDeviceRef, UnsafeMutablePointer<Int32>, UnsafeMutablePointer<Int32>) -> Int32

let path = "/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport"
guard let handle = dlopen(path, RTLD_NOW) else {
    print("dlopen failed")
    exit(1)
}

guard let createPtr = dlsym(handle, "MTDeviceCreateList"),
      let dimensionsPtr = dlsym(handle, "MTDeviceGetSensorSurfaceDimensions") else {
    print("symbols missing")
    exit(1)
}

let create = unsafeBitCast(createPtr, to: CreateList.self)
let getDimensions = unsafeBitCast(dimensionsPtr, to: GetDimensions.self)

guard let listRef = create() else {
    print("no list")
    exit(1)
}

let list = listRef.takeRetainedValue()
let count = CFArrayGetCount(list)
print("devices: \(count)")

for index in 0..<count {
    guard let pointer = CFArrayGetValueAtIndex(list, index) else { continue }
    let device = UnsafeMutableRawPointer(mutating: pointer)
    var first: Int32 = 0
    var second: Int32 = 0
    let result = getDimensions(device, &first, &second)
    print("device \(index): result=\(result) first=\(first) second=\(second)")
}
