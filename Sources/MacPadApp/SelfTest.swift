import AppKit
import Foundation
import SwiftUI

enum SelfTest {
    static func run() -> Int32 {
        _ = NSApplication.shared

        let brightness = BrightnessService()
        let volume = VolumeService()
        let haptics = HapticService.shared
        let source = MultitouchSource()

        guard brightness.isAvailable else {
            print("brightness: unavailable")
            return 1
        }

        let originalBrightness = brightness.current()
        brightness.set(min(max(originalBrightness + 0.05, 0.05), 0.95))
        Thread.sleep(forTimeInterval: 0.2)
        brightness.set(originalBrightness)
        print("brightness: ok")

        let originalVolume = volume.current()
        volume.set(min(max(originalVolume - 0.05, 0.05), 0.95))
        Thread.sleep(forTimeInterval: 0.2)
        volume.set(originalVolume)
        print("volume: ok")

        let wasMuted = volume.isMuted()
        volume.toggleMute()
        Thread.sleep(forTimeInterval: 0.1)
        let isMuted = volume.isMuted()
        volume.toggleMute()
        Thread.sleep(forTimeInterval: 0.1)
        print("mute: \(wasMuted != isMuted ? "ok" : "failed")")

        let media = MediaService()
        print("media: \(media.isAvailable ? "symbol present" : "unavailable")")

        haptics.tick(strength: .medium, atLimit: false)
        print("haptics: fired")

        let started = source.start { _ in }
        print("trackpad source: \(started ? "started" : (source.lastError ?? "failed"))")
        Thread.sleep(forTimeInterval: 0.5)
        source.stop()

        return started ? 0 : 1
    }

    /*
     Renders a settings tab off-screen so layout can be inspected without
     any screen recording permission. Dark appearance matches the test Mac.
     */
    static func settingsShot(to path: String, tab: Int) -> Int32 {
        _ = NSApplication.shared

        let store = SettingsStore()
        let model = AppModel()
        let view = SettingsView(
            store: store,
            model: model,
            onLaunchAtLoginChange: { _ in },
            initialTab: tab
        )
        let hosting = NSHostingController(rootView: view)
        let container = NSView(frame: NSRect(origin: .zero, size: NSSize(width: 720, height: 520)))
        let appearance = shotAppearance()
        container.appearance = appearance
        container.wantsLayer = true
        appearance?.performAsCurrentDrawingAppearance {
            container.layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
        }
        hosting.view.frame = container.bounds
        container.addSubview(hosting.view)
        container.layoutSubtreeIfNeeded()

        guard let rep = container.bitmapImageRepForCachingDisplay(in: container.bounds) else {
            print("settings shot: no bitmap rep")
            return 1
        }
        container.cacheDisplay(in: container.bounds, to: rep)
        guard let data = rep.representation(using: .png, properties: [:]) else {
            print("settings shot: no png data")
            return 1
        }
        do {
            try data.write(to: URL(fileURLWithPath: path))
            print("settings shot: wrote \(path)")
            return 0
        } catch {
            print("settings shot: \(error)")
            return 1
        }
    }

    /// Renders the menu panel off-screen so a first-frame artifact can be
    /// inspected without any screen recording permission.
    static func panelShot(to path: String) -> Int32 {
        _ = NSApplication.shared

        let model = AppModel()
        let store = SettingsStore()
        let view = MenuBarView(
            model: model,
            store: store,
            onToggle: { _ in },
            onSettings: {},
            onQuit: {}
        )
        let hosting = NSHostingController(rootView: view)
        let size = NSSize(width: 320, height: 380)
        let container = NSView(frame: NSRect(origin: .zero, size: size))
        let appearance = shotAppearance()
        container.appearance = appearance
        container.wantsLayer = true
        appearance?.performAsCurrentDrawingAppearance {
            container.layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
        }
        hosting.view.frame = container.bounds
        container.addSubview(hosting.view)
        container.layoutSubtreeIfNeeded()

        guard let rep = container.bitmapImageRepForCachingDisplay(in: container.bounds) else {
            print("panel shot: no bitmap rep")
            return 1
        }
        container.cacheDisplay(in: container.bounds, to: rep)
        guard let data = rep.representation(using: .png, properties: [:]) else {
            print("panel shot: no png data")
            return 1
        }
        do {
            try data.write(to: URL(fileURLWithPath: path))
            print("panel shot: wrote \(path)")
            return 0
        } catch {
            print("panel shot: \(error)")
            return 1
        }
    }

    static func onboardingShot(to path: String, page: Int) -> Int32 {
        _ = NSApplication.shared

        let view = OnboardingView(
            model: AppModel(),
            store: SettingsStore(),
            permission: PermissionGate(),
            onFinish: {},
            onSkip: {},
            initialPage: page
        )
        let hosting = NSHostingController(rootView: view)
        let container = NSView(frame: NSRect(origin: .zero, size: NSSize(width: 720, height: 480)))
        let appearance = shotAppearance()
        container.appearance = appearance
        container.wantsLayer = true
        appearance?.performAsCurrentDrawingAppearance {
            container.layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
        }
        hosting.view.frame = container.bounds
        container.addSubview(hosting.view)
        container.layoutSubtreeIfNeeded()

        guard let rep = container.bitmapImageRepForCachingDisplay(in: container.bounds) else {
            print("onboarding shot: no bitmap rep")
            return 1
        }
        container.cacheDisplay(in: container.bounds, to: rep)
        guard let data = rep.representation(using: .png, properties: [:]) else {
            print("onboarding shot: no png data")
            return 1
        }
        do {
            try data.write(to: URL(fileURLWithPath: path))
            print("onboarding shot: wrote \(path)")
            return 0
        } catch {
            print("onboarding shot: \(error)")
            return 1
        }
    }

    /// MACPAD_SHOT_APPEARANCE=light renders the light appearance.
    private static func shotAppearance() -> NSAppearance? {
        ProcessInfo.processInfo.environment["MACPAD_SHOT_APPEARANCE"] == "light"
            ? NSAppearance(named: .aqua)
            : NSAppearance(named: .darkAqua)
    }
}
