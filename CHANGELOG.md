# Changelog

All notable changes to MacPad+ are listed here.

## [Unreleased]

### Added
- The menu panel shows a map of your trackpad. The side rails show the brightness and volume levels.
- The HUD can appear beside the edge you slide. Choose Bottom or Beside the edge in Settings > Feedback. Bottom is the default.
- The panel shows "Muted" when the Mac is muted.
- The Trackpad page in Settings starts with a Gestures list: left and right edge, top middle (keyboard light) and bottom middle (media), with what each does and the switches for the top and bottom ones.
- The trackpad map labels the top bar "Keyboard" and the bottom bar "Media". A bar that is off stays on the map, dimmed, with "Off".
- MacPad+ can update itself. It checks GitHub every 1, 7 or 30 days (7 by default), and downloads and installs updates by itself (you can turn this off). See Updates on the General page in Settings.
- Onboarding names all four gestures. "Try it now" also checks the keyboard light and the media strip.

### Changed
- One setup card replaces the two warning cards in the panel. It shows the two setup steps and one button for the step that is not done.
- The Edges and Corners pages in Settings are now one Trackpad page. Click an edge or a corner on the map to change it.
- The haptic Test button is next to Strength on the Feedback page.
- The panel no longer shows ⌘, and ⌘Q hints. The panel never takes key presses, so those keys went to the app in front.
- The onboarding "Try it now" page uses the same trackpad map. It marks each side edge once you slide it, and shows an error only when the trackpad cannot be read.

### Fixed
- With Swap sides on, the panel shows brightness on the right side.
- The panel reads the current levels each time it opens.
