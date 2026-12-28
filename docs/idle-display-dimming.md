# Dim displays when idle

The Displays section of Energy settings has a switch and a delay from 1 to
120 minutes, defaulting to 10 minutes. The setting uses the existing settings
storage, backup, and search systems. Its strings follow the app's string-table
approach, with English as the fallback for untranslated languages.

When enabled, the app waits for observed physical input before starting its
idle interval. At the deadline, BrightnessService adds a temporary black layer
at 80% opacity on each screen. This dims the picture; **it does not lower the
monitor backlights or promise power savings**. It leaves DDC levels, hardware
brightness, existing software gamma dimming, automatic brightness, and
LidDisplayDimmer's closed-lid brightness ownership alone.

The first physical keyboard, mouse, trackpad movement, or scroll event removes
the layer on the main run loop. There is no timer wait to restore. Quartz events
from a user process are ignored, including Keep Awake's HID-state mouse jiggle
and Perk's posted keyboard events. Neither program's input or power assertions
are changed. This is an event-source distinction, not an authenticity guarantee
against software deliberately impersonating a physical input device.

## Restoration and failure handling

The overlay is process-owned, reusing the app's display math and overlay Space
mechanism. It disappears with the process even if normal quit cleanup never
runs. No hardware value or persistent idle-dimming recovery record is needed;
the next launch starts bright. Removing the layer reveals each display's exact
underlying brightness, including legitimate automatic or manual changes made
while the layer existed.

Quit, disabling the setting, sleep, wake, display changes, lock notifications,
session changes, and preference changes reset the interval and restore any
active layer. Lost or disabled input monitoring restores rather than risking a
screen that cannot respond. Secure input inhibits dimming. Permission checks do
not prompt automatically, and a status message explains when input monitoring
has not observed physical input.

The overlay ignores mouse events and cannot activate. It uses the existing
NotchOverlaySpace helper, with all-Spaces/full-screen-auxiliary window flags as
a fallback. These are implementation properties; an unlocked desktop is still
needed to verify actual input delivery and display coverage on a given macOS
release.

## Calls, video, and capture limits

Camera status is read without starting capture or requesting camera access.
Any camera in use by another app, or this app's running camera preview,
inhibits dimming. Audio-only calls are not detected.

Full screen video inhibition is deliberately limited: an on-screen normal-level
window must fill a display, and its owning process must hold an active
display-sleep assertion explicitly named for video playback, AVPlayer, or
WebKit media playback. Perk and macArmyKnife are excluded. This is not universal
playback detection: child-process assertions, players with different assertion
names, and video without those assertions may not be recognized. A full screen
browser's media assertion can also conservatively inhibit dimming for audio.

The legacy `NSWindow.sharingType = .none` flag is set, but modern
ScreenCaptureKit can still capture the overlay. **Do not rely on the dim layer
staying out of screenshots, recordings, or screen sharing.** Physical input used
to start a capture normally restores the picture; an unattended capture can
include the dim layer. See Apple's documentation for
[NSWindow.SharingType.none](https://developer.apple.com/documentation/appkit/nswindow/sharingtype-swift.enum/none).

## Validation

`./build.sh --test-suite=idle-display-dimming` runs 51 fake-based checks against
the production controller: the ten-minute boundary, custom delay, generated
input, immediate restore, repeated callbacks, each restore condition, failed
overlay creation, monitoring failure, media inhibition, and assertion filtering.
No physical display is touched by this suite.

`./build.sh --test` runs the full existing suite, including settings, display
restoration, and software dimming contracts. `./build.sh --mak` assembles the
signed app without installing it. Never add the install option for validation.

`Tests/Manual/IdleDisplayOverlayProbe.swift` is an explicitly manual spare-Mac
probe. Compile it with the production IdleDisplayOverlay and NotchOverlaySpace
files and the production BrightnessSupport.softwareDimFactor method. It checks
focus/input delivery, a native full screen transition, capture pixels, and
removal. It must not run on an active user's desktop; it refuses a locked
desktop. Its exit-with-overlay option exits without a restore call so a separate
observer can check process-death cleanup.

The December 27 check on the paired MacBook Air reached a locked loginwindow.
An initial fixture created one nonactivating, click-through panel and removed
it, but got black capture frames, no delivered input, and no full screen
transition. Those are **inconclusive**, not passing visual tests. Its lock was
left unchanged. No visual test was performed on Anthony's three active displays.
