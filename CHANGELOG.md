# Changelog

All notable changes to MacPad+ are listed here.

## [Unreleased]

## [0.1.2] - 2026-12-25

### Added
- Update window: when a new version is ready, MacPad+ asks you to install it. Install and Relaunch finishes the update, and Later asks again the next day. The window opens in front of other apps without taking the keyboard. With Install updates automatically off, it says that a version is available and opens the update window for you. The version you have now decides this, so the window first appears for the version after 0.1.2.
- Skip on websites: a media swipe presses the → or ← key in the page in front, so it skips where the site uses those keys. The site decides how far, and the HUD says "Forward" or "Back". This needs Accessibility, macOS 14.2 or newer, and sound from that browser only. Spotify, Apple Music and YouTube Music in the browser still change song.
- Skip in Facebook reels: a media swipe follows your Video skip amount in steps of 10 seconds, so 15 becomes 10. Other Facebook videos still say "Can't skip here".

### Changed
- The keyboard light follows a slide along its edge: right to brighten, left to dim, from the current level. This replaces pulling down from the top edge (or up from the bottom one with Swap top and bottom on). An up or down move there no longer changes the light.
- Precise sliding, and holding Shift and Option for fine steps, now work for the keyboard light too.
- Releases are signed with one fixed certificate, so macOS can recognize each new version as the same app and keep its Accessibility access. After you update from 0.1.1 or older, turn Accessibility on one last time: remove MacPad+ from the list and add it again.
- Corner actions have colored icons, on the trackpad map and in the list you pick them from. A corner set to Open app shows that app's own icon on the map.
- A media double-tap in silence says "Playing" when sound starts, or "Nothing to play" when none starts within 1.5 seconds. Before, it said "Play/Pause" either way. A muted or slow video can still get "Nothing to play".
- MacPad+ looks for updates every day by default, not every 7 days. An interval you picked yourself stays.

### Fixed
- With Swap top and bottom on, the welcome guide names the right edges. Before, it always said top for the keyboard light and bottom for media, while its map showed them swapped.

## [0.1.1] - 2026-12-12

### Added
- Swap top and bottom: put media on the top edge and the keyboard light on the bottom, where you push up to brighten it and pull down to dim it. The top and the bottom edge each get an Active area too: Full edge, Middle 3/4 or Middle 1/2, centered, so the ends do nothing. The map moves its labels and draws the active part. Click the top or bottom bar on the map, or its Keyboard or Media name, to find both options right under the edge's own row.
- Drag the blue handle on a side rail of the Trackpad map to set the active area to any height. It snaps to the Full, 3/4, 1/2 and 1/4 presets. The map in the panel, in onboarding and in Settings shows the part that does nothing as a dashed outline.
- Video skip: pick how far a bottom swipe jumps in a YouTube video: 10 s (the default), 15 s or 30 s.
- Brightness, volume and the keyboard light move from their current level. At 50%, a slide up goes above 50% and a slide down goes below it, at the same speed wherever your finger lands on the edge.
- The Settings map stays clean: at rest it shows only the rails and the numbers. Point at it and thin outlines show each edge zone to scale, with dot handles and their values to drag the active area and the edge width.
- A side slide works along the whole edge. A finger that lands near a corner becomes a slide once it moves clearly up or down (about 4 mm); a tap there stays a corner tap, and a double-tap that drifts a little still fires. The map draws the rails between the corners and the corner buttons apart from them, and its hover outline covers the whole edge.
- The maps are live: while the panel, Settings or onboarding is open, the rails and numbers follow brightness and volume changes from keys and Control Center.
- Require a key: pick which key to hold, Fn or Option (the default), Fn, Option, Control, Command or Shift. It stays off by default.

