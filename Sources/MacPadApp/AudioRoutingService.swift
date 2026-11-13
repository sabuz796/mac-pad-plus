import CoreAudio
import Foundation

/// Microphone mute and default output switching for the corner actions.
final class AudioRoutingService {
    static let shared = AudioRoutingService()

    private let defaults = UserDefaults.standard
    private let markerKey = "micMutedByApp"
    private let savedVolumeKey = "micSavedVolume"
    private let savedMutedKey = "micSavedMuted"
    private let savedUIDKey = "micSavedDeviceUID"

    private init() {}

    func micIsMuted() -> Bool? {
        guard let device = defaultDevice(kAudioHardwarePropertyDefaultInputDevice) else {
            return nil
        }
        if let muted = isMuted(device: device) {
            return muted
        }
        guard let volume = inputVolume(device: device) else { return nil }
        return volume <= 0.001
    }

    func toggleMicrophoneMute() -> Bool {
        guard let device = defaultDevice(kAudioHardwarePropertyDefaultInputDevice) else {
            return false
        }

        // One saved state exists. If it belongs to another mic, restore that
        // mic first, or this toggle would overwrite or clear its only record.
        if defaults.bool(forKey: markerKey),
           let savedUID = defaults.string(forKey: savedUIDKey),
           savedUID != deviceUID(device: device) {
            restoreIfNeeded()
        }

        if let muted = isMuted(device: device) {
            if muted {
                let ok = setMuted(device: device, muted: false)
                if ok { clearMarker() }
                return ok
            }
            remember(volume: inputVolume(device: device), muted: false, device: device)
            return setMuted(device: device, muted: true)
        }

        // Some inputs expose no mute property. Use the volume as a mute switch.
        guard let volume = inputVolume(device: device) else { return false }
        if volume > 0.001 {
            remember(volume: volume, muted: false, device: device)
            return setInputVolume(device: device, value: 0)
        }
        // No saved volume means this app did not silence the mic. Full gain
        // could clip a live call, so fall back to half.
        let saved = defaults.object(forKey: savedVolumeKey) as? Double ?? 0.5
        let ok = setInputVolume(device: device, value: Float(saved))
        if ok { clearMarker() }
        return ok
    }

    /// Undoes a mute that a crash left behind.
    func restoreIfNeeded() {
        guard defaults.bool(forKey: markerKey) else { return }
        // The saved values belong to the mic that was muted, which may no
        // longer be the default input. Restore that mic, found by its UID.
        let device: AudioDeviceID?
        if let savedUID = defaults.string(forKey: savedUIDKey) {
            device = inputDevice(uid: savedUID)
        } else {
            device = defaultDevice(kAudioHardwarePropertyDefaultInputDevice)
        }
        // An unplugged mic keeps its record, so it is restored when it is back.
        guard let device else { return }
        if let saved = defaults.object(forKey: savedVolumeKey) as? Double {
            _ = setInputVolume(device: device, value: Float(saved))
        }
        if isMuted(device: device) != nil {
            _ = setMuted(device: device, muted: defaults.bool(forKey: savedMutedKey))
        }
        clearMarker()
    }

    private func remember(volume: Float?, muted: Bool, device: AudioDeviceID) {
        defaults.set(true, forKey: markerKey)
        defaults.set(muted, forKey: savedMutedKey)
        if let volume {
            defaults.set(Double(volume), forKey: savedVolumeKey)
        }
        if let uid = deviceUID(device: device) {
            defaults.set(uid, forKey: savedUIDKey)
        } else {
            defaults.removeObject(forKey: savedUIDKey)
        }
    }

    func clearMarker() {
        defaults.removeObject(forKey: markerKey)
        defaults.removeObject(forKey: savedVolumeKey)
        defaults.removeObject(forKey: savedMutedKey)
        defaults.removeObject(forKey: savedUIDKey)
    }

    func selectNextOutput() -> Bool {
        let devices = outputDevices()
        guard !devices.isEmpty,
              let current = defaultDevice(kAudioHardwarePropertyDefaultOutputDevice) else {
            return false
        }
        // Try every device after the current one. A current device outside
        // the list (one that cannot be default) leaves every device a candidate.
        let candidates: [AudioDeviceID]
        if let start = devices.firstIndex(of: current) {
            candidates = (1..<devices.count).map { devices[(start + $0) % devices.count] }
        } else {
            candidates = devices
        }
        for device in candidates where setDefaultOutputDevice(device) {
            return true
        }
        return false
    }

