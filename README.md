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
| Double-tap a corner | An action you choose. The top right mutes the sound |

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

Needs macOS 13 or later.

1. [Download GlassEdge](https://github.com/yash5775/GlassEdge/releases/latest/download/GlassEdge.dmg), open the file and drag GlassEdge into Applications.
2. Open it from Applications. macOS asks once if you are sure. Click **Open**.
3. Let GlassEdge control your Mac. It needs this to press the volume and brightness keys for you and to move windows.
   - **macOS 27.3 or later:** In **System Settings › Privacy & Security › System & App Protection Override**, click **+**, choose GlassEdge, then click **Override System Protections**. **Choose Apps** isn't enough.
   - **Older macOS:** Click **Continue** in GlassEdge and switch it on under **Privacy & Security › Accessibility**.
4. Slide one finger up the right edge of the trackpad.

To build it yourself, run `scripts/make-app.sh` with Xcode installed and move `build/GlassEdge.app` to Applications. That copy is signed for your own Mac only. The download is signed with a Developer ID and notarized by Apple.

## Updates

Once a day GlassEdge asks GitHub if there is a newer version. If there is, an **Update** button appears next to the settings button in the panel. You can switch this off in **Settings › General › Check for updates**.

To publish a new version:

1. Raise **Version** and **Build** in Xcode, under the GlassEdge target's **General** tab.
2. Choose **Product › Archive**, then **Distribute App › Direct Distribution**, and wait until Xcode says "Ready to distribute".
3. Run `scripts/release.sh "What is new in this version"`. It needs [uv](https://docs.astral.sh/uv/) and the [GitHub CLI](https://cli.github.com).

## Good to know

- Apps can only control the player that macOS calls active. If a paused video has the controls while another one plays, GlassEdge says so and moves neither.
- Safari only lets some YouTube videos be moved while they're paused. GlassEdge pauses those while you slide, and plays them again when you lift your finger.
- macOS shows no indicator for most external monitors. GlassEdge still changes their brightness, over DDC/CI.
- Taps on a corner that has an action no longer click.
- GlassEdge uses private macOS frameworks to read the trackpad, so it can't be sold in the Mac App Store, and a macOS update can break parts of it.

## Code

- `EdgeKit/` finds the gestures and works out window positions. Run its tests with `cd EdgeKit && swift test`.
- `App/Input/` reads touches, `App/Controls/` presses keys and controls media, `App/Windows/` moves windows, and `App/Panel/` is the interface.
- `website/` is the Next.js project behind [glassedge.plyxs.in](https://glassedge.plyxs.in). See it on your Mac with `cd website && npm install && npm run dev`.