### Changed
- Freeze pointer now also holds the pointer still while you swipe or tap the media edge, like it does for brightness, volume and the keyboard light.
- Settings > Trackpad shows the same setup card as the panel, above the map, while Accessibility is off or the trackpad cannot be read, with the button that fixes it.
- New defaults for a fresh install: top-left corner Sleep Mac, top-right Screen saver, bottom-right Lock screen, bottom-left none (it was top-right Mute only), and edge width 9% (it was 5%). Active area stays Full. Saved settings keep their values.
- Settings > Trackpad: click any edge on the map and its settings show right below it. While the pointer is on the map, it outlines the edge you picked; the outline goes when the pointer leaves. The separate Gestures list and Side edges section are gone. The Trackpad page is taller, so Behavior starts in view. A click on a side rail now selects it; only a drag on a handle changes the active area or edge width.
- Onboarding shows the live trackpad map: your real levels on the welcome page, and on the corners page you click a corner to pick its action, with the same list as Settings. The two-dot demo and the grey-squares picture are gone.
- On the Accessibility page of onboarding, only "Open Accessibility Settings" is blue; Continue is a plain button until access is on.
- Brightness, volume and keyboard light slides move in fine steps, so a slide glides instead of jumping 16 levels. The haptic ticks stay at 16.
- The HUD level bar fills part of a segment, so it follows your finger.
- A bottom swipe works only while something plays. Otherwise the HUD says "No media playing". Double-tap to play or pause still works anytime.

### Fixed
- With Require a key on, the next touch is no longer lost. If you let go of the key while a finger rested on an edge, the next gesture, such as the first tap of a corner double-tap, did nothing.
- After a media swipe or double-tap in a busy browser, the pointer no longer stays frozen for seconds. The pointer is released before MacPad+ asks the browser anything, and it waits at most 0.2 s for each answer.
- Sleep Mac and Screen saver corners show "Could not sleep" or "Could not start screen saver" when the command fails. Before, the HUD said it worked.
- Volume and mute on a sound output with no main volume control, such as some audio interfaces, now set every channel. Before, only the first two changed, so mute could leave channels 3 and up playing.
- A keyboard light slide without Accessibility no longer shows a level the light did not reach. When macOS turns the light off mid-slide, MacPad+ shows "Enable Accessibility" instead.
- A hand-edited settings.json can no longer set the edge width outside 3 to 15% or the HUD time outside 0.4 to 2 s. A width of 60% made almost every touch a brightness slide.
- A bottom double-tap plays or pauses the YouTube or Facebook video in the browser tab in front. Before, the browser could send it to another tab that played media earlier, so with YouTube and Facebook both open the wrong video paused, and a Facebook tap could seem to miss. When Spotify, Music or another app is playing, the double-tap pauses that app as before. Facebook is found by the page address (reels, Watch and video pages), not the tab title; on the feed with nothing playing, the double-tap says "Nothing to play here" instead of starting a video in another tab.
- A bottom swipe on a Facebook video or reel no longer shows "Next" or "Previous" when nothing changes. Facebook ignores the skip, so the swipe now shows "Can't skip here". Facebook is found by the page address, so a page that only mentions Facebook keeps Next and Previous. A music app playing behind the browser still gets Next and Previous. Needs macOS 14.2 or later; older macOS works as before.
- On the Settings map, both side rails now act the same: a click selects the edge, and a drag on a handle changes the active area or edge width. Before, the last-drawn handle caught clicks over the whole map, so one rail only selected and the other only dragged.
- After an update, the setup card and the auto-install setting say to remove MacPad+ from Accessibility and add it again. Turning the switch off and on is not enough.
- The Settings map comes first on the Trackpad page, fully in view. On hover it shows one line, "Area Full · Width 5%", that no longer runs into the readouts or corner buttons.
- A finger that only rests on the top edge, or just misses a top corner, no longer shows the keyboard HUD. The maps and the Try it checks light up only when a slide changes a level.
- The last onboarding page says "You're set" only when the trackpad reads and Accessibility is on. Otherwise it names the missing step with its button. Skip is gone from that page.
- Short HUD messages such as "Muted" use a narrower pill.
- "Top edge" and "Bottom edge" replace "Top middle" and "Bottom middle". README fixes: Swap sides, the keyboard light and Accessibility, the time to install.
- The Settings map's edges are no longer buttons that only drew a ring; only the corners open something. Hover outlines are near-square like the real zones, and their values read "Area 50%" and "Width 15%".
- In light mode, the yellow brightness rail has a thin edge, so the level shows without color.
- One name for the Accessibility button everywhere: "Open Accessibility Settings". The setup card says where to turn MacPad+ on, lists the same features as onboarding, and hides its steps when the trackpad itself fails. "Buzz on mute" is now "Firmer click on mute".
- HUD messages sit next to their icon. Screen saver has its own icon, no longer a second moon.
- HUD messages such as "Could not open Mission Control" or "Enable Accessibility" no longer cut off mid-word: the HUD grows with its text, and only a very long app name ends in "…".
- The keyboard light HUD shows its percent, like brightness and volume.
- The Settings map caption no longer says a click on an edge changes it. Corner buttons show their action when you point at them again.
- On a Mac with no keyboard light, its row says "Not available" in place of a dimmed switch. The panel's Typing guard row reads Off while MacPad+ is off.
- The map's hover outlines are easier to see, and the top and bottom strips no longer cross the side zones at wide edge widths.
- The keyboard light slide uses the backlight setter, so it moves at once and smoothly. It falls back to the illumination keys when macOS has turned the light off.
- The keyboard light no longer jumps to almost off on the first pull. Pull down from the top to brighten it and push back up to dim it. It no longer needs Accessibility unless macOS has turned the light off.
- Slides no longer lag or stick. A volume change takes about 15 ms, longer than a trackpad frame, so changes now run apart from the touch reading and only the newest one is written.
- The side rails on the map are drawn to scale: they cover the active area, so a spot on the trackpad is the same spot on the rail.

