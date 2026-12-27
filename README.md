# GlassEdge

Control your Mac from the edges of the trackpad.

**Website:** [glassedge.plyxs.in](https://glassedge.plyxs.in)

![Two pictures: the trackpad with a slider on its right edge, and the GlassEdge panel showing the volume](marketing/readme/volume.jpg)

## Edges and corners

| Edge or corner | What it does |
| --- | --- |
| Slide the right edge | Volume |
| Slide the left edge | Brightness |
| Slide the top edge | Keyboard light |
| Slide the bottom edge | Move through a song or video |
| Tap the bottom edge | Previous track, play or pause, next track |
| Double-tap a corner | An action you choose, like Mission Control or a faster video. The top right mutes the sound |

When you change the volume or brightness, macOS shows its own indicator. When you slide through a song or video, GlassEdge shows the time where it will go on.

Each edge has its own on and off button in the panel. Edges can also take two fingers instead of one. Left and right can be swapped, and so can top and bottom, in **Settings › Edges**.

![Two pictures: a MacBook with a slider on the left edge of its trackpad, and the keyboard light slider](marketing/readme/brightness.jpg)

![Two pictures: a song with buttons to skip, and the actions for the four corners](marketing/readme/media.jpg)

## Windows and the Dock

Point at the top of a window, or at an app in the Dock, and swipe with two fingers.

| Swipe | On a window | On an app in the Dock |
| --- | --- | --- |
| Up | Fills the screen | Shows its windows |
| Left or right | Half of the screen | Next window |
| To a corner | A quarter of the screen | |
| Down | Goes back, or to the Dock | Hides the app |

- Drag a window away from its place, and it gets its old size back.
- Drag the border between two windows to resize both.
- The trackpad taps when a window finds a place. You can switch that off in **Settings › Windows**.
- Keyboard shortcuts with ⌃⌥ and a key do the same, and thirds too. Switch them on in **Settings › Windows**.

![Two pictures: a window that moves to the right half of the screen, and two windows resized together](marketing/readme/windows.jpg)

![Two pictures: an app in the Dock with its windows, and the panel with the settings for the edges](marketing/readme/dock.jpg)

Click the menu bar icon to see and change everything.

## Install

Needs macOS 13 or later, and Xcode to build it.

1. Run `scripts/make-app.sh`.
2. Move `build/GlassEdge.app` to Applications and open it.
3. Click **Continue** and allow GlassEdge under **Privacy & Security › Accessibility**. It needs this to press the volume and brightness keys for you and to move windows.
4. Slide one finger up the right edge of the trackpad.

The app is signed for development only. To give it to other people, sign it with a Developer ID certificate and have Apple notarize it.

### YouTube: ads and speed

With the small browser extension that comes with the app, the bottom edge also moves through ads, and a corner can play ads and videos at 2×, 4×, 8× or 16×. Double-tap the corner again for normal speed. After a faster ad, the video starts at normal speed.

- **Safari 18 or later:** open **Safari › Settings › Extensions**, turn on **GlassEdge**, and always allow it on youtube.com. If you added YouTube to your Dock, do the same in the settings of that app.
- **Chrome:** open `chrome://extensions`, turn on **Developer mode**, click **Load unpacked** and choose the `Extension/Resources` folder.

Reload YouTube afterwards. Some other apps can change their speed without the extension. YouTube's terms don't allow skipping ads, and a change on their side can stop this from working.

## Good to know

- Apps can only control the player that macOS calls active. If a paused video has the controls while another one plays, GlassEdge says so and moves neither.
- Safari only lets some YouTube videos be moved while they're paused. GlassEdge pauses those while you slide, and plays them again when you lift your finger.
- macOS shows no indicator for most external monitors. GlassEdge still changes their brightness, over DDC/CI.
- Taps on a corner that has an action no longer click.
- GlassEdge uses private macOS frameworks to read the trackpad, so it can't be sold in the Mac App Store, and a macOS update can break parts of it.

## Code

- `EdgeKit/` finds the gestures and works out window positions. Run its tests with `cd EdgeKit && swift test`.
- `App/Input/` reads touches, `App/Controls/` presses keys and controls media, `App/Windows/` moves windows, and `App/Panel/` is the interface.
- `Extension/` is the browser extension for YouTube.
