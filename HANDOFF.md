# HANDOFF

## Date
2026-12-08

## Branch
`main`

## State
- MacPad+ 0.1.0 (build 1) is a working prototype. It builds, runs in the menu bar, and passes 53 unit tests.
- Pre-release audit done. Fixes: `CornerPadView.swift` staged, launch-time mic restore removed, `LICENSE` dropped from `.gitignore`, README test count and display limit corrected, this file trimmed.
- Nothing is committed or pushed from this round.

## Done
- SwiftPM package: `MacPadCore` (pure logic, tested) and `MacPadApp` (AppKit shell, SwiftUI content, no test target).
- Edges: left and right slide brightness and volume; top slides the keyboard backlight as an absolute level with pick-up; bottom strip swipes next/previous and double-taps play/pause. YouTube in the front browser seeks 10 s instead.
- Corners: double-tap runs one of 13 actions, stored as `[String: CornerAction]` in `settings.json`.
- Gesture engine: a slide starts only when a finger lands in an edge. Axis lock, warm-up gate, palm gate, 0.8 s typing cooldown, 80 ms double-tap guard.
- Cursor freeze, HUD, haptics (public API in front, private actuator in background), onboarding, toolbar settings window, menu bar panel.
- Multitouch source restarts 1 s after wake or a trackpad change. Two sleep cycles passed.
- All 13 corner actions fired from real double-taps on 2026-12-04.

## Next
1. Commit this round and push to the public repo (ask first).
2. Add screenshots or a short recording to the README.
3. Developer ID signing, notarization, DMG release.
4. Update check that opens GitHub Releases.
5. Per-app profiles for edges and corners.

## Issues
- Not tested: Magic Trackpad, background haptics by feel, macOS 13, Intel, an external display as main, Chrome YouTube skip.
- Only one trackpad is read: the one with the larger surface.
- External display brightness is not supported. DisplayServices refuses external panels; DDC/CI is not built.
- The app target has no tests. Fixes there (typing-guard clock, `MultitouchSource` lock, backlight pick-up) are verified by build, reading and hand tests only.
- Force-killing the app while its panel is open once wedged the menu bar until logout. `build.sh --install` quits gracefully and copies over the bundle.
- `SegmentPicker` buttons take keyboard focus only with Keyboard navigation turned on in System Settings.
- With Swap sides on, the panel level card still shows brightness on the left.

## Risks
- Private frameworks (`MultitouchSupport`, `DisplayServices`, `MediaRemote`, `CoreBrightness`, `CoreDock`) can change in any macOS update. Each symbol is looked up at run time, so a missing one disables a feature instead of crashing (inference for the actuator call, whose signature comes from community headers).
- `MTDeviceStop` on a trackpad that was just removed could crash inside the framework (guess).
- Ad-hoc builds lose Accessibility on every rebuild. A local self-signed certificate keeps the grant; README explains the setup.

## Decisions + why
- Private frameworks allowed: public APIs cannot see finger position at the trackpad edge. Direct distribution only; no Mac App Store.
- No third-party packages. Private C functions are called with `dlopen` and `dlsym`.
- SwiftPM, not an Xcode project. `Scripts/build.sh` assembles and signs the bundle.
- Minimum macOS 13.0.
- `MTDeviceCreateList` with the largest minimum surface dimension: `MTDeviceCreateDefault` returned the Touch Bar.
- Trackpad y grows upward, so the delta is not inverted.
- Keyboard backlight reads through `CoreBrightness` but writes with illumination key events: the private setter was a no-op.
- The cursor event tap is on only while the pointer is frozen, so pointer moves don't pass through this app's main thread all day.
- Feedback (haptic and HUD) comes before a corner action, because Lock and Sleep swallow anything after.
- Sleep uses the loginwindow Apple event: `pmset sleepnow` right after a touch reached only dark wake.
- YouTube skip sends L/J to the front browser only, so a background tab never takes the swipe from the music app.
- A mic mute is the user's choice. Neither a quit nor a crash undoes it; the next launch leaves the mic as it is.
- Settings use a toolbar with panes, per Apple's settings guidance. Green means "on" only.
