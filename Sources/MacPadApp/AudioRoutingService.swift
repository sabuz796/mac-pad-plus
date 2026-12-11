import CoreAudio
import Foundation

/// Microphone mute and default output switching for the corner actions.
final class AudioRoutingService {
    static let shared = AudioRoutingService()

    private let defaults = UserDefaults.standard
    // One record per mic the app muted, keyed by device UID, so muting one mic
    // never touches the saved volume of another: [uid: ["volume": Double]].
    // Records survive a quit, so the next unmute restores the person's level.
    // Nothing restores them at launch: a mute is the person's choice, and
    // turning a mic back on by itself would make it live without notice.
    private let savedMicsKey = "micSavedStates"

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
        let uid = deviceUID(device: device)

        if let muted = isMuted(device: device) {
            if muted {
                let ok = setMuted(device: device, muted: false)
                if ok { forget(uid: uid) }
                return ok
            }
            return setMuted(device: device, muted: true)
        }

        // Some inputs expose no mute property. Use the volume as a mute switch.
        guard let volume = inputVolume(device: device) else { return false }
        if volume > 0.001 {
            remember(volume: volume, uid: uid)
            return setInputVolume(device: device, value: 0)
        }
        // No saved volume means this app did not silence the mic. Full gain
        // could clip a live call, so fall back to half.
        let saved = uid.flatMap { savedMics()[$0]?["volume"] as? Double } ?? 0.5
        let ok = setInputVolume(device: device, value: Float(saved))
        if ok { forget(uid: uid) }
        return ok
    }

    private func savedMics() -> [String: [String: Any]] {
        defaults.dictionary(forKey: savedMicsKey) as? [String: [String: Any]] ?? [:]
    }

    // A mic without a UID cannot be found again later, so it gets no record.
    private func remember(volume: Float?, uid: String?) {
        guard let uid else { return }
        var mics = savedMics()
        var state: [String: Any] = [:]
        state["volume"] = volume.map { Double($0) }
        mics[uid] = state
        defaults.set(mics, forKey: savedMicsKey)
    }

    private func forget(uid: String?) {
        guard let uid else { return }
        var mics = savedMics()
        mics[uid] = nil
        defaults.set(mics, forKey: savedMicsKey)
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
        AudioChannels.read(kAudioDevicePropertyMute, scope: kAudioDevicePropertyScopeInput, device: device, initial: UInt32(0)).map { $0 != 0 }
    }

    private func setMuted(device: AudioDeviceID, muted: Bool) -> Bool {
        AudioChannels.write(kAudioDevicePropertyMute, scope: kAudioDevicePropertyScopeInput, device: device, value: UInt32(muted ? 1 : 0))
    }

    private func inputVolume(device: AudioDeviceID) -> Float? {
        AudioChannels.read(kAudioDevicePropertyVolumeScalar, scope: kAudioDevicePropertyScopeInput, device: device, initial: Float32(0))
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

    private func setInputVolume(device: AudioDeviceID, value: Float) -> Bool {
        AudioChannels.write(kAudioDevicePropertyVolumeScalar, scope: kAudioDevicePropertyScopeInput, device: device, value: value)
    }
}

/// Mute and volume for one scope (input or output). Some devices expose
/// them per channel only, with no master, so every real channel counts.
enum AudioChannels {
    /// The master, then every channel the device has in this scope.
    private static func elements(device: AudioDeviceID, scope: AudioObjectPropertyScope) -> [AudioObjectPropertyElement] {
        // A mono device has one channel; asking for a second would read as a failed write.
        let count = max(channelCount(device: device, scope: scope), 1)
        return [kAudioObjectPropertyElementMain] + (1...count).map { AudioObjectPropertyElement($0) }
    }

    private static func channelCount(device: AudioDeviceID, scope: AudioObjectPropertyScope) -> Int {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyStreamConfiguration,
            mScope: scope,
            mElement: kAudioObjectPropertyElementMain
        )
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(device, &address, 0, nil, &size) == noErr, size > 0 else { return 0 }
        let raw = UnsafeMutableRawPointer.allocate(byteCount: Int(size), alignment: MemoryLayout<AudioBufferList>.alignment)
        defer { raw.deallocate() }
        guard AudioObjectGetPropertyData(device, &address, 0, nil, &size, raw) == noErr else { return 0 }
        let buffers = UnsafeMutableAudioBufferListPointer(raw.assumingMemoryBound(to: AudioBufferList.self))
        return buffers.reduce(0) { $0 + Int($1.mNumberChannels) }
    }

    /// The master, else the first channel that answers.
    static func read<T: BitwiseCopyable>(
        _ selector: AudioObjectPropertySelector,
        scope: AudioObjectPropertyScope,
        device: AudioDeviceID,
        initial: T
    ) -> T? {
        for element in elements(device: device, scope: scope) {
            var address = AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: element)
            var value = initial
            var size = UInt32(MemoryLayout<T>.size)
            if AudioObjectGetPropertyData(device, &address, 0, nil, &size, &value) == noErr {
                return value
            }
        }
        return nil
    }

    // Write the master, else every channel, so no channel stays live.
    // Success only when the master or every channel took the write: a partial
    // mute must not show "Muted".
    static func write<T: BitwiseCopyable>(
        _ selector: AudioObjectPropertySelector,
        scope: AudioObjectPropertyScope,
        device: AudioDeviceID,
        value: T
    ) -> Bool {
        var wroteAll = true
        for (index, element) in elements(device: device, scope: scope).enumerated() {
            var address = AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: element)
            var newValue = value
            if AudioObjectSetPropertyData(device, &address, 0, nil, UInt32(MemoryLayout<T>.size), &newValue) == noErr {
                if index == 0 {
                    return true
                }
            } else if index > 0 {
                wroteAll = false
            }
        }
        return wroteAll
    }
}
