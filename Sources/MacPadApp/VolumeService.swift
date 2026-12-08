import CoreAudio
import Foundation

final class VolumeService {
    private var lastUnmutedVolume: Float = 0.5

    func current() -> Float {
        guard let device = defaultOutputDevice() else { return 0 }
        return volumeScalar(device: device) ?? 0
    }

    func set(_ value: Float) {
        guard let device = defaultOutputDevice() else { return }
        let value = min(max(value, 0), 1)
        _ = setVolumeScalar(device: device, value: value)
        // A muted device ignores the new level. Unmute it, as the volume keys
        // do, so the level the HUD shows is the level the user hears.
        if value > 0.001, mute(device: device) == true {
            _ = setMute(device: device, muted: false)
        }
    }

    func isMuted() -> Bool {
        guard let device = defaultOutputDevice() else { return false }
        if let muted = mute(device: device) {
            return muted
        }
        return current() <= 0.001
    }

    func toggleMute() {
        guard let device = defaultOutputDevice() else { return }

        if let muted = mute(device: device) {
            _ = setMute(device: device, muted: !muted)
            return
        }

        let value = volumeScalar(device: device) ?? 0
        if value > 0.001 {
            lastUnmutedVolume = value
            _ = setVolumeScalar(device: device, value: 0)
        } else {
            _ = setVolumeScalar(device: device, value: lastUnmutedVolume)
        }
    }

    private func defaultOutputDevice() -> AudioDeviceID? {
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

    private func elements() -> [AudioObjectPropertyElement] {
        [
            kAudioObjectPropertyElementMain,
            AudioObjectPropertyElement(1),
            AudioObjectPropertyElement(2)
        ]
    }

    private func volumeScalar(device: AudioDeviceID) -> Float? {
        for element in elements() {
            var address = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyVolumeScalar,
                mScope: kAudioDevicePropertyScopeOutput,
                mElement: element
            )
            var value: Float32 = 0
            var size = UInt32(MemoryLayout<Float32>.size)
            if AudioObjectGetPropertyData(device, &address, 0, nil, &size, &value) == noErr {
                return value
            }
        }
        return nil
    }

    private func setVolumeScalar(device: AudioDeviceID, value: Float) -> Bool {
        // Master-less devices expose one element per channel, so once the
        // master write fails, every remaining element needs the write too.
        var wroteAny = false
        for (index, element) in elements().enumerated() {
            var address = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyVolumeScalar,
                mScope: kAudioDevicePropertyScopeOutput,
                mElement: element
            )
            var newValue = value
            if AudioObjectSetPropertyData(
                device,
                &address,
                0,
                nil,
                UInt32(MemoryLayout<Float>.size),
                &newValue
            ) == noErr {
                // A master write covers every channel.
                if index == 0 {
                    return true
                }
                wroteAny = true
            }
        }
        return wroteAny
    }

    private func mute(device: AudioDeviceID) -> Bool? {
        for element in elements() {
            var address = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyMute,
                mScope: kAudioDevicePropertyScopeOutput,
                mElement: element
            )
            var value: UInt32 = 0
            var size = UInt32(MemoryLayout<UInt32>.size)
            if AudioObjectGetPropertyData(device, &address, 0, nil, &size, &value) == noErr {
                return value != 0
            }
        }
        return nil
    }

    private func setMute(device: AudioDeviceID, muted: Bool) -> Bool {
        // Same rule as setVolumeScalar: a device with per-channel mute only
        // needs every channel written, or one channel stays live.
        var wroteAny = false
        for (index, element) in elements().enumerated() {
            var address = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyMute,
                mScope: kAudioDevicePropertyScopeOutput,
                mElement: element
            )
            var value: UInt32 = muted ? 1 : 0
            if AudioObjectSetPropertyData(
                device,
                &address,
                0,
                nil,
                UInt32(MemoryLayout<UInt32>.size),
                &value
            ) == noErr {
                if index == 0 {
                    return true
                }
                wroteAny = true
            }
        }
        return wroteAny
    }
}
