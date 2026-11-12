import AppKit
import Foundation

private typealias SendMediaCommand = @convention(c) (Int32, CFDictionary?) -> Bool

final class MediaService {
    private let framework = PrivateFramework(
        "/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote"
    )
    private let sendCommand: SendMediaCommand?

    init() {
        sendCommand = framework.symbol("MRMediaRemoteSendCommand", as: SendMediaCommand.self)
    }

    var isAvailable: Bool {
        sendCommand != nil
    }

    func playPause() {
        if send(2) { return }
        postMediaKey(16)
    }

    func next() {
        if send(4) { return }
        postMediaKey(17)
    }

    func previous() {
        if send(5) { return }
        postMediaKey(18)
    }

    private func send(_ command: Int32) -> Bool {
        sendCommand?(command, nil) ?? false
    }

    private func postMediaKey(_ key: Int32) {
        for isDown in [true, false] {
            let data1 = (key << 16) | ((isDown ? 0x0A : 0x0B) << 8)
            guard let event = NSEvent.otherEvent(
                with: .systemDefined,
                location: .zero,
                modifierFlags: [],
                timestamp: 0,
                windowNumber: 0,
                context: nil,
                subtype: 8,
                data1: Int(data1),
                data2: -1
            ) else {
                continue
            }
            event.cgEvent?.post(tap: .cghidEventTap)
        }
    }
}
