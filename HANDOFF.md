# HANDOFF

## Current state

MacPad+ is a working prototype, installed at `/Applications/MacPadPlus.app`. The app builds, launches in the menu bar, opens onboarding, and has a settings window. Edge sliders, the HUD, haptics, pointer freeze, the typing guard, the swapped-side icon, outside-click dismissal, corner actions, the media strip, and the menu bar panel work on this Mac.

Fresh install on 2026-11-13: old app and user data removed, Accessibility reset, login item disabled. Onboarding is open; no settings file yet.

Version: 0.1.0. Build: 1.

## Done

- SwiftPM package with `MacPadCore` and `MacPadApp` targets.
- 50 unit tests. All pass.
- Private `MultitouchSupport` bridge. Uses `MTDeviceCreateList` and selects the device with the largest minimum surface dimension. This picks the real trackpad and ignores the Touch Bar strip. The contact layout is 96 bytes, with `pathIndex`, `state`, and `normalized.position`.
- `DisplayServices` brightness bridge. Verified by spike, self-test, and a real left-edge slide.
- CoreAudio volume and mute. Verified by spike, self-test, and a real right-edge slide. Mute self-test passes.
- `MediaRemote` bridge with a synthesized media-key fallback. Symbol is present. Not tested with a player.
- Haptic feedback uses `.alignment` for medium strength. Verified by the settings test button and a real slide.
- `NSHapticFeedbackManager` haptics. Verified by self-test.
- Gesture engine: edge origin, one finger, axis lock, palm/typing cooldown, bottom swipe, bottom double-tap, corner double-tap, fine mode.
- AppKit status item, owned panel, HUD panel, onboarding window, settings window.
- Menu bar only. Settings and onboarding open as accessory windows. Nothing sets the policy to `.regular`, so no Dock icon appears in any state.
- SwiftUI menu panel, settings, onboarding, trackpad map, meters.
- App icon generated from `Scripts/make-icon.swift`.
- App bundle build script. It signs with the local `MacPad Dev` certificate when the keychain has it, otherwise ad hoc with a warning. `--install` quits the running copy, copies the build to `/Applications`, and opens it.
- Self-test mode.
- Cursor freeze: a global event tap plus a 60 Hz cursor-hold timer. The pointer is hidden while frozen. The watchdog releases it after 1.2 seconds if a slide is missed.
- Accessibility warning and permission button in the menu panel. After Enable, the panel adds one line telling the user which switch to turn on; the grant is picked up live.
- Swapped-side HUD icon uses the controlled value, not the edge.
- Direction: trackpad y grows upward, so a positive delta increases. No inversion.
- Typing guard: 0.8 seconds after the last key press, plus a slide gate: at least 60 ms of contact and 5 percent of edge travel before a level changes. Taps and press-drift stay below the gate. The guard uses the global key monitor, so it needs Accessibility. Key times are moved onto the touch-frame clock before the engine compares them: the private framework's timestamp base is not documented, and with two clock bases the guard would never fire. The menu row shows "Needs Accessibility" when the grant is missing. Secure input (password fields, Terminal Secure Keyboard Entry) hides key presses, so the guard cannot see typing there.
- Palm gate at touch-down: contacts with short axis under 6.5 and long axis over 9.2 sensor units are ignored. Calibrated: palm heels read 4.6–6.6 short / 9–13 long; fingers and thumbs read 6.8+ short in both calibration runs. Light deliberate slides read 4.7–5.9 short but under 9.0 long, so the pair check keeps them working.
- Touch Bar filtering: the trackpad is selected by its larger minimum surface dimension.
- Outside-click dismissal: global and local mouse-down monitors close the popover. The status item click is excluded so it can still toggle.
- Media HUD messages: Next, Previous, Play/Pause, Muted, and Unmuted use the same bottom HUD with an icon and a short label.
- Double-tap guard: an 80 ms minimum gap between taps. A duplicate contact from one tap cannot count as two.
- Mute is owned by the corner actions: the panel's Mute corner switch is gone, and `quickMuteEnabled` left the settings file. Behavior and feature rows show an info mark: hover gives a tooltip, click gives a small popover sized to the text.
- Permission gate: Lock screen, Key combo, Screenshot, and the keyboard edge check `AXIsProcessTrusted()` before they run. The keyboard edge checks once per slide, not per frame. Mission Control is not gated: it sends a Dock notification and posts no keys. Without the grant the HUD says "Enable Accessibility" and nothing else happens.
- Background haptics: the private `MTActuator` from `MultitouchSupport` is prepared from the trackpad device ID and used when another app is front. The public `NSHapticFeedbackManager` still runs when MacPad+ is active.
- Corner actions: Shortcut runs `/usr/bin/shortcuts run <name>`; Key combo posts a recorded chord with CGEvent. The recorder requires Control, Option, or Command and rejects Command-Q and Command-W. Both need Accessibility.
- Onboarding accessibility: the page indicator speaks "Page X of 5", the animated demo is hidden from VoiceOver, the tutorial is labelled, and the window goes opaque when Reduce Transparency is on.
- Keyboard backlight: the top edge is an absolute slider. The pull distance from the edge sets the level from 0 to full, so one gesture reaches any value. The slide picks up the level: nothing changes until the finger reaches the current level, then the level follows. Without this, every slide began at 0 and turned the backlight off first. A relative slide was tried first; it could only increase, because a finger moving up leaves the pad. Reading uses CoreBrightness `KeyboardBrightnessClient`; writing posts the system illumination keys, because the private setter is ignored while the backlight is suppressed. The Behavior card shows the toggle only when a backlight is found.
- Corner actions: a double-tap in any corner runs the action assigned to it. None plus thirteen actions: Mute, Toggle mic, Next output, Play/Pause, Next track, Previous track, Mission Control, Screen saver, Screenshot, Lock screen, Sleep Mac, Shortcut, Key combo. Top-right is Mute by default. The HUD and one haptic tick confirm the action. Sleep Mac runs `pmset sleepnow`, so audio stops with the Mac.
- Audio routing: `AudioRoutingService` toggles the default input mute through CoreAudio, falling back to input volume. It saves the pre-mute state in UserDefaults and restores it at launch, so a crash cannot leave the mic silent. A normal quit drops the saved state and leaves the mic as the user set it. Output cycling keeps only devices that can be the default and skips a candidate that refuses. When the current output is not in that list, every device is a candidate.
- Mission Control calls `CoreDockSendNotification("com.apple.expose.awake")`. A synthetic Control-Up was tested and did not open it. Screen saver opens `ScreenSaverEngine.app`. The three media actions reuse `MediaService`.
- Design system: `Theme.swift` holds the surfaces, radii, type and motion tokens. The panel leads with a level card: a vertical rail at each edge, filled from the bottom, and the two numbers between them. Rails and switch knobs use springs.
- Settings window: an `NSTabViewController` with the toolbar style, one pane each for General, Edges, Corners and Feedback. Each pane is a `SettingsView` showing a grouped `Form`, 560 by 560. The window has no minimize button and doesn't resize. The Corners pane holds the tutorial and four pickers with action notes.
- Settings rows: native mini switches tinted green, each with its help text as a grey line under the name. Active area and haptic strength use `SegmentPicker`, which shows the selected option in bold on a raised fill. The Behavior section owns the Media strip switch; the panel doesn't repeat it.
- Trackpad map: systemYellow rail for brightness, primary (black or white) rail for volume, `controlBackgroundColor` pad. The corner tutorial uses the same pad.
- Light and dark appearance: green and warning orange are adaptive and keep 4.5:1 contrast as text. The volume rail is `Color.primary`, so it shows in both. The HUD pins `.darkAqua` because its text is white. The menu bar icon is a template image.
- Corner tutorial: `CornerTutorialView` loops a double-tap, a corner glow, and the HUD chip. It sits at the top of the Corners page and on onboarding page 4. Reduce Motion freezes it on the last frame.
- Corner feedback order: the haptic tick and the HUD message fire before the action. Lock and Sleep wait 0.3 s so the message draws; Screenshot does not wait.
- Hover affordance: the panel's menu rows and info marks tint on hover. The pointer does not change.
- Debug shots: `--panel-shot <path>`, `--settings-shot <path> <tab>`, and `--onboarding-shot <path> <page>` render UIs off-screen to PNG with a painted window background. `MACPAD_SHOT_APPEARANCE=light` renders the light appearance; the default is dark. They validate layout only: labels do not draw outside a window.
- Menu panel v2: the panel is no longer an NSPopover. It is an owned borderless NSPanel that this controller opens, positions (centered under the icon, 4 pt below), fades in, and closes, so the icon click always toggles: click opens, click again closes, outside click closes. Confirmed by the user. The panel chrome (frosted material, rounded 14 corners, hairline border) is drawn in SwiftUI by MenuBarView; the panel window itself is cleared and fitted to the SwiftUI content via fittingSize.
- Root cause of the original "click again does not close": with an NSPopover, each icon click was seen twice, first by the global outside-click monitor (status bar clicks belong to WindowServer from the monitor's point of view), which closed the panel, and then by the button action, which re-opened it. Fixed by owning the close: the monitor skips the icon rect and the panel is closed only through explicit paths. Traced via `/tmp/macpad-trace.log` (a temporary `Trace.log` helper, since removed).
- MIT license and `.gitignore`.

## Audit round (fixes 1-10)

- Corner double-tap: the first contact must be short, under 0.3 s. A held contact only refreshes the pending tap, `reset()` clears half-completed taps, and the contact that fired is ignored until it lifts, so tap-tap-tap fires once per pair (first-and-second, then third-and-fourth), matching the bottom strip.
- `MultitouchSource` locks its state, so the framework callback thread no longer races `start` and `stop`. Framework calls stay outside the lock so a synchronous callback cannot deadlock.
- Settings flush to disk on terminate, and a corrupt `settings.json` logs and resets instead of failing silently. The flush writes only unsaved changes, so a quit never replaces an unreadable file with defaults.
- Keyboard backlight checks `responds(to:)` before `perform` and before using the brightness method, so a dropped private selector degrades the feature instead of crashing the app at launch.
- Volume writes master first, then every channel on output devices without a master element.
- Mic restore saves the input device UID and restores that device, found by UID, even when the default input changed. It never touches an unrelated microphone. An unplugged mic keeps its record until it is back. One record exists: muting a second mic restores the first one before it saves the second. The volume fallback unmutes to half gain when no volume was saved, not full gain.
- Permission notes corrected: Screenshot needs Accessibility, not Screen Recording, and onboarding no longer says Accessibility reads trackpad touches.
- EdgeZone tests cover the edge and corner zones, the left-before-bottom precedence, and `activeArea` limiting the sides but not top or bottom.
- The debug `Trace` helper and its seven call sites are gone. The panel no longer writes `/tmp/macpad-trace.log`, so nothing appends to an unbounded file on every click.
- Three unused members deleted: `enabledBinding` in `MenuBarView`, `refreshAppearance` in `HUDPanel`, and `isPanelVisible` in `StatusItemController`. The HUD still picks its opacity at launch; a Reduce Transparency change now applies on relaunch, as before.

## Audit round 2 (whole project)

- Bottom media strip: a swipe or a held contact between two taps now ends the pending tap, so separate gestures cannot form a double tap. Two tests cover it.
- Keyboard backlight: both private selectors are checked before use, so a missing brightness method degrades the feature.
- Cursor freeze: `stop()` releases through the normal unfreeze path, so the mouse re-associates when the event tap is unavailable. It checks the hold timer, not the `frozen` flag: on quit the controller clears that flag first, and the release it queues on main never runs.
- Wake restart removed. The 2026-11-13 crash report shows the wake path `restart()` → `MultitouchSource.stop()` → `MTDeviceStop` trapping in `__MTDeviceRelease` with `CFRelease() called with NULL`. The source now stays running across sleep. Verify the edges after a sleep; relaunch if they stop.
- Dead code removed: `MenuBarView`'s unused store and toggle parameters, `StatusItemController`'s store, `AppModel.isMuted`, `Theme.surfaceRaised`, `Theme.hairline`, and the per-gesture `NSLog` calls. The menu panel uses `Theme.panelRadius`.
- Onboarding primary button: the system bordered-prominent style drew the label above the capsule in the live window. It is now a SwiftUI capsule button with a centered label and the Return shortcut. Off-screen renders pass; live confirmation pending.
- Project links are buttons, so keyboard and VoiceOver can open them. The row keeps the Button's own accessibility element, so the button trait stays. Not checked with VoiceOver.
- A top-edge slide blocked by Accessibility no longer starts the watchdog, so the HUD is not cut short and the slide does not restart mid-touch.
- Onboarding corner copy lists the current 13 actions.

## Audit round 3 (whole project, 2026-11-13)

- `MultitouchSource` keeps the device list (`CFArray`) until `stop()`. The device pointers were borrowed from an array released at the end of `start()`, so this app held no retain on them. This may be the cause of the wake crash in `MTDeviceStop` (inference, not verified). The wake restart stays removed until a sleep test runs.
- The 1.2 s watchdog runs only for level slides (left, right, keyboard top). A bottom swipe never re-armed it, so a hold past 1.2 s reset the engine mid-swipe and hid the HUD.
- With "Require Fn or Option" on, releasing the key mid-slide now ends the slide. Before, every later frame was dropped, the lift included, and the pointer stayed frozen until the watchdog.
- VoiceOver can change settings: each toggle row has a default action and the button trait. `MenuSwitch` no longer hides its Button with `.accessibilityElement(children: .ignore)`. Not checked with VoiceOver.
- A later Accessibility grant re-arms the cursor event tap and the key monitor, unless a freeze is active.
- The "Launch at login" switch syncs with `SMAppService.mainApp.status` each time Settings opens.
- Removed dead code: `GestureController.store`, `AppModel.onOpenSettings`, `GestureEngine.Tracked.last`.
- The Settings tab change honors Reduce Motion. The keyboard help text describes the absolute slide. The mic failure HUD says "Could not toggle mic". Onboarding uses `appleGreen`. README no longer says "quick mute".
- The UID lookup in `AudioRoutingService` passes an explicit pointer, so the release build has no warnings.

## Audit round 4 (2026-11-13)

- A slide starts only when a finger lands in an edge. Pointer movement that drifted into an edge started a slide or a bottom swipe, and a contact left over from a horizontal cancel started a new slide on the next frame. Corner taps still track moving contacts. Three tests cover it. Side effects: a finger that lands during the 0.8 s typing cooldown must lift and land again. With "Require Fn or Option" on, press the key before the finger lands; a finger already down when the key goes down does not start a slide.
- The keyboard backlight reaches full. The engine drops the edge width and the 5 percent warm-up from the pull, so the longest pull stopped at step 14 or 15 of 16, and a backlight at 16 never picked up. `ValueMapper.keyboardLevel` scales the pull by the travel every slide can reach. Two tests cover it.
- Brightness controls the built-in display, found with `CGDisplayIsBuiltin`, not the main display. It falls back to the main display when no built-in one is online. The lookup runs per call, because displays come and go. Not tested with an external display as main.
- An unknown corner action in `settings.json` is dropped alone. Before, it failed the whole decode, and every setting fell back to the defaults. One test covers it.
- The bottom swipe skips YouTube only in the front browser.
- A normal quit keeps the mic as the user left it. The restore at launch still undoes a mute that a crash left behind. On a mic with no mute property, the saved gain is gone after a quit, so the next "Toggle mic" sets the input volume to 0.5.
- The self-test reads brightness and volume back and fails when they did not change.
- `postSystemKey` is the one system-key post for media keys and backlight keys. The HUD and haptic limit checks use `mapper.segments`. The keyboard step count stays a separate constant, because it is a hardware step count.

## Design pass (2026-11-13)

- Volume is visible in light mode. It was a fixed white on a light card.
- The typing guard row is no longer dimmed to 50%. Its text was near 2:1 contrast (estimate).
- The panel drops the "On" pill (the switch says the same), shows warnings as cards with a title and a bordered "Open System Settings" button, and has a roomier footer: "Settings…" and "Quit MacPad+" as full-width rows with ⌘, and ⌘Q hints. The hints are labels only; the panel handles no keys.
- Settings moved to a toolbar window with grouped forms (see Settings window). The custom sidebar, `SettingCard`, `SettingToggleRow`, `LinkRow`, `IconTile` and the horizontal `LevelBar` are gone. `MenuSwitch` stays for the panel.
- Help text sits under each setting, so the (i) popovers are gone from Settings. The panel keeps one.
- Checked: release build has no warnings, 40 tests pass, and the panel and all four panes render in light and dark. Not checked: the toolbar and window title in the running app (the shots draw pane content only), VoiceOver, and Increase Contrast.
- Not changed: the onboarding demo still uses orange and blue rails.

## Roadmap (priority order)

1. Git repository + GitHub import (README, CI badge, first release tag).
2. Notarization + Developer ID signing + notarized DMG release.
3. Update check ("Check for Updates" opens GitHub Releases; Sparkle optional).
4. Per-app profiles: edge and corner overrides per app, with inheritance. Main v1.1 feature.
5. External display brightness: blocked. BetterDisplay controls both Dells; this app cannot reach a usable AV service. See Open issues.
6. Browser YouTube next/previous: per-app key mapping for the media strip.
7. Magic Trackpad haptics verification.
8. Magic Mouse edge support.
9. Onboarding polish: VoiceOver tour of settings, reduce-transparency audit.
10. Localization.
11. v2 candidates, only if users ask: mic level edge, seek edge, app-switch edge.

## Maintenance

1. Rebuild with `./Scripts/build.sh --install`. Accessibility stays granted.
2. The Settings links (Source code, Report an issue) open `github.com/sabuz796/mac-pad-plus`. They work only while that repository is public, and the issues link needs Issues turned on.
3. Add screenshots or a short recording. Screen capture is blocked in this session.

## Open issues
- Edge sliders, HUD, haptics, pointer freeze, typing guard, swapped-side icon, outside-click dismissal, and the menu bar panel are confirmed on this Mac.
- The `MTContact` layout is 96 bytes. `pathIndex`, `state`, and `normalized.position` are used. `zTotal` is passed as pressure, but palm rejection still relies on one-finger detection and the typing cooldown.
- Bottom swipe on YouTube: browsers ignore the MediaRemote skip commands. A probe (2026-11-13) sent commands 12, 13, 14, 15, 17 and 18, with and without `kMRMediaRemoteOptionSkipInterval` = 10. Each was accepted, and the video didn't move in Firefox or Safari. The probe couldn't read the playhead either (`MRMediaRemoteGetNowPlayingInfo` returned nothing). So `BrowserSkipService` sends YouTube's own seek key, L (+10 s) or J (−10 s), with `CGEvent.postToPid` to the browser only. It acts only when a listed browser is the front app. `YouTubeTarget` (core, tested) accepts a focused window title containing "- YouTube", but not YouTube Music, and blocks the key when a text field has focus. Browsers checked: Firefox, Safari, Chrome, Brave. A browser missing from that list gets nothing. A browser in the background never takes the key, so a YouTube tab behind the music app cannot steal the swipe. With no match, or with Accessibility off, the swipe changes track. Tested by the user: Firefox, Safari and Brave skip 10 s both ways. Chrome is untested. Unknown: whether Chrome reports a focused text field without its full accessibility tree. A probe run from Terminal was inconclusive: Terminal had no Accessibility, so the keys were likely dropped.
- Haptics work while MacPad+ is front. The background test was inconclusive. If background haptics fail, the app needs a private actuator fallback.
- Quick mute and media strip are user-tested with a real player. The player name was not recorded. The HUD confirms the gesture, not that the player acted.
- Single tap does nothing for play/pause and mute. Double-tap works. The 80 ms minimum gap stops duplicate contact frames from counting as a double-tap.
- Login item registration requires a proper signed app bundle. Ad-hoc builds may fail.
- Cursor freeze holds the pointer and hides it. The event tap may fail without Accessibility, but the 60 Hz warp timer works without it. The watchdog releases the pointer after 1.2 seconds if a slide is missed.
- An ad-hoc build loses Accessibility on every rebuild, because macOS knows it only by its code hash. Builds signed with `MacPad Dev` are known by bundle ID and certificate, so they keep the grant. Confirmed by the user: a rebuild with no source change and a rebuild after a code change (2026-11-14, HUD fix) both kept the grant.
- The typing guard does not work without Accessibility. `CGEventSource.secondsSinceLastEventType` was tested as a permission-free fallback and did not track typing, so it was not used.
- No macOS 13 or Intel test machine is available.
- Wake crash: `~/Library/Logs/DiagnosticReports/MacPadPlus-2026-11-13-170311.ips` shows `MTDeviceStop` crashing inside the private framework when the wake observer called `restart()`. The automatic restart is removed. A safe restart that does not call `MTDeviceStop` on the old device is not designed yet. If the trackpad stops after sleep, relaunch the app.
- No external display is attached. DDC/CI is not implemented.
- Local builds are signed with a self-signed certificate, not notarized. Other Macs treat them as unsigned. The `MacPad Dev` certificate expires after Keychain Access's default validity; a new one needs one more Accessibility grant.
- The menu bar panel was inspected by the user. No screenshot was captured because screen capture is blocked in this session.
- Corner actions: Lock screen works after Accessibility is granted. Sleep Mac and Screenshot are untested.
- Sleep Mac calls `pmset sleepnow`. It should run as the logged-in user, but this is untested.
- Screenshot posts Command-Shift-4, so the system draws its own selection UI. The app needs Accessibility for the key event and no Screen Recording grant. Spawning `screencapture` was tried first and produced no UI.
- The bottom corners take the outer 8% of the bottom edge, so the media strip is shorter at each end.
- Force-killing MacPadPlus while its panel or popup menu was open wedged the menu bar input system-wide once; every status icon stopped responding until a restart. Rule: check for open windows first, and prefer a graceful quit. The user approved SIGTERM for rebuilds when no panel or window is open.
- `SegmentPicker` options are plain buttons, so they take keyboard focus only with Keyboard navigation turned on in System Settings. The system segmented control has the same limit.
- The level card always puts brightness on the left. With Swap sides on, the card doesn't match the trackpad. The onboarding test page has the same gap.
- The haptic actuator is untested by feel. A background tick may be weak or silent.
- External display brightness is paused. BetterDisplay changes both Dells, so the hardware allows it. From this app: `DisplayServicesCanChangeBrightness` is false for both displays; the one external `DCPAVServiceProxy` returns no EDID and answers I2C with `0xE0114000`; `DCPAVDeviceProxy` and `DCPAVControllerProxy` crash when handed to `IOAVServiceCreateWithService`. One Dell runs on DisplayLink and needs a different command. Revisit with a reference implementation.
- The keyboard backlight edge is wired but not user-tested. Pick-up gives no feedback until the finger reaches the current level: no HUD and no ticks. The pick-up, quit-release, and flush fixes live in the app target, which has no test target, so they are verified by build and by reading only.
- Hover states and tooltips are not verified by the agent; it cannot move the pointer.
- Typing guard: confirmed on hardware (see Test log). The app target has no tests, so the clock fix has no unit test.
- The MultitouchSource lock is verified by reading and by the suite only. No Thread Sanitizer run has hit the real callback thread.
- Second menu bar wedge (2026-11-12): after a graceful quit, deleting `/Applications/MacPadPlus.app`, and relaunching the same bundle id, WindowServer stopped granting status item slots to every new process. The app's item existed in AppKit (button non-nil, `button.window` non-nil, visible) but no window reached the Window Server, so the icon never appeared and the panel opened at its unpositioned default frame (0, 520). A clean 20-line probe app with no MacPad+ code failed identically, so this is not MacPad+ code. `killall SystemUIServer`, `killall ControlCenter`, and `killall Dock` did not heal it. The earlier wedge needed a restart; this one needs logout/login or a reboot (pending user action). Diagnostic probes live in `.build`: `probe-windows.swift` (lists an owner's windows), `probe-status.swift` plus `Probe.app` (minimal status item), `probe-len.swift` (sentinels and screens), `probe-fullscreen.swift`; `Scripts/menubar.swift` scans the menu bar band.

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
- Settings use a toolbar with panes, not a sidebar. Apple's settings guidance asks for a fixed toolbar that marks the active pane and a title that names it.
- Green means "on" only: switches, the onboarding check, the corner tutorial glow. Links, sliders and buttons use the system accent. Before, green also marked links and the selected segment.
- Feedback comes before the action. Lock and Sleep would swallow a HUD drawn afterwards.
- The YouTube skip considers only the front app. A background browser with a YouTube tab took the swipe from the music app.
- A normal quit keeps the mic state. Restoring on quit unmuted a mic the user wanted muted. The launch restore stays for crashes.
- Do not restart the Multitouch source on wake. `MTDeviceStop` traps inside the private framework during wake; leaving the source running is safer. Relaunch is the fallback if edges stop after sleep.
- Local builds are signed with a self-signed `MacPad Dev` certificate. An ad-hoc signature is only a code hash, so every rebuild lost the Accessibility grant. With the certificate, the designated requirement is `identifier "app.macpad.plus" and certificate leaf`, which stays the same across builds. The certificate gets no hardened runtime or timestamp; those matter only for notarization. `--install` copies over the bundle instead of deleting it, because a delete and relaunch once wedged the menu bar.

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
- Typing guard clock fix (2026-11-13): the old build failed the hold-Space test. With Accessibility on, holding Space in Notes and sliding the left edge still changed brightness, so the guard never fired. The earlier 10-second test had passed only because of the slide gate. With the new build installed (key times moved onto the touch-frame clock), the same test leaves brightness unchanged. A slide 2 s after releasing Space changes brightness again. This supports the clock mismatch as the cause.
- Corner actions: build and 26 unit tests pass, including a double-tap in all four corners and settings migration. Not tested on hardware.
- Lock corner: confirmed working after the Accessibility re-grant.
- Settings: all four panes rendered in light and dark after the design pass. The toolbar, hover, and tooltips are not covered.
- Actions: build and 29 tests pass. Ten corner actions were added this session; only Lock screen and Screenshot are confirmed on hardware. Mute mic, Next output, Mission Control, Screen saver, and the media actions are not run end to end. Shortcut, key-combo watching, and the recorder are not run end to end.
- Actuator probe: `MTDeviceGetDeviceID` takes a device and an out pointer; it returned 144115188075855915 for the trackpad. `MTActuatorCreateFromDeviceID`, `Open` (0), `IsOpen` (true), and `Actuate` (0) all succeeded.
- External display probe: one `DCPAVServiceProxy` reported Location External for two Dells, and the DDC write and read returned non-IOReturn codes. DDC is not implemented.
- Review: a subagent review of the Shortcut, Key combo, and onboarding changes found three blockers (layout-dependent Command-Q detection, a recorder left armed after window close, an unreachable shortcut failure path). All three are fixed. Its action and onboarding findings above are fixed too.
- Keyboard backlight probe: illumination key 21 raised the level 0.0 to 0.0625 and key 22 returned it to 0.0. `setBrightness:` did not change it. The Behavior row renders.
- Not tested: Magic Trackpad, background haptics, macOS 13, Intel, notarization.
- Dock icon fix: release build passes and 38 unit tests pass. The built app launches as `type="UIElement"`. An AppKit probe confirmed an accessory app can still show, activate, and key a window (`policy=1 active=true key=true`).
- Audit fixes: 38 unit tests pass. Red-green confirmed: the corner long-hold test and the reviewer's reset and triple-tap cases all failed before their fixes and passed after. `swift test` needs `--disable-sandbox` and a workspace module cache in this session's sandbox; see the test command in the README.
- Audit round 2: 40 unit tests pass; release build passes. The two bottom-strip tests failed before their fix and pass after. The 2026-11-13 wake crash report led to removing the wake restart.
- Clean install (2026-11-13): removed the app, `Application Support/MacPadPlus`, the preferences plist, and CrashReporter metadata. Reset Accessibility with `tccutil`. Unregistered the login item; macOS keeps it as a disabled record. Installed the final build. The app runs as `type="UIElement"` and onboarding is the only onscreen window.
- Onboarding button fix (2026-11-13): the live system button drew its label above the capsule; the off-screen page 0 and permission page render correctly with the custom button. The installed bundle is updated. The running process is the old build; quit and reopen to load the fix. No screen capture, so live confirmation is pending.
- Audit round 4 (2026-11-13): 50 unit tests pass; release build passes with only the existing x86_64 deprecation warning. Red-green confirmed: the three edge-entry tests, the full-pull backlight test, and the unknown-action settings test failed before their fixes and pass after. `--self-test` prints brightness ok and volume ok with the new read-back check. Not tested: an external display as main, the YouTube front-app rule, and mic state after quit.
- HUD percent (2026-11-14): the HUD showed the raw finger position, redrawn only at each 1/16 segment boundary, while the panel and onboarding showed the level that was set. The HUD was about 3 percent off. It now shows the set level and updates when that level changes. User-confirmed: the HUD and the panel match.
