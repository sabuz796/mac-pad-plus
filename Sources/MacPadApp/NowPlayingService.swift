import CoreAudio
import Foundation

private typealias IsPlaying = @convention(c) (DispatchQueue, @escaping @convention(block) (Bool) -> Void) -> Void

/// Answers "is something playing?" for the media swipe. Sound on the output
/// device counts, so a browser video counts even when MediaRemote does not
/// report it; MediaRemote then covers apps that report a session.
final class NowPlayingService {
    private let framework = PrivateFramework(
        "/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote"
    )
    private let isPlaying: IsPlaying?

    init() {
        isPlaying = framework.symbol("MRMediaRemoteGetNowPlayingApplicationIsPlaying", as: IsPlaying.self)
    }

    /// Calls `done` once on the main queue. A MediaRemote answer later than
    /// 0.3 s counts as not playing, so a swipe never waits on it.
    func check(_ done: @escaping (Bool) -> Void) {
        if outputIsRunning() {
            done(true)
            return
        }
        guard let isPlaying else {
            done(false)
            return
        }
        var answered = false
        isPlaying(.main) { playing in
            guard !answered else { return }
            answered = true
            done(playing)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            guard !answered else { return }
            answered = true
            done(false)
        }
    }

    /// Calls `done` once on the main queue: true as soon as something plays,
    /// false when nothing does by the deadline.
    // shortcut: a muted video or one that loads slowly counts as not playing, raise the deadline if users report it.
    func waitForPlaying(until deadline: DispatchTime = .now() + 1.5, _ done: @escaping (Bool) -> Void) {
        check { playing in
            if playing || DispatchTime.now() >= deadline {
                done(playing)
                return
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                self.waitForPlaying(until: deadline, done)
            }
        }
    }

    /// Bundle IDs of the processes sending sound now, or nil before macOS
    /// 14.2, which cannot list them.
    func soundSources() -> [String]? {
        guard #available(macOS 14.2, *) else { return nil }
        let system = AudioObjectID(kAudioObjectSystemObject)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyProcessObjectList,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(system, &address, 0, nil, &size) == noErr else { return nil }
        var processes = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(system, &address, 0, nil, &size, &processes) == noErr else { return nil }
        return processes.compactMap { process in
            var running: UInt32 = 0
            var runningSize = UInt32(MemoryLayout<UInt32>.size)
            address.mSelector = kAudioProcessPropertyIsRunningOutput
            guard AudioObjectGetPropertyData(process, &address, 0, nil, &runningSize, &running) == noErr,
                  running != 0 else { return nil }
            var bundle: Unmanaged<CFString>?
            var bundleSize = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
            address.mSelector = kAudioProcessPropertyBundleID
            guard AudioObjectGetPropertyData(process, &address, 0, nil, &bundleSize, &bundle) == noErr else { return nil }
            return bundle?.takeRetainedValue() as String?
        }
    }

    private func outputIsRunning() -> Bool {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var device = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &device) == noErr else {
            return false
        }
        address.mSelector = kAudioDevicePropertyDeviceIsRunningSomewhere
        var running: UInt32 = 0
        size = UInt32(MemoryLayout<UInt32>.size)
        guard AudioObjectGetPropertyData(device, &address, 0, nil, &size, &running) == noErr else {
            return false
        }
        return running != 0
    }
}
