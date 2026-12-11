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

        // Each test value is 0.05 from the original, so a read-back can tell
        // a real change from a set call that did nothing.
        let originalBrightness = brightness.current()
        brightness.set(originalBrightness < 0.95 ? originalBrightness + 0.05 : originalBrightness - 0.05)
        Thread.sleep(forTimeInterval: 0.2)
        let brightnessChanged = abs(brightness.current() - originalBrightness) > 0.01
        brightness.set(originalBrightness)
        print("brightness: \(brightnessChanged ? "ok" : "failed")")

        // set() unmutes, so the mute state is put back after the checks.
        let startedMuted = volume.isMuted()
        let originalVolume = volume.current()
        volume.set(originalVolume > 0.05 ? originalVolume - 0.05 : originalVolume + 0.05)
        Thread.sleep(forTimeInterval: 0.2)
        let volumeChanged = abs(volume.current() - originalVolume) > 0.01
        volume.set(originalVolume)
        print("volume: \(volumeChanged ? "ok" : "failed")")

        let wasMuted = volume.isMuted()
        volume.toggleMute()
        Thread.sleep(forTimeInterval: 0.1)
        let isMuted = volume.isMuted()
        volume.toggleMute()
        Thread.sleep(forTimeInterval: 0.1)
        print("mute: \(wasMuted != isMuted ? "ok" : "failed")")
        if volume.isMuted() != startedMuted {
            volume.toggleMute()
        }

        let media = MediaService()
        print("media: \(media.isAvailable ? "symbol present" : "unavailable")")

        haptics.tick(strength: .medium, atLimit: false)
        print("haptics: fired")

        let started = source.start { _ in }
        print("trackpad source: \(started ? "started" : (source.lastError ?? "failed"))")
        Thread.sleep(forTimeInterval: 0.5)
        source.stop()

        return started && brightnessChanged && volumeChanged ? 0 : 1
    }

    /*
     Renders a settings tab off-screen so layout can be inspected without
     any screen recording permission. Dark appearance matches the test Mac.
     */
    static func settingsShot(to path: String, tab: Int) -> Int32 {
        _ = NSApplication.shared

        let store = SettingsStore()
        let model = shotModel()
        let view = SettingsView(
            store: store,
            model: model,
            onLaunchAtLoginChange: { _ in },
            initialTab: tab
        )
        let hosting = NSHostingController(rootView: view)
        let container = NSView(frame: NSRect(origin: .zero, size: SettingsView.paneSize(tab: tab)))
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

        let model = shotModel()
        let view = MenuBarView(
            model: model,
            store: SettingsStore(),
            onToggle: { _ in },
            onSettings: {},
            onQuit: {}
        )
        let hosting = NSHostingController(rootView: view)
        // Sized like StatusItemController sizes the real panel.
        let fitting = hosting.view.fittingSize
        let size = NSSize(width: max(320, fitting.width), height: max(300, fitting.height))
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

    /// The keyboard light parts show only where this Mac has one, as in the app.
    private static func shotModel() -> AppModel {
        let model = AppModel()
        model.keyboardAvailable = KeyboardBacklightService().isAvailable
        return model
    }

    static func onboardingShot(to path: String, page: Int) -> Int32 {
        _ = NSApplication.shared

        let view = OnboardingView(
            model: shotModel(),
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

    /// Renders the level HUD off-screen. The blur needs a real window, so
    /// the shot uses the Reduce Transparency fill.
    static func hudShot(to path: String, vertical: Bool) -> Int32 {
        _ = NSApplication.shared
        let size = vertical ? NSSize(width: 72, height: 260) : NSSize(width: 260, height: 86)
        let hud = HUDView(frame: NSRect(origin: .zero, size: size))
        hud.appearance = NSAppearance(named: .darkAqua)
        hud.vertical = vertical
        hud.setOpaque(true)
        hud.update(level: 0.62, symbol: "sun.max.fill")
        hud.layoutSubtreeIfNeeded()

        guard let rep = hud.bitmapImageRepForCachingDisplay(in: hud.bounds) else {
            print("hud shot: no bitmap rep")
            return 1
        }
        hud.cacheDisplay(in: hud.bounds, to: rep)
        guard let data = rep.representation(using: .png, properties: [:]) else {
            print("hud shot: no png data")
            return 1
        }
        do {
            try data.write(to: URL(fileURLWithPath: path))
            print("hud shot: wrote \(path)")
            return 0
        } catch {
            print("hud shot: \(error)")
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
