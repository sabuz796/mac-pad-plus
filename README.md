# MacPad+

MacPad+ turns the edges of a Mac trackpad into brightness and volume controls. It is a menu bar app written in Swift. It is open source under the MIT license.

Status: working prototype. Edge sliders, the HUD, haptics, pointer freeze, the typing guard, the swapped-side icon, outside-click dismissal, corner actions, the media strip, and the menu bar panel work on this Mac.

## What it does

- Slide the left edge up or down to change the brightness of the built-in display. This works even when an external display is the main one.
- Slide the right edge up or down to change volume.
- Pull down from the top edge to set the keyboard backlight. The distance from the edge is the level: 0 at the edge, full at the bottom. The level does not change until your finger reaches the current level, so a slide never drops it to 0 first.
- Double-tap a corner to run the action you assign to it. Nine are built in: Mute, Toggle mic, Next output, Play/Pause, Next track, Previous track, Mission Control, Screen saver, and Screenshot. You can also assign Lock screen, Sleep Mac, Shortcut, or Key combo. Top-right mutes by default. A corner with no action, or a Shortcut or Key combo that is not set up, shows a short message instead of doing nothing.
- Watch a short animation of the corner double-tap in onboarding.
- Swipe the bottom middle to skip tracks. On YouTube in Firefox, Safari, Chrome or Brave, the swipe skips 10 seconds instead when the browser is in front. Double-tap it to play or pause. Its switch is in the Gestures list at the top of the Trackpad page in Settings.
- The Trackpad page in Settings lists all four gestures first, with switches for the top and bottom ones. Click a side edge or a corner on the map below to change it.
- See your trackpad in the menu panel: the side rails show the levels. On the onboarding Try it page, the edge you slide also lights up.
- See a HUD message for Next, Previous, Play/Pause, Muted, and Unmuted.
- Hold Shift-Option for fine steps.
- See a native-style HUD on the screen with the pointer, at the bottom or beside the edge you slide.
- Feel a haptic tick at each step.
- Keep the pointer still while you slide. It hides during the slide and returns when you lift.
- Click outside the menu panel to close it.
- Keep normal scrolling and clicks. Only a one-finger slide that starts at the edge counts.
- Get updates. MacPad+ checks GitHub every 1, 7 or 30 days (7 by default) and installs updates by itself (you can turn this off). Change this under Updates on the General page in Settings.

The app lives in the menu bar. It has no Dock icon, including while Settings or onboarding is open.

## Requirements

- macOS 13 or later.
- A MacBook trackpad or a Magic Trackpad.
- A built-in keyboard backlight for the top-edge control.
- Accessibility permission for media keys and for ignoring gestures while you type.
- Xcode 16 or later to build. The current build was tested with Xcode 27.2 on macOS 27.2.

Intel Macs are not tested. The build is universal, but no Intel test has run.

## Build

```sh
./Scripts/build.sh --run
```

The script builds a release binary and creates `.build/MacPadPlus.app`. `--run` opens it from there. `--install` quits the running copy, copies the new build to `/Applications/MacPadPlus.app`, and opens it:

```sh
./Scripts/build.sh --install
```

### Keep Accessibility across rebuilds

macOS knows an ad-hoc signed app only by a hash of its code. Every build has a new hash, so the Accessibility grant stops working after each rebuild. The switch in System Settings still shows on, but it belongs to the old build, so you have to remove the entry and add it again.

A local signing certificate fixes this. macOS then knows the app by its bundle ID and the certificate, and neither changes between builds. Create the certificate once:

1. In Keychain Access, choose Keychain Access > Certificate Assistant > Create a Certificate.
2. Set Name to `MacPad Dev`, Identity Type to Self-Signed Root, and Certificate Type to Code Signing. Leave "Let me override defaults" off, so the certificate holds no name or email.
3. On the first build, macOS asks whether `codesign` may use the key. Choose Always Allow.

The script signs with `MacPad Dev` when it finds it in the keychain. Without it, the script signs ad hoc and prints a warning. After the first build signed with the certificate, remove the old MacPadPlus entry from Privacy & Security > Accessibility once, or run `tccutil reset Accessibility app.macpad.plus`, and grant access again. Later builds keep the grant.

The private key stays in your login keychain. Nothing goes to Apple, and the repository holds only the name `MacPad Dev`. Never export the key or commit a `.p12` file: an app signed with it would inherit MacPad+'s Accessibility grant on your Mac.

The certificate does not help on other Macs; Gatekeeper treats the app as unsigned there. A public release needs a Developer ID and notarization. Set `CODESIGN_IDENTITY` to sign with one:

```sh
CODESIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" ./Scripts/build.sh
```

## Run

```sh
open .build/MacPadPlus.app
```

The first run opens a setup window. It explains the Accessibility permission, then lets you test both edges.

The Feedback settings page has a Test button next to Strength. It fires one tick with the current strength.

## Release an update

