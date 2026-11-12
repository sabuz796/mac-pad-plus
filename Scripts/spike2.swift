import Foundation
import AppKit
import CoreAudio
import CoreGraphics
import Darwin

func loadSymbol<T>(_ handle: UnsafeMutableRawPointer, _ name: String, as type: T.Type) -> T? {
    guard let pointer = dlsym(handle, name) else { return nil }
    return unsafeBitCast(pointer, to: T.self)
}

// Brightness
let displayPath = "/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices"
if let handle = dlopen(displayPath, RTLD_NOW) {
    typealias GetBrightness = @convention(c) (UInt32, UnsafeMutablePointer<Float>) -> Int32
    typealias SetBrightness = @convention(c) (UInt32, Float) -> Int32
    if let getBrightness = loadSymbol(handle, "DisplayServicesGetBrightness", as: GetBrightness.self),
       let setBrightness = loadSymbol(handle, "DisplayServicesSetBrightness", as: SetBrightness.self) {
        let display = CGMainDisplayID()
        var value: Float = 0
        let getResult = getBrightness(display, &value)
        print("brightness get result=\(getResult) value=\(value)")
        let target = min(max(value + 0.1, 0.05), 0.95)
        let setResult = setBrightness(display, target)
        print("brightness set result=\(setResult) target=\(target)")
        Thread.sleep(forTimeInterval: 0.6)
        let restoreResult = setBrightness(display, value)
        print("brightness restore result=\(restoreResult) value=\(value)")
    } else {
        print("brightness symbols missing")
    }
} else {
    print("DisplayServices load failed")
}

// Volume
func defaultOutputDevice() -> AudioDeviceID? {
    var device = AudioDeviceID(0)
    var size = UInt32(MemoryLayout<AudioDeviceID>.size)
    var address = AudioObjectPropertyAddress(
        mSelector: kAudioHardwarePropertyDefaultOutputDevice,
        mScope: kAudioObjectPropertyScopeGlobal,
        mElement: kAudioObjectPropertyElementMain
    )
    let result = AudioObjectGetPropertyData(
        AudioObjectID(kAudioObjectSystemObject),
        &address,
        0,
        nil,
        &size,
        &device
    )
    return result == noErr ? device : nil
}

func volumeScalar(device: AudioDeviceID) -> Float? {
    for element in [kAudioObjectPropertyElementMain, AudioObjectPropertyElement(1), AudioObjectPropertyElement(2)] {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyVolumeScalar,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: element
        )
        var value: Float32 = 0
        var size = UInt32(MemoryLayout<Float32>.size)
        let result = AudioObjectGetPropertyData(device, &address, 0, nil, &size, &value)
        if result == noErr {
            return value
        }
    }
    return nil
}

func setVolumeScalar(device: AudioDeviceID, value: Float) -> Bool {
    for element in [kAudioObjectPropertyElementMain, AudioObjectPropertyElement(1), AudioObjectPropertyElement(2)] {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyVolumeScalar,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: element
        )
        var newValue = value
        let result = AudioObjectSetPropertyData(
            device,
            &address,
            0,
            nil,
            UInt32(MemoryLayout<Float>.size),
            &newValue
        )
        if result == noErr {
            return true
        }
    }
    return false
}

if let device = defaultOutputDevice(), let volume = volumeScalar(device: device) {
    print("volume device=\(device) value=\(volume)")
    let target = max(volume - 0.1, 0.05)
    print("volume set success=\(setVolumeScalar(device: device, value: target)) target=\(target)")
    Thread.sleep(forTimeInterval: 0.4)
    print("volume restore success=\(setVolumeScalar(device: device, value: volume)) value=\(volume)")
} else {
    print("volume unavailable")
}

// Haptics
_ = NSApplication.shared
NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
print("haptic fired")
Thread.sleep(forTimeInterval: 0.3)