    private func defaultDevice(_ selector: AudioObjectPropertySelector) -> AudioDeviceID? {
        var device = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: selector,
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
        return result == noErr && device != kAudioObjectUnknown ? device : nil
    }

    private func outputDevices() -> [AudioDeviceID] {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDevices,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            &size
        ) == noErr else {
            return []
        }

        var devices = [AudioDeviceID](repeating: 0, count: Int(size) / MemoryLayout<AudioDeviceID>.size)
        guard !devices.isEmpty else { return [] }
        let result = devices.withUnsafeMutableBytes {
            AudioObjectGetPropertyData(
                AudioObjectID(kAudioObjectSystemObject),
                &address,
                0,
                nil,
                &size,
                $0.baseAddress!
            )
        }
        guard result == noErr else { return [] }
        return devices.filter { hasOutputStream($0) && canBeDefault($0) }
    }

    private func canBeDefault(_ device: AudioDeviceID) -> Bool {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyDeviceCanBeDefaultDevice,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        var value: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        guard AudioObjectGetPropertyData(device, &address, 0, nil, &size, &value) == noErr else {
            return false
        }
        return value != 0
    }

    private func hasOutputStream(_ device: AudioDeviceID) -> Bool {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyStreams,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        var size: UInt32 = 0
        return AudioObjectGetPropertyDataSize(device, &address, 0, nil, &size) == noErr && size > 0
    }

    private func setDefaultOutputDevice(_ device: AudioDeviceID) -> Bool {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var value = device
        return AudioObjectSetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            UInt32(MemoryLayout<AudioDeviceID>.size),
            &value
        ) == noErr
    }

    private func isMuted(device: AudioDeviceID) -> Bool? {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyMute,
            mScope: kAudioDevicePropertyScopeInput,
            mElement: kAudioObjectPropertyElementMain
        )
        var value: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        guard AudioObjectGetPropertyData(device, &address, 0, nil, &size, &value) == noErr else {
            return nil
        }
        return value != 0
    }

    private func setMuted(device: AudioDeviceID, muted: Bool) -> Bool {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyMute,
            mScope: kAudioDevicePropertyScopeInput,
            mElement: kAudioObjectPropertyElementMain
        )
        var value: UInt32 = muted ? 1 : 0
        return AudioObjectSetPropertyData(
            device,
            &address,
            0,
            nil,
            UInt32(MemoryLayout<UInt32>.size),
            &value
        ) == noErr
    }

    private func inputVolume(device: AudioDeviceID) -> Float? {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyVolumeScalar,
            mScope: kAudioDevicePropertyScopeInput,
            mElement: kAudioObjectPropertyElementMain
        )
        var value: Float32 = 0
        var size = UInt32(MemoryLayout<Float32>.size)
        guard AudioObjectGetPropertyData(device, &address, 0, nil, &size, &value) == noErr else {
            return nil
        }
        return value
    }

    private func deviceUID(device: AudioDeviceID) -> String? {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyDeviceUID,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        // The property returns a +1 CFString, so the caller releases it.
        var value: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(device, &address, 0, nil, &size, &value) == noErr,
              let uid = value else {
            return nil
        }
        return uid.takeRetainedValue() as String
    }

    private func inputDevice(uid: String) -> AudioDeviceID? {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyTranslateUIDToDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var qualifier = uid as CFString
        var device = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        // The qualifier is a pointer to the CFString reference, as the
        // property expects; the explicit pointer makes that intent clear.
        let result = withUnsafePointer(to: &qualifier) { pointer in
            AudioObjectGetPropertyData(
                AudioObjectID(kAudioObjectSystemObject),
                &address,
                UInt32(MemoryLayout<CFString>.size),
                pointer,
                &size,
                &device
            )
        }
        return result == noErr && device != kAudioObjectUnknown ? device : nil
    }

    private func setInputVolume(device: AudioDeviceID, value: Float) -> Bool {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyVolumeScalar,
            mScope: kAudioDevicePropertyScopeInput,
            mElement: kAudioObjectPropertyElementMain
        )
        var newValue = value
        return AudioObjectSetPropertyData(
            device,
            &address,
            0,
            nil,
            UInt32(MemoryLayout<Float32>.size),
            &newValue
        ) == noErr
    }
}
