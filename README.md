# GlassEdge

Control your Mac from the edges of the trackpad. When you change the volume or brightness, macOS shows its own indicator. GlassEdge draws none of its own.

| Edge or corner | What it does |
| --- | --- |
| Slide the right edge | Volume |
| Slide the left edge | Brightness |
| Slide the top edge | Keyboard light |
| Swipe or tap the bottom edge | Previous or next track, play or pause |
| Double-tap a corner | An action you choose. The top right mutes the sound |

Each edge has its own on and off button in the panel. Edges can also take two fingers instead of one. Left and right can be swapped, and so can top and bottom, in **Settings › Edges**.

It also arranges windows with two-finger swipes, keyboard shortcuts (⌃⌥ and a key), and by resizing two neighbouring windows together. A window you drag away from its place gets its old size back. Click the menu bar icon to see and change everything.

## Install

Needs macOS 13 or later, and Xcode to build it.

1. Run `scripts/make-app.sh`.
2. Move `build/GlassEdge.app` to Applications and open it.
3. Click **Continue** and allow GlassEdge under **Privacy & Security › Accessibility**. It needs this to press the volume and brightness keys for you and to move windows.
4. Slide one finger up the right edge of the trackpad.

The app is signed for development only. To give it to other people, sign it with a Developer ID certificate and have Apple notarize it.

## Good to know

- macOS shows no indicator for most external monitors. GlassEdge still changes their brightness, over DDC/CI.
- Taps on a corner that has an action no longer click.
- GlassEdge uses private macOS frameworks to read the trackpad, so it can't be sold in the Mac App Store, and a macOS update can break parts of it.

## Code

- `EdgeKit/` finds the gestures and works out window positions. Run its tests with `cd EdgeKit && swift test`.
- `App/Input/` reads touches, `App/Controls/` presses keys and controls media, `App/Windows/` moves windows, and `App/Panel/` is the interface.
