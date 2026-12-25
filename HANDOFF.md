# HANDOFF

## Date
2026-12-25

## Branch
`main`. `dev` (made 2026-12-24) went into main by fast-forward on 2026-12-25. v0.1.2 is prepared on main; GitHub Releases shows whether it is out. v0.1.1 released 2026-12-12 from c269464 (ad hoc, build 79). v0.1.0 (build 35) came before it.

## State
- MacPad+ 0.1.2 is a working prototype. It builds and passes 118 unit tests.
- New in 0.1.2 (2026-12-24): the keyboard light slides along its edge (right brightens, left dims); the update prompt with daily checks; the release certificate; colored corner icons (`ActionBadge`, owner picked "App tiles" from three demos); "Playing" and "Nothing to play"; the media swipe on any website and Facebook reels. The owner tried the slide, the messages, YouTube and reels: they work.
- Released in 0.1.1: the 11 findings of a whole-repo audit are fixed. An Opus judge reviewed them; its findings are answered in `.100x/review/`. Not hand tested yet.
- Released in 0.1.1 (built 2026-12-11): smooth slides (256 steps, part-filled HUD segments), keyboard light by the CoreBrightness setter with keys as fallback, active area as any height dragged on the map (`AppSettings.activeHeight`, old `activeArea` read once), YouTube skip 10/15/30 s, media swipe only while something plays, Require a key with a chosen key. Second fix the same day: the keyboard pull has no pick-up and skips the Accessibility gate when the setter works. Third fix: level writes on their own queue (newest per level), engine sends every locked frame, map rails and zones to scale with an Edge width handle. Fourth pass: Settings map is the minimal Outline design with zones, dot handles and values shown on hover only (owner's pick; the ruler map was removed), levels polled 8 times a second only while a map is on screen (`AppDelegate.watchLevels`, reads measured about 1.2 ms). Fifth pass: every slide (sides and keyboard) moves from the current level; side slides start at touch-down in `EdgeZone.sideBand` (corner 0.08 plus a 0.04 gap at each end), and at the edge ends after a clear 0.05 move up or down (`EdgeZone.sideEnd`). The map draws its outlines only while the pointer is on it. The owner hand tested all of this on 2026-12-11: all works.
- The UI is direction B, "Live Trackpad": the panel shows a live map of the trackpad (`LiveTrackpadView`), one setup card replaces two warnings, the Trackpad page opens on the map, and onboarding uses the same live map (welcome and corners pages, where a corner click picks its action through the shared `CornerEditor`), the HUD can show beside the slid edge (`HUDPosition`, Bottom by default), and Settings has three panes: General, Trackpad (clickable map: a clicked edge is outlined and its settings show below the map, the left edge on open; corners open a popover with the action list), Feedback.
- Security audit (quick, source-only) of 2026-12-11 is fixed: hardened runtime on every build, signed update feed, feed URL only from Info.plist, key-combo rule at send time, mic mute on every channel. Report outside the repo; nothing confirmed, 3 leads and 2 gaps, all addressed.
- Two polish passes and six review rounds by an Opus judge are done and answered (`.100x/`, not in git). The owner hand tested build 0387569 on 2026-12-11 (relative slides, corner taps, top edge rest and pull, media swipe with a paused player, Settings map, panel levels): all OK.

## Done
- SwiftPM package: `MacPadCore` (pure logic, tested) and `MacPadApp` (AppKit shell, SwiftUI content, no test target).
- Edges: left and right slide brightness and volume; top slides the keyboard backlight right and left from the current level; bottom strip swipes next/previous and double-taps play/pause. In the front browser, YouTube and Facebook reels seek by the chosen seconds and other sites get an arrow key.
- Corners: double-tap runs one of 12 actions (media actions removed 2026-12-11; Show Desktop and Open app added), stored as `[String: CornerAction]` in `settings.json`.
- Gesture engine: a slide starts only when a finger lands in an edge. Axis lock, warm-up gate, palm gate, 0.8 s typing cooldown, 80 ms double-tap guard.
- Cursor freeze, HUD, haptics (public API in front, private actuator in background), onboarding, toolbar settings window, menu bar panel.
- Multitouch source restarts 1 s after wake or a trackpad change. Two sleep cycles passed.
- The 13 corner actions of 2026-12-04 fired from real double-taps. Show Desktop and Open app are not yet tested by hand.

## Next
0. Back up the `MacPad+ Release` certificate (owner). Users on 0.1.1 get 0.1.2 the old silent way; the prompt first shows for the version after it. Then check a real update from the GitHub feed to that version.
- The README animation (`docs/brag.gif`) still shows the 0.1.1 keyboard pull; a note under it says so. Make a new one.
- Hand test the audit fixes (about 5 minutes): Require a key on, rest a finger on an edge with the key up, lift, then hold the key and double-tap a corner (must fire first time); volume slide and mute corner on the built-in speakers and one USB or Bluetooth output; mic mute corner (no "Could not toggle mic" on a mono USB mic); YouTube skip swipe in a busy browser (pointer comes back at once).
- Tested 2026-12-24 with test copies and a local signed feed: real Sparkle updates by Install and Relaunch, by quitting, and from an ad hoc copy to a certificate-signed one. Not tested: a kept Accessibility grant on a second Mac, and an update from the GitHub feed.
1. The owner hand tested the live-map redesign, edge-end slides and the full hand-test list (slides, HUD, panel, Settings map, onboarding) on build 0387569, 2026-12-11: all works.
2. Add screenshots or a short recording to the README. README.md is now the beginner guide; build, signing, release, test and architecture docs live in DEVELOPING.md.
3. Developer ID signing and notarization.
5. Per-app profiles for edges and corners.
6. Parked by the owner: a separate shortcut, key combo and app for each corner (today all corners share one of each).

## Issues
- Not tested: Magic Trackpad, background haptics by feel, macOS 13, Intel, an external display as main, YouTube and website skip in Safari, Chrome and Brave.
- Only one trackpad is read: the one with the larger surface.
- External display brightness is not supported. DisplayServices refuses external panels; DDC/CI is not built.
- The app target has no tests. Fixes there (typing-guard clock, `MultitouchSource` lock, backlight pick-up) are verified by build, reading and hand tests only.
- Force-killing the app while its panel is open once wedged the menu bar until logout. `build.sh --install` quits gracefully and copies over the bundle.
- `SegmentPicker` buttons take keyboard focus only with Keyboard navigation turned on in System Settings.
- Gestures pause while the menu panel is open, so the live edge highlight shows only on the onboarding Try it page.
- Deferred UI ideas (owner's call): drag a rail in the panel to set a level; merge welcome and Try it; per-pane Settings heights; keyboard level in the top bar; corner flash; corner marks on Try it.
- Off-screen shots (`--panel-shot`, `--settings-shot`, `--onboarding-shot`) read the saved settings, a fresh model and this Mac's keyboard light, so they never show a live flash.

## Risks
- Private frameworks (`MultitouchSupport`, `DisplayServices`, `MediaRemote`, `CoreBrightness`, `CoreDock`) can change in any macOS update. Each symbol is looked up at run time, so a missing one disables a feature instead of crashing (inference for the actuator call, whose signature comes from community headers).
- `MTDeviceStop` on a trackpad that was just removed could crash inside the framework (guess).
- Releases up to 0.1.1 are ad hoc. From 0.1.2 `release.sh` signs with the self-signed `MacPad+ Release` certificate (owner's choice, 2026-12-24), so users keep the Accessibility grant. Moving to it costs them one last grant. Losing it, or letting it expire (2036-12-23), costs another; a leaked key lets a fake app use the grant. Local builds use `CODESIGN_IDENTITY="MacPad Dev"`.
- Library validation is off (entitlement) because ad-hoc and self-signed builds have no Team ID. A same-user process could still drop a library into a user-writable bundle. Remove the entitlement with a Developer ID.
- Ad-hoc builds lose Accessibility on every rebuild. A local self-signed certificate keeps the grant; README explains the setup.

## Decisions + why
- `ContactTracker` (MacPadCore) turns each frame's contacts into began, moved and ended; `MultitouchSource` keeps only the framework calls, the filter and the lock. Reason: the input of every gesture now has an exhaustive test (every 4-frame sequence of 3 IDs). The order of several ended samples in one frame follows Set order, as before.
- `AudioChannels` holds the one master-else-every-channel rule for output and mic; the master is tried first, and the channel count is read only when it fails. `HapticService` keeps its `.off` case: a Swift switch must cover every case.
- Swap top and bottom (`AppSettings.swapTopBottom`, `EdgeZone.mediaEdge`) and centered Active areas for top and bottom (`topActiveWidth`, `bottomActiveWidth`, presets in `StripArea`). Owner, 2026-12-12: like the side edges. Presets only; map drag handles for them left out (about twice the map work).
- Bottom double-tap sends K (YouTube) or Space (Facebook reel, Watch or video page) to the front browser tab (`YouTubeTarget.playPauseKey`), because the system play/pause goes to the tab the browser picks. Another app playing keeps the system command. Facebook is matched by the AX page address (`AXURL` of the web area, measured in Firefox), not the title. Feed with nothing playing: nothing is sent (owner test 2026-12-12).
- A bottom swipe on Facebook shows "Can't skip here" when sound comes only from the front browser (`YouTubeTarget.cannotSkip`, CoreAudio process list, macOS 14.2+). Owner, 2026-12-11: no Facebook seeking (it needs a browser developer setting); just no false "Next". Firefox measured; Chrome and Safari sound processes inferred.
- Side slides can start at the edge ends (corner and gap, side column only, up to the active height) after a 0.05 move up or down (`EdgeZone.sideEnd`, `GestureEngine.sideEndStartDistance`). Owner, 2026-12-11: Full must mean the whole edge. A tap there stays a corner tap; a finger that rested before typing never converts.
- Keyboard light writes with `setBrightness:forKeyboard:` (measured 2026-12-11 through the app service: 0.1, 0.35, 0.6, 0.9 set and read back without Accessibility), keys only when it fails or the light is suppressed.
- Keyboard light slides along its edge (owner, 2026-12-24): right brightens, left dims, from the current level, with the side edges' rate, warm-up and fine steps (`GestureEngine` picks the axis by edge). It replaced the pull, whose room above the finger was too small to dim without a special rate.
- Volume writes are slow (measured 2026-12-11: about 15 ms each, worst 43 ms; brightness under 0.3 ms). With 256 steps they blocked the gesture queue and made slides lag or stick, so writes moved to `writeQueue`.
- Side slides move from the current level at one rate (1.4, Precise 0.35), owner's ask 2026-12-11 after trying finger-spot slides: landing high or low jumped the level. No room boost, so the speed is the same top and bottom; a slide that runs out of pad is lifted and repeated.
- "Is something playing" = output device running somewhere (CoreAudio) or MediaRemote isPlaying within 0.3 s. Double-tap play/pause is never blocked, or a paused track could not resume. After one in silence, `waitForPlaying` looks for sound for 1.5 s and the HUD says "Playing" or "Nothing to play". A muted or slow video can wrongly get "Nothing to play"; YouTube and Facebook in front skip the check.
- YouTube 15 s sends L plus the right arrow: YouTube has no 15 s key. Guess: the arrow seeks only when the page, not a text field, has focus.
- Update prompt (owner, 2026-12-24): `UpdatePrompt` shows a floating window that never takes the keyboard, because Sparkle's own opens behind other apps for a menu bar app. Install updates automatically stays on by default; checks are daily. Sparkle trusts updates by the EdDSA key, not the signing certificate.
- Private frameworks allowed: public APIs cannot see finger position at the trackpad edge. Direct distribution only; no Mac App Store.
- One third-party package: Sparkle (MIT), for updates, signed with our own EdDSA key because there is no Developer ID. Private C functions are called with `dlopen` and `dlsym`.
- SwiftPM, not an Xcode project. `Scripts/build.sh` assembles and signs the bundle.
- Minimum macOS 13.0.
- `MTDeviceCreateList` with the largest minimum surface dimension: `MTDeviceCreateDefault` returned the Touch Bar.
- Trackpad y grows upward, so the delta is not inverted.
- The cursor event tap is on only while the pointer is frozen, so pointer moves don't pass through this app's main thread all day.
- Feedback (haptic and HUD) comes before a corner action, because Lock and Sleep swallow anything after.
- Sleep uses the loginwindow Apple event: `pmset sleepnow` right after a touch reached only dark wake.
- A swipe on any other site presses an arrow key (`YouTubeTarget.acceptsArrows`; owner's choice, 2026-12-24, over a list of known sites). Costs: music in a background tab no longer gets Next while another page is in front, and the HUD says "Forward" even where a site ignores arrows. `musicHosts` keep Next. Facebook: reels only (owner tested the keys; one press is 10 s, so `reelPresses` follows the skip setting and 15 becomes 10), the rest still says "Can't skip here".
- YouTube skip sends L/J to the front browser only, so a background tab never takes the swipe from the music app.
- A mic mute is the user's choice. Neither a quit nor a crash undoes it; the next launch leaves the mic as it is.
- Settings use a toolbar with panes, per Apple's settings guidance. Green means "on" only.
- The HUD stays at the bottom by default; "Beside the edge" is an option. The owner chose it.
- Gestures stay paused while the panel is open, so a click in the panel never starts a slide.
