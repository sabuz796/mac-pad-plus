# Developing MacPad+

How to build, sign, test and release MacPad+, and how the code is laid out. For what the app does and how to use it, see [README.md](README.md).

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

The script signs ad hoc unless you name a certificate, so anyone can build without a certificate. For your own builds, pass the certificate:

```sh
CODESIGN_IDENTITY="MacPad Dev" ./Scripts/build.sh --install
```

After the first build signed with the certificate, remove the old MacPadPlus entry from Privacy & Security > Accessibility once, or run `tccutil reset Accessibility app.macpad.plus`, and grant access again. Later builds keep the grant.

The private key stays in your login keychain. Nothing goes to Apple, and the repository holds only the name `MacPad Dev`. Never export the key or commit a `.p12` file: an app signed with it would inherit MacPad+'s Accessibility grant on your Mac.

The certificate does not satisfy Gatekeeper, which treats the app as unsigned on other Macs. Only a Developer ID and notarization do. Set `CODESIGN_IDENTITY` to sign with one:

```sh
CODESIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" ./Scripts/build.sh
```

Every build uses the hardened runtime, so other apps cannot load their code into MacPad+ and use its Accessibility grant. `Resources/MacPadPlus.entitlements` allows Apple Events (for Sleep) and turns off library validation, because ad-hoc and self-signed builds have no Team ID and macOS would otherwise refuse the bundled Sparkle. Remove the library-validation entitlement once releases use a Developer ID.

## Run

```sh
open .build/MacPadPlus.app
```

The first run opens a setup window. It explains the Accessibility permission, then lets you test both edges.

The Feedback settings page has a Test button next to Strength. It fires one tick with the current strength.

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

## Release an update

Updates use [Sparkle](https://sparkle-project.org) (MIT license). Each update is signed with your own private key, so no Apple Developer ID is needed.

One time only:

1. Make the update key. It stays in your login Keychain; only the public key goes in the app.

   ```sh
   .build/artifacts/sparkle/Sparkle/bin/generate_keys
   ```

   Put the printed public key in `Resources/Info.plist` as `SUPublicEDKey`. Back up the private key with `generate_keys -x <file>` and keep that file in a password manager, never in the repo. If you lose the key, users must download the next version by hand.

2. Make the release certificate, `MacPad+ Release`: self-signed, for code signing, valid for 10 years or more, with no name or email in it. macOS knows the app by its bundle ID and this certificate, so users keep their Accessibility grant when they update. Back it up from Keychain Access (File > Export Items) into a password manager, never into the repo.

   Two things can go wrong with it. If you lose it or it expires, every user must grant Accessibility again. If someone else gets its private key, an app they sign can use the grant that users gave MacPad+, and a self-signed certificate cannot be revoked. So choose Allow, not Always Allow, when macOS asks whether `codesign` may use the key.

There is no Apple Developer ID, so macOS still blocks the first open (Gatekeeper); the README explains how to get past it. Releases up to 0.1.1 were ad hoc signed, so users who update from those must grant Accessibility once more.

Each release:

1. Raise `CFBundleShortVersionString` in `Resources/Info.plist`. The build number (`CFBundleVersion`), which Sparkle compares, is set by `build.sh` from the commit count, so it rises by itself.
2. Run `./Scripts/release.sh`. It builds, zips, signs the zip and writes a signed `appcast.xml` into `release/v<version>/`. The app only accepts a signed feed (`SURequireSignedFeed`). It stops if the app lacks the hardened runtime or holds your home folder path. It always signs with `MacPad+ Release`, and macOS asks for the key once per signed part.
3. Create a GitHub release tagged `v<version>` and upload the three files: `MacPadPlus.dmg` (the README's Download badge links to it by this fixed name), the zip and `appcast.xml`. The app reads the feed from the latest release, so mark it as the latest and not as a pre-release.

## Architecture

```
Sources/MacPadCore/   pure Swift gesture engine, edge zones, value mapping, settings
Sources/MacPadApp/    AppKit shell, SwiftUI views, private framework bridges
Tests/                 unit tests for the core
Scripts/               build, icon, and probe scripts
```

The hot path is event driven. It reads a contact frame, updates a small state machine, writes the system level only when the quantized value changes, and updates the HUD with that same value. The HUD, the menu panel, and onboarding show the same percent. The HUD uses Core Animation layers, not SwiftUI layout.
