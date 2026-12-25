<p align="center">
  <img src="docs/icon.png" width="128" height="128" alt="MacPad+ app icon">
</p>

<h1 align="center">MacPad+</h1>

<p align="center">Slide a finger along the edge of your MacBook trackpad to change the brightness, the volume and the keyboard light.</p>

<p align="center">
  <a href="https://github.com/sabuz796/mac-pad-plus/releases/latest/download/MacPadPlus.dmg"><img src="https://img.shields.io/badge/Download_for_Mac-DMG-000000?style=for-the-badge&logo=apple&logoColor=white" alt="Download for Mac"></a>
</p>

![MacPad+ in 23 seconds: sliding the trackpad edges changes brightness, volume and the keyboard light, and a double-tap on a corner runs the action you picked for it.](docs/brag.gif)

The animation shows version 0.1.1. Since 0.1.2, you slide right or left along the top edge for the keyboard light instead of pulling down.

MacPad+ is a small, free app. It lives in the menu bar, the strip at the top of your screen near the clock. It is open source under the MIT license.

## What you can do

| On the trackpad | What happens |
|---|---|
| Slide up or down along the **left edge** | Screen brightness goes up or down |
| Slide up or down along the **right edge** | Volume goes up or down |
| Slide right along the **top edge** | The keyboard light gets brighter. Slide left to dim it |
| Swipe left or right along the **bottom edge** | Previous or next song, or a skip in a web video (see [Skip in web videos](#skip-in-web-videos)). Works only while something plays |
| Double-tap the **bottom edge** | Play or pause. On YouTube and Facebook videos, the video in the tab in front, unless another app is playing |
| Double-tap a **corner** | An action you pick, like Mute or Lock screen |

The rest of the trackpad works exactly as before. Only a one-finger slide that starts right at the edge counts.

Every slide moves the level from where it is. At 50%, a slide up goes above 50% and a slide down goes below it, wherever your finger lands. To go further, lift your finger and slide again. With the active area at Full, a side slide works along the whole edge. Near a corner, move your finger clearly up or down (about 4 mm) and it becomes a slide. A tap there stays a corner tap.

While you slide, you feel a small tick, and a level bar shows on the screen.

### Skip in web videos

What a swipe along the media edge does depends on the page in front:

| Page | A swipe right or left |
|---|---|
| YouTube | Skips forward or back by 10, 15 or 30 seconds. You pick the amount with **Video skip** in Settings > Trackpad |
| Facebook reels | The same, in steps of 10 seconds, so 15 becomes 10 |
| Other Facebook videos | Nothing. The message says "Can't skip here" |
| Spotify, Apple Music and YouTube Music | Next or previous song |
| Any other site | Presses the → or ← key once. The site decides how far that skips |

This works in Firefox, Safari, Chrome and Brave, and needs Accessibility. On sites other than YouTube, it also needs macOS 14.2 or newer, and the browser must be the only app playing sound. In all other cases, the swipe changes the song.

## What you need

- A Mac with macOS 13 (Ventura) or newer.
- A MacBook with a built-in trackpad. A Magic Trackpad may work, but it is not tested yet.
- To build it yourself: about 30 minutes the first time, most of it the Xcode download. The DMG needs only a few minutes.

## Install it

You can download the app, or build it yourself.

### Download it

1. [Download MacPadPlus.dmg](https://github.com/sabuz796/mac-pad-plus/releases/latest/download/MacPadPlus.dmg). It is also on the [latest release](https://github.com/sabuz796/mac-pad-plus/releases/latest) page.
2. Double-click the DMG. In the window that opens, drag **MacPadPlus** onto the **Applications** folder. Then eject the DMG.
3. Open it once. macOS blocks it the first time, because the app is not signed by Apple (that needs a paid Apple Developer account). Let it through with one of the two ways below.

**Way 1: System Settings (no Terminal)**

1. Open MacPad+ from Applications. macOS says it cannot check the app for malware. Click **Done** (not Move to Trash).
2. Open System Settings > **Privacy & Security** and scroll down to Security.
3. Next to "MacPadPlus was blocked", click **Open Anyway**, then enter your Mac password.
4. Open MacPad+ again and click **Open**.

On macOS 14 and older, you can also right-click MacPad+ in Applications, choose **Open**, then click **Open**.

**Way 2: Terminal (one line)**

Open Terminal (Command-Space, type `Terminal`, press Return), paste this line and press Return:

```bash
xattr -dr com.apple.quarantine /Applications/MacPadPlus.app
```

It removes the "downloaded from the internet" mark from MacPad+ only. Then open MacPad+ normally.

You do not need to turn off Gatekeeper for your whole Mac (`spctl --master-disable`). That would let every downloaded app run without a check, so it is not recommended.

### Build it yourself

You build the app on your own Mac. That sounds hard, but it is three copy-and-paste steps.

1. **Install Xcode.** Open the App Store, search for "Xcode" and click Get. It is a big download, so give it time. When it is done, open Xcode once. If it asks to install more parts, click Install. Then quit Xcode.
2. **Open Terminal.** Press Command-Space, type `Terminal` and press Return.
3. **Paste these three lines into Terminal**, one at a time. Press Return after each one and wait until it finishes.

   ```bash
   git clone https://github.com/sabuz796/mac-pad-plus.git
   ```

   ```bash
   cd mac-pad-plus
   ```

   ```bash
   ./Scripts/build.sh --install
   ```

The last line takes a few minutes. It builds MacPad+, puts it in your Applications folder and opens it.

You may see a line that starts with `warning: ad-hoc signed`. That is fine. It only matters when you build again (see [Update it](#update-it)).

## First start

A welcome window opens and walks you through setup.

1. **Give it Accessibility access.** Click **Open Accessibility Settings**. In the list under Privacy & Security > Accessibility, turn on the switch next to MacPad+. Your Mac may ask for your password. Then go back to the welcome window.
2. **Try it.** Slide along each edge. The window ticks off each one that works.

Why Accessibility? It lets MacPad+ notice when you type, so a resting palm does not change the volume. It also lets MacPad+ press keys for you, for example for Lock screen and Screenshot, and for the keyboard light when macOS has turned it off. The left and right edges work even without it.

When setup is done, look for the MacPad+ icon in the menu bar. Click it to see your levels, turn MacPad+ off and on, open **Settings…** or quit.

## Make it yours

Click the menu bar icon, then **Settings…**.

- **Trackpad:** click an edge on the trackpad picture to change it below the picture: Swap sides and Active area for the side edges, the keyboard light for the top and media and Video skip for the bottom, each with Swap top and bottom and its own Active area (Full edge, Middle 3/4 or Middle 1/2). Click a corner to pick its action. **Edge width** sets how wide the edges are.
- **Feedback:** how strong the tick feels, and where the level bar shows.
- **General:** **Launch at login**, and how often MacPad+ looks for updates.

The corner actions are Mute, Toggle mic, Next output, Mission Control, Show Desktop, Screen saver, Screenshot, Lock screen, Sleep Mac, Shortcut, Key combo and Open app. By default, the top-left corner sleeps the Mac, the top-right corner starts the screen saver, the bottom-right corner locks the screen, and the bottom-left corner does nothing. Edges are 9% wide and the active area is the full edge.

Hold Shift and Option while you slide to move in small steps.

## Something is not working

**Nothing happens when I slide.**
- Start the slide right at the very edge of the trackpad, with one finger.
- Wait a second after typing. MacPad+ ignores the trackpad for a moment after each key press.
- Click the menu bar icon and check that the switch at the top is on.
- In Settings > Trackpad, check that **Require a key** is off. When it is on, every gesture needs the key you picked held down.
- A side slide must start inside the active area. In Settings > Trackpad, drag the blue handle on a side rail up to the top for the whole edge.

**Lock screen or Screenshot do nothing, or the keyboard light stays off.**
These need Accessibility (the keyboard light only when macOS has turned it off). Open System Settings > Privacy & Security > Accessibility and check that MacPad+ is on. If it already looks on, select MacPad+, click the minus (−) button to remove it, then add it again with the plus (+) button.

**A swipe does not skip a video on a website.**
Click the video once, so the page gets the key press, and swipe again. If the message says "Forward" or "Back" but nothing moves, press → on your keyboard. If that does nothing either, the site does not use the arrow keys.

**A double-tap says "Nothing to play", but a video started.**
MacPad+ listens for sound for 1.5 seconds. A muted video, or one that loads slowly, looks like silence.

**Terminal says `xcode-select: error` or asks for developer tools.**
Open Xcode once and let it finish installing. If the error stays, paste this line into Terminal and enter your Mac password when asked:

```bash
sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
```

**My external monitor does not get brighter or darker.**
MacPad+ can only change the built-in screen for now.

## Update it

MacPad+ looks for a new version once a day and downloads it. A small window then asks you to relaunch. Click **Install and Relaunch**, or click **Later** to be asked again the next day. If you quit MacPad+ first, the update installs then. Updates come without the Gatekeeper block. You can change all this in Settings > General.

**Coming from 0.1.1 or older? Turn Accessibility on again, one last time.** Newer versions are signed in a way that lets macOS recognize the next update as the same app. The panel shows a setup card if access is missing. To fix it:

1. Open System Settings > Privacy & Security > **Accessibility**.
2. Select MacPad+ and remove it with the minus (−) button. Turning the switch off and on is not enough, because the old entry belongs to the old version.
3. Click the plus (+) button, choose MacPad+ in Applications, and turn its switch on.

Or paste this line into Terminal, then open MacPad+ and grant access again when it asks:

```bash
tccutil reset Accessibility app.macpad.plus
```

If you built the app yourself, you get the newest version by building again. Open Terminal and paste these lines one at a time:

```bash
cd mac-pad-plus
```

```bash
git pull
```

```bash
./Scripts/build.sh --install
```

After you build again, macOS forgets the Accessibility access. Remove MacPad+ from the Accessibility list with the minus (−) button, then add it again. To stop this from happening, see "Keep Accessibility across rebuilds" in [DEVELOPING.md](DEVELOPING.md).

## Remove it

1. In Settings > General, turn off **Launch at login**.
2. Click the menu bar icon, then **Quit MacPad+**.
3. Drag MacPad+ from your Applications folder to the Trash.
4. Optional: remove MacPad+ from System Settings > Privacy & Security > Accessibility. Your settings are in the folder `~/Library/Application Support/MacPadPlus`, and you can delete that too.

## Your privacy

- No account, no ads, no tracking.
- The only thing MacPad+ sends over the internet is the update check to GitHub. It sends nothing about you or your Mac. You can turn it off in Settings > General.
- When you swipe or double-tap the media edge with a browser in front, MacPad+ reads the title and address of that page to pick the right key. It does not save or send them.
- MacPad+ never looks at your screen. The Screenshot action opens the screenshot tool built into macOS, and MacPad+ never sees the picture.
- MacPad+ notices when you press a key, but not which key. The one exception is the key combo you record yourself for a Key combo corner.

## Why is it not in the App Store?

macOS does not let normal apps see where your fingers are on the trackpad. MacPad+ uses a hidden part of macOS (a "private framework") to read them, and the App Store does not allow that. A future macOS update could also break the app.

## Known limits

- The app is not signed by Apple (notarized). macOS blocks the first open (see [Download it](#download-it)).
- It can only change the brightness of the built-in screen, not of an external monitor.
- It reads one trackpad: the one with the larger surface. A Magic Trackpad is not tested.
- It cannot see typing in password fields, or in Terminal with Secure Keyboard Entry on. In those places, a resting palm can still change a level.
- Skipping on websites is tested in Firefox. Safari, Chrome and Brave use the same method but are not tested yet.
- While music plays in a background tab and another web page is in front, a swipe presses the arrow key on that page and does not change the song.
- Sleep Mac waits until your finger has been off the trackpad for 1.5 seconds. macOS may ask once whether MacPad+ may control "loginwindow". Click OK.
- Toggle mic leaves the mic as you set it when MacPad+ quits.
- Key combo needs Control, Option or Command, and does not accept Command-Q or Command-W.
- There are no per-app settings yet.

## For developers

Building, signing, tests, releases and how the code is laid out: see [DEVELOPING.md](DEVELOPING.md).

## License

MIT. See [LICENSE](LICENSE).
