# HANDOFF

## Current state

MacPad+ is a working prototype, installed at `/Applications/MacPadPlus.app`. The app builds, launches in the menu bar, opens onboarding, and has a settings window. Edge sliders, the HUD, haptics, pointer freeze, the typing guard, the swapped-side icon, outside-click dismissal, corner actions, the media strip, and the menu bar panel work on this Mac.

Version: 0.1.0. Build: 1.

## Done

- SwiftPM package with `MacPadCore` and `MacPadApp` targets.
- 28 unit tests. All pass.
- Private `MultitouchSupport` bridge. Uses `MTDeviceCreateList` and selects the device with the largest minimum surface dimension. This picks the real trackpad and ignores the Touch Bar strip. The contact layout is 96 bytes, with `pathIndex`, `state`, and `normalized.position`.
- `DisplayServices` brightness bridge. Verified by spike, self-test, and a real left-edge slide.
- CoreAudio volume and mute. Verified by spike, self-test, and a real right-edge slide. Mute self-test passes.
- `MediaRemote` bridge with a synthesized media-key fallback. Symbol is present. Not tested with a player.
- Haptic feedback uses `.alignment` for medium strength. Verified by the settings test button and a real slide.
- `NSHapticFeedbackManager` haptics. Verified by self-test.
- Gesture engine: edge origin, one finger, axis lock, palm/typing cooldown, bottom swipe, bottom double-tap, corner double-tap, fine mode.
- AppKit status item, owned panel, HUD panel, onboarding window, settings window.
- SwiftUI menu panel, settings, onboarding, trackpad map, meters.
- App icon generated from `Scripts/make-icon.swift`.
- Ad-hoc app bundle build script.
- Self-test mode.
- Cursor freeze: a global event tap plus a 60 Hz cursor-hold timer. The pointer is hidden while frozen. The watchdog releases it after 1.2 seconds if a slide is missed.
- Accessibility warning and permission button in the menu panel. After Enable, the panel adds one line telling the user which switch to turn on; the grant is picked up live.
- Swapped-side HUD icon uses the controlled value, not the edge.
- Direction: trackpad y grows upward, so a positive delta increases. No inversion.
- Typing guard: 0.8 seconds after the last key press, plus a slide gate: at least 60 ms of contact and 5 percent of edge travel before a level changes. Taps and press-drift stay below the gate. The guard uses the global key monitor, so it needs Accessibility.
- Palm gate at touch-down: contacts with short axis under 6.5 and long axis over 9.2 sensor units are ignored. Calibrated: palm heels read 4.6–6.6 short / 9–13 long; fingers and thumbs read 6.8+ short in both calibration runs. Light deliberate slides read 4.7–5.9 short but under 9.0 long, so the pair check keeps them working.
- Touch Bar filtering: the trackpad is selected by its larger minimum surface dimension.
- Outside-click dismissal: global and local mouse-down monitors close the popover. The status item click is excluded so it can still toggle.
- Media HUD messages: Next, Previous, Play/Pause, Muted, and Unmuted use the same bottom HUD with an icon and a short label.
- Double-tap guard: an 80 ms minimum gap between taps. A duplicate contact from one tap cannot count as two.
- Mute is owned by the corner actions: the panel's Mute corner switch is gone, and `quickMuteEnabled` left the settings file. Behavior and feature rows show an info mark: hover gives a tooltip, click gives a small popover sized to the text.
- Background haptics: the private `MTActuator` from `MultitouchSupport` is prepared from the trackpad device ID and used when another app is front. The public `NSHapticFeedbackManager` still runs when MacPad+ is active.
- Corner actions: Shortcut runs `/usr/bin/shortcuts run <name>`; Key combo posts a recorded chord with CGEvent. The recorder requires Control, Option, or Command and rejects Command-Q and Command-W. Both need Accessibility.
- Onboarding accessibility: the page indicator speaks "Page X of 5", the animated demo is hidden from VoiceOver, the tutorial is labelled, and the window goes opaque when Reduce Transparency is on.
- Keyboard backlight: the top edge is a level edge. Pull down to brighten, push up to dim. Reading uses CoreBrightness `KeyboardBrightnessClient`; writing posts the system illumination keys, because the private setter is ignored while the backlight is suppressed. The Behavior card shows the toggle only when a backlight is found.
- Corner actions: a double-tap in any corner runs the action assigned to it. The Corners page has four pickers: None, Mute, Lock screen, Sleep Mac, Screenshot. Top-right is Mute by default. The HUD and one haptic tick confirm the action. Sleep Mac runs `pmset sleepnow`, so audio stops with the Mac.
- Settings window: sidebar navigation (General, Edges, Corners, Feedback) in a 720 wide window, like System Settings. The Corners page holds the tutorial and four pickers with action notes.
- Settings: grouped quiet cards in the menu's language. Green MenuSwitch toggles, segmented pickers for haptics and active area, rail legend on the map, links and privacy notes. Behavior rows are one line each; the info mark carries the explanation.
- Trackpad map recolored to the menu language: systemYellow left rail, white right rail, `underPageBackgroundColor` pad.
- Light and dark appearance: green and warning orange are adaptive and keep 4.5:1 contrast as text. The volume rail and level bar stay white to match the icon, so they are low contrast on a light card. The HUD pins `.darkAqua` because its text is white. The menu bar icon is a template image.
- Corner tutorial: `CornerTutorialView` loops a double-tap, a corner glow, and the HUD chip. It sits at the top of the Corners page and on onboarding page 4. Reduce Motion freezes it on the last frame.
- Corner feedback order: the haptic tick and the HUD message fire before the action. Lock and Sleep wait 0.3 s so the message draws; Screenshot does not wait.
- Hover affordance: sidebar rows, project links, text buttons, and info marks tint on hover. The pointer does not change.
- Debug shots: `--panel-shot <path>`, `--settings-shot <path> <tab>`, and `--onboarding-shot <path> <page>` render UIs off-screen to PNG with a painted window background. `MACPAD_SHOT_APPEARANCE=light` renders the light appearance; the default is dark. They validate layout only: labels do not draw outside a window.
- Menu panel v2: the panel is no longer an NSPopover. It is an owned borderless NSPanel that this controller opens, positions (centered under the icon, 4 pt below), fades in, and closes, so the icon click always toggles: click opens, click again closes, outside click closes. Confirmed by the user. The panel chrome (frosted material, rounded 14 corners, hairline border) is drawn in SwiftUI by MenuBarView; the panel window itself is cleared and fitted to the SwiftUI content via fittingSize.
- Root cause of the original "click again does not close": with an NSPopover, each icon click was seen twice, first by the global outside-click monitor (status bar clicks belong to WindowServer from the monitor's point of view), which closed the panel, and then by the button action, which re-opened it. Fixed by owning the close: the monitor skips the icon rect and the panel is closed only through explicit paths. Traced via `/tmp/macpad-trace.log` (`Trace.log`).
- MIT license and `.gitignore`.

## Next

## Roadmap (priority order)

1. Git repository + GitHub import (README, CI badge, first release tag).
2. Notarization + Developer ID signing + notarized DMG release.
3. Update check ("Check for Updates" opens GitHub Releases; Sparkle optional).
4. Per-app profiles: edge and corner overrides per app, with inheritance. Main v1.1 feature.
5. External display brightness: DDC/CI for third-party monitors, pointer-follow on multi-display.
6. Browser YouTube next/previous: per-app key mapping for the media strip.
7. Magic Trackpad haptics verification.
8. Magic Mouse edge support.
9. Onboarding polish: VoiceOver tour of settings, reduce-transparency audit.
10. Localization.
11. v2 candidates, only if users ask: mic level edge, seek edge, app-switch edge.

## Maintenance

1. Grant Accessibility to the installed copy again if the panel warning appears. Reinstalling the ad-hoc app resets the grant. The typing guard needs this. Screenshot also needs Screen Recording.
2. Replace the placeholder repository URL in `AppInfo.swift` before publishing.
3. Add screenshots or a short recording. Screen capture is blocked in this session.

## Open issues
- Edge sliders, HUD, haptics, pointer freeze, typing guard, swapped-side icon, outside-click dismissal, and the menu bar panel are confirmed on this Mac.
- The `MTContact` layout is 96 bytes. `pathIndex`, `state`, and `normalized.position` are used. `zTotal` is passed as pressure, but palm rejection still relies on one-finger detection and the typing cooldown.
- Haptics work while MacPad+ is front. The background test was inconclusive. If background haptics fail, the app needs a private actuator fallback.
- Quick mute and media strip are user-tested with a real player. The player name was not recorded. The HUD confirms the gesture, not that the player acted.
- Single tap does nothing for play/pause and mute. Double-tap works. The 80 ms minimum gap stops duplicate contact frames from counting as a double-tap.
- Login item registration requires a proper signed app bundle. Ad-hoc builds may fail.
- Cursor freeze holds the pointer and hides it. The event tap may fail without Accessibility, but the 60 Hz warp timer works without it. The watchdog releases the pointer after 1.2 seconds if a slide is missed.
- Reinstalling the ad-hoc app resets Accessibility and Screen Recording. The installed copy must be re-added each time the app is rebuilt.
- The typing guard does not work without Accessibility. `CGEventSource.secondsSinceLastEventType` was tested as a permission-free fallback and did not track typing, so it was not used.
- No macOS 13 or Intel test machine is available.
- No external display is attached. DDC/CI is not implemented.
- The app is ad-hoc signed, not notarized.
- The menu bar panel was inspected by the user. No screenshot was captured because screen capture is blocked in this session.
- Corner actions: Lock screen works after Accessibility is granted. Sleep Mac and Screenshot are untested.
- Sleep Mac calls `pmset sleepnow`. It should run as the logged-in user, but this is untested.
- Screenshot posts Command-Shift-4, so the system draws its own selection UI. The app needs Accessibility for the key event and no Screen Recording grant. Spawning `screencapture` was tried first and produced no UI.
- The bottom corners take the outer 8% of the bottom edge, so the media strip is shorter at each end.
- Force-killing MacPadPlus while its panel or popup menu was open wedged the menu bar input system-wide once; every status icon stopped responding until a restart. Rule: check for open windows first, and prefer a graceful quit. The user approved SIGTERM for rebuilds when no panel or window is open.
- The settings sidebar has no arrow-key navigation. Tab and Space work.
- The haptic actuator is untested by feel. A background tick may be weak or silent.
- External display brightness needs a working DDC path. The current probe cannot reach the Dells.
- The keyboard backlight edge is wired but not user-tested. The top edge only travels downward, so pull-down brightens and push-up has little room.
- Hover states and tooltips are not verified by the agent; it cannot move the pointer.

## Decisions

- Private frameworks are allowed. Public APIs cannot see the finger position at the trackpad edge.
- Direct distribution only. The app cannot ship on the Mac App Store.
- Pure Swift source. No third-party packages. Private C functions are called from Swift with `dlopen` and `dlsym`.
- AppKit shell plus SwiftUI content. `MenuBarExtra` was not used because the app needs a custom status item and popover.
- SwiftPM instead of an Xcode project. The build script assembles the app bundle.
- MIT license. No accounts, analytics, subscriptions, or license server.
- Minimum macOS 13.0. The SDK built for 13.0. The plan mentioned 13.1, but the package target is 13.0.
- Use `MTDeviceCreateList` and start all devices. `MTDeviceCreateDefault` returned the Touch Bar on this Mac.
- Do not invert the trackpad delta. The trackpad reports y upward, so a positive delta increases.
- Cursor freeze uses an event tap plus a warp/hide timer. The timer is the permission-independent fallback.
- Keyboard backlight reads with a private framework but writes with system key events. The private setter was measured as a no-op on this Mac.
- Corner actions are data, not code: `[String: CornerAction]` in `settings.json`, keyed by `Corner.rawValue`. The gesture engine reports a corner double-tap for all four corners, and the controller looks up the action. A new action is one enum case and one symbol.
- Settings use a sidebar, 720 wide. It matches current macOS and keeps four sections without crowding.
- Feedback comes before the action. Lock and Sleep would swallow a HUD drawn afterwards.

## Test log

- `swift test --disable-sandbox`: 26 tests passed.
- `MacPadPlus --self-test`: brightness ok, volume ok, mute ok, media symbol present, haptics fired, trackpad source started.
- Raw spike: contact frames printed with normalized `x`/`y`.
- Crash fixed: `MTDeviceGetFamilyID` caused a SIGBUS. Removed.
- Device path: `MTDeviceCreateDefault` returned the Touch Bar and did not receive trackpad slides. `MTDeviceCreateList` starts both devices and works.
- Haptic fix: medium strength changed from `.generic` to `.alignment`. The user felt the test tick and the slide ticks.
- User test: left edge changed brightness and showed the HUD. Right edge changed volume and showed the speaker HUD. Haptics ticked. Menu bar panel opened with two live meters.
- Direction: slide up increases brightness and volume. Slide down decreases.
- Swap sides: the HUD icon follows the controlled value (sun for brightness, speaker for volume).
- Pointer freeze: the pointer stays still or hides during the slide, then returns. The user confirmed this.
- Typing guard tests: 23 unit tests pass, including a press-drift warm-up test, palm rejection, light-slide acceptance, and a typing-cooldown expiry test.
- Keyboard idle probe: `CGEventSource.secondsSinceLastEventType` kept increasing while the user typed, so it is not a permission-free typing signal.
- Palm rest and typing: the user rested a palm for 5 seconds and typed for 30 seconds with no pop-ups of any kind. Edge taps do not change levels. Both edge slides still work with the 5 percent gate.
- Panel user test: clicking another app or the desktop closes the panel.
- Device test: after filtering by minimum surface dimension, the self-test starts only the 0x6b trackpad. The Touch Bar device is excluded.
- Media HUD: the user confirmed that Next and Previous show messages at the bottom.
- Double-tap: the user confirmed that a single tap does nothing and a double-tap works for play/pause and mute.
- Typing guard: the user confirmed that typing for 10 seconds does not change brightness or volume after granting Accessibility.
- Corner actions: build and 26 unit tests pass, including a double-tap in all four corners and settings migration. Not tested on hardware.
- Lock corner: confirmed working after the Accessibility re-grant.
- Settings: sidebar pages rendered in light and dark, including Corners, the Behavior rows, and the tutorial's final frame. Hover and tooltips are not covered.
- Actions: build and 28 tests pass. Shortcut, key-combo watching, and the recorder are not run end to end.
- Actuator probe: `MTDeviceGetDeviceID` takes a device and an out pointer; it returned 144115188075855915 for the trackpad. `MTActuatorCreateFromDeviceID`, `Open` (0), `IsOpen` (true), and `Actuate` (0) all succeeded.
- External display probe: one `DCPAVServiceProxy` reported Location External for two Dells, and the DDC write and read returned non-IOReturn codes. DDC is not implemented.
- Review: a subagent review of the Shortcut, Key combo, and onboarding changes found three blockers (layout-dependent Command-Q detection, a recorder left armed after window close, an unreachable shortcut failure path). All three are fixed. Its action and onboarding findings above are fixed too.
- Keyboard backlight probe: illumination key 21 raised the level 0.0 to 0.0625 and key 22 returned it to 0.0. `setBrightness:` did not change it. The Behavior row renders.
- Not tested: Magic Trackpad, background haptics, macOS 13, Intel, notarization.