Updates use [Sparkle](https://sparkle-project.org) (MIT license). Each update is signed with your own private key, so no Apple Developer ID is needed.

One time only:

1. Create the MacPad Dev certificate (see "Keep Accessibility across rebuilds"). Releases must use it: an ad-hoc app gets a new identity each time, and every user would lose the Accessibility grant on each update.
2. Make the update key. It stays in your login Keychain; only the public key goes in the app.

   ```sh
   .build/artifacts/sparkle/Sparkle/bin/generate_keys
   ```

   Put the printed public key in `Resources/Info.plist` as `SUPublicEDKey`. Back up the private key with `generate_keys -x <file>` and keep that file in a password manager, never in the repo. If you lose the key, users must download the next version by hand.

Each release:

1. Raise `CFBundleShortVersionString` in `Resources/Info.plist`. The build number (`CFBundleVersion`), which Sparkle compares, is set by `build.sh` from the commit count, so it rises by itself.
2. Run `./Scripts/release.sh`. It builds, zips, signs the zip and writes `appcast.xml` into `release/v<version>/`. It stops if the app is ad-hoc signed or holds your home folder path.
3. Create a GitHub release tagged `v<version>` and upload both files. The app reads the feed from the latest release, so mark it as the latest and not as a pre-release.

## Test

```sh
swift test
```

If SwiftPM fails because it is already running inside a sandbox, add `--disable-sandbox`.

The package has unit tests for the gesture state machine, edge zones, value mapping, and settings.

There is also a runtime self-test:

```sh
.build/MacPadPlus.app/Contents/MacOS/MacPadPlus --self-test
```

It checks brightness, volume, haptics, and that the trackpad source starts. It changes brightness and volume, reads them back, and prints "failed" and exits non-zero if they did not change. It restores brightness and volume after the check.

## Permissions

macOS does not expose raw trackpad contacts to normal apps. MacPad+ uses a private framework to read them. This is why the app is not on the Mac App Store.

Accessibility is used to:

- read when you type, so a resting palm does not change a level;
- send media keys;
- send the Lock screen shortcut.

Screenshot opens the system selection UI. The app does not keep the image.

Pointer freeze has a timer fallback and works without Accessibility.

The app reads one key combo, and only when you record it for a Key combo action. It does not look at your screen, except while a Screenshot corner action runs. It has no analytics. Its only network request is the update check to GitHub, which sends no data about you or your Mac. You can turn it off in Settings.

## Architecture

```
Sources/MacPadCore/   pure Swift gesture engine, edge zones, value mapping, settings
Sources/MacPadApp/    AppKit shell, SwiftUI views, private framework bridges
Tests/                 unit tests for the core
Scripts/               build, icon, and probe scripts
```

The hot path is event driven. It reads a contact frame, updates a small state machine, writes the system level only when the quantized value changes, and updates the HUD with that same value. The HUD, the menu panel, and onboarding show the same percent. The HUD uses Core Animation layers, not SwiftUI layout.

## Known limits

- Private frameworks can change in any macOS update. The app degrades if a symbol is missing, but a future OS may still break it.
- The app is not notarized yet. Ad-hoc builds may show a Gatekeeper warning.
- Per-app profiles are not implemented.
- The keyboard backlight edge reads its level through a private framework and writes by posting the system brightness keys.
- Lock screen, Key combo, Screenshot, and the keyboard backlight need Accessibility. Without it they show "Enable Accessibility" and nothing runs.
- Toggle mic uses CoreAudio. Quitting or a crash leaves the mic as you set it; the app never turns a mic back on by itself. If the input device has no mute property, it sets the input volume to zero instead.
- Next output cycles the default output device. Virtual and aggregate devices are included.
- A Shortcut action needs the Shortcuts app. A Key combo action and the Screenshot action need Accessibility. The key combo needs at least one modifier and rejects Command-Q and Command-W.
- External display brightness is not implemented. On a Mac with no built-in display, the left edge may show the level moving while the screen does not change.
- Corner mute and the media strip are tested with a real player. The HUD shows that the command was sent. Some players may ignore next or previous.
- Magic Trackpad haptics are not tested.
- Haptics work while MacPad+ is front. Background haptics were not clearly verified.
- Cursor freeze has a 1.2 second watchdog. If the app misses the end of a slide, it releases the pointer and shows it again.
- The app restarts the trackpad source 1 second after wake, and when a trackpad connects or disconnects. Connecting or removing a Magic Trackpad is not tested.
- An ad-hoc build loses the Accessibility grant after every rebuild, and the typing guard stops until you grant it again. Sign with the `MacPad Dev` certificate to keep the grant (see Build).
- The typing guard waits 0.8 seconds after the last key press. A slide must also move at least 5 percent of the edge while held for at least 60 ms. Taps, press-drumming, and palm drift never reach that gate.
- The typing guard cannot see typing in password fields, or in Terminal with Secure Keyboard Entry on. macOS hides those key presses from other apps. The panel shows "Off" on the typing guard row when the grant is missing.
- A corner double-tap needs the first tap to be short, under 0.3 seconds. A long rest in a corner followed by a tap does not fire. A third tap in a row fires nothing; the pairs are first-and-second, then third-and-fourth.
- Palm-heel contacts are rejected at touch-down: narrow and long ellipses (short axis under 6.5 and long axis over 9.2 sensor units), as calibrated on this trackpad.
- Only one trackpad is read: the one with the larger surface. With a Magic Trackpad connected to a MacBook, the built-in trackpad's edges do nothing. The Touch Bar device is ignored, so typing near it cannot change a level.
- Lock screen sends Control-Command-Q, so it needs Accessibility.
- Sleep Mac asks the system to sleep the way the Apple menu does. It waits until your finger has been off the pad for 1.5 seconds, because a touch right before sleep wakes the Mac again. macOS may ask once whether MacPad+ can control loginwindow. The whole Mac sleeps, so audio stops and the corner does not respond until you wake it.
- The bottom corners use the outer 8% of the bottom edge, so the media strip is a little shorter on each side.

## License

MIT. See `LICENSE`.
