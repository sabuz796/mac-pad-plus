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

    private func volumeScalar(device: AudioDeviceID) -> Float? {
        AudioChannels.read(kAudioDevicePropertyVolumeScalar, scope: kAudioDevicePropertyScopeOutput, device: device, initial: Float32(0))
    }

    private func setVolumeScalar(device: AudioDeviceID, value: Float) -> Bool {
        AudioChannels.write(kAudioDevicePropertyVolumeScalar, scope: kAudioDevicePropertyScopeOutput, device: device, value: value)
    }

    private func mute(device: AudioDeviceID) -> Bool? {
        AudioChannels.read(kAudioDevicePropertyMute, scope: kAudioDevicePropertyScopeOutput, device: device, initial: UInt32(0)).map { $0 != 0 }
    }

    private func setMute(device: AudioDeviceID, muted: Bool) -> Bool {
        AudioChannels.write(kAudioDevicePropertyMute, scope: kAudioDevicePropertyScopeOutput, device: device, value: UInt32(muted ? 1 : 0))
    }
}