## [0.1.0] - 2026-12-11

### Added
- A DMG download: open it and drag MacPad+ onto Applications. The README's Download for Mac badge links straight to it.
- The menu panel shows a map of your trackpad. The side rails show the brightness and volume levels.
- The HUD can appear beside the edge you slide. Choose Bottom or Beside the edge in Settings > Feedback. Bottom is the default.
- The panel shows "Muted" when the Mac is muted.
- The Trackpad page in Settings starts with a Gestures list: left and right edge, top middle (keyboard light) and bottom middle (media), with what each does and the switches for the top and bottom ones.
- The trackpad map labels the top bar "Keyboard" and the bottom bar "Media". A bar that is off stays on the map, dimmed, with "Off".
- MacPad+ can update itself. It checks GitHub every 1, 7 or 30 days (7 by default), and downloads and installs updates by itself (you can turn this off). See Updates on the General page in Settings.
- Two new corner actions: Show Desktop, and Open app, which opens an app you choose.
- Onboarding names all four gestures. "Try it now" also checks the keyboard light and the media strip.

### Changed
- Releases are ad hoc signed, because there is no Apple Developer ID. The README explains how to open the app the first time past Gatekeeper, by System Settings or one Terminal line, and how to turn Accessibility on again after each update.
- Corners no longer offer Play/Pause, Next track or Previous track. The Media strip at the bottom does the same. A corner set to one of them now has no action.
- One setup card replaces the two warning cards in the panel. It shows the two setup steps and one button for the step that is not done.
- The Edges and Corners pages in Settings are now one Trackpad page. Click an edge or a corner on the map to change it.
- The "Sleeping" message now stays up for the "Hide after" time, like every other message. Before, it stayed at least 2 s.
- Clicking a corner on the Trackpad map opens a popover next to it. The popover lists every double-tap action with a checkmark on the current one. It also holds the Shortcut name, the Keys recorder and the Accessibility note.
- The haptic Test button is next to Strength on the Feedback page.
- The panel no longer shows ⌘, and ⌘Q hints. The panel never takes key presses, so those keys went to the app in front.
- The onboarding "Try it now" page uses the same trackpad map. It marks each side edge once you slide it, and shows an error only when the trackpad cannot be read.

### Fixed
- The Continue label on the welcome screen no longer drifts off its button.
- Onboarding names the current corner actions. It no longer mentions media keys.
- Toggle mic on a mic without a mute switch now restores your level after the app quits or the Mac restarts. Before, it came back at 50%.
- The Show Desktop message says "Desktop", because the same double-tap also brings the windows back.
- With Swap sides on, the panel shows brightness on the right side.
- The panel reads the current levels each time it opens.
- Toggle mic mutes every input channel. Before, a multi-input interface with no main mute switch kept channels 3 and up live while the HUD said "Mic muted". It now says "Could not toggle mic" if any channel does not mute.
- A key combo edited into settings.json can no longer send Command-Q or Command-W. The same rule as the recorder now applies when the keys are sent.

### Security
- The app no longer contains the folder path it was built in.
- Builds use the hardened runtime, so another app cannot load its code into MacPad+ and use its Accessibility permission.
- Updates use only the feed address in the app and accept only a feed signed with the update key.
