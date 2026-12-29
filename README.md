# GlassEdge

Control your Mac from the edges of the trackpad.

**Website:** [glassedge.plyxs.in](https://glassedge.plyxs.in) · **Download:** [GlassEdge.dmg](https://github.com/yash5775/GlassEdge/releases/latest/download/GlassEdge.dmg)

[![Control your Mac from the edge: a trackpad with thin lines along its edges, and the GlassEdge icon](marketing/readme/01-control.webp)](marketing/screenshots/light/GlassEdge-01.png)

## The film

<a href="https://glassedge.plyxs.in/#film"><picture><source media="(prefers-reduced-motion: reduce)" srcset="marketing/readme/film-still.webp"><img src="marketing/readme/film.webp" width="100%" alt="Short parts of the film: a finger slides up the right edge of the trackpad for volume, windows move into halves and quarters, and an app in the Dock shows its windows"></picture></a>

[Watch the whole film](https://glassedge.plyxs.in/#film) (1 minute, with sound).

## Edges and corners

| Edge or corner | What it does |
| --- | --- |
| Slide the right edge | Volume |
| Slide the left edge | Brightness |
| Slide the top edge | Keyboard light |
| Slide the bottom edge | Move through a song or video |
| Tap the bottom edge | Previous track, play or pause, next track |
| Double-tap a corner | An action you choose. The top right mutes the sound |

When you change the volume or brightness, macOS shows its own indicator. When you slide through a song or video, GlassEdge shows the time where it will go on. A video moves along with your finger. A song plays on, and jumps when you lift it.

Each edge has its own on and off button in the panel. For media, the slide and the taps can be on different edges, or be switched off separately, in **Settings › Media**. Edges can also take two fingers instead of one. Left and right can be swapped, and so can top and bottom, in **Settings › Edges**.

<p><a href="marketing/screenshots/light/GlassEdge-02.png"><img src="marketing/readme/02-volume.webp" width="50%" alt="Volume on the right: a slider on the right edge of the trackpad, and the panel at 64% volume"></a><a href="marketing/screenshots/light/GlassEdge-03.png"><img src="marketing/readme/03-brightness.webp" width="50%" alt="Brightness on the left: a MacBook with a slider on the left edge of its trackpad"></a></p>

<p><a href="marketing/screenshots/light/GlassEdge-04.png"><img src="marketing/readme/04-keyboard-light.webp" width="50%" alt="Keyboard light up top: the slider for the keyboard light at 50%"></a><a href="marketing/screenshots/light/GlassEdge-05.png"><img src="marketing/readme/05-skip-songs.webp" width="50%" alt="Skip songs from the bottom: a song, a record, and buttons for back, pause and next"></a></p>

[![Double-tap a corner: a tap in the top right mutes the sound, and each corner has its own action](marketing/readme/06-corners.webp)](marketing/screenshots/light/GlassEdge-06.png)

## Lyrics

Switch on **Settings › Lyrics**, play a song, and its words appear in the notch, like in Apple Music: the line that is sung now, lit up word by word, and the next one below it. When nobody sings, it closes, and only the cover and the sound bars stay beside the camera.

- Click the notch to see all words. Scroll to look around, and click a line to go to that part of the song.
- To hide the words, push them up into the notch: with two fingers, or with the pointer. Or point at them, and click the small handle at the bottom. They stay away for the next songs too, and the cover and the sound bars stay beside the camera. Click the notch to get the words back.
- Nothing is hidden behind the words: windows go down a little while a song has some, and get their old size back afterwards. You can switch that off.
- It stays at the camera while you swipe between spaces, and hides on apps that fill the screen.
- It works with Music, Spotify, music videos in a browser, and an iPhone that plays over AirPlay.
- On a display without a notch, one line floats below the menu bar. If you've hidden it, rest the pointer where it was, and click what appears.
- Choose the size in **Settings › Lyrics**: small, one line, two lines, or large. The small one is only as wide as the cover and the sound bars need. You see a picture of each.
- The colors behind the words come from the cover, and move slowly. They can be dark, soft or bright. You can also show the lyrics on every display.

The words come from [LRCLIB](https://lrclib.net), a free collection that people write together. GlassEdge sends it the name of the song and who sings it, nothing else, and only while lyrics are switched on.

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

[![Swipe windows into place: two fingers swipe right, and a window moves to the right half of the screen](marketing/readme/07-windows.webp)](marketing/screenshots/light/GlassEdge-07.png)

<p><a href="marketing/screenshots/light/GlassEdge-08.png"><img src="marketing/readme/08-resize.webp" width="50%" alt="Resize two together: two windows side by side with one handle between them"></a><a href="marketing/screenshots/light/GlassEdge-09.png"><img src="marketing/readme/09-dock.webp" width="50%" alt="Swipe apps in the Dock: two fingers swipe up on Safari, and its three windows appear"></a></p>

## Settings

Click the menu bar icon to see and change everything.

[![Every edge, your way: switches to swap the edges, and the panel with a button for each edge](marketing/readme/10-settings.webp)](marketing/screenshots/light/GlassEdge-10.png)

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

- The play button pauses what plays. When nothing plays, it starts the video in front of you. When there is none, like on the desktop, it goes on with what you used last, on the Mac or on a connected iPhone.
- Apps can only control the player that macOS calls active. An iPhone that is connected over AirPlay stays the active one, even when it's paused. For YouTube in Safari, GlassEdge then presses the buttons on the page. The page has to be the tab you see. For other apps, like Music, it uses the play item in their menu. A slide moves the time bar of the app instead, or the one on YouTube's page, in steps of 5 seconds. When there is nothing to press or move, GlassEdge says why and changes nothing.
- Safari only lets some YouTube videos be moved while they're paused. GlassEdge pauses those while you slide, and plays them again when you lift your finger.
- LRCLIB doesn't have every song. For many of them it knows when each word is sung. For the others it only knows when each line starts, and GlassEdge works out the words from their length.
- The words, the cover and the sound bars can cover menus and menu bar icons right next to the notch while a song plays.
- macOS shows no indicator for most external monitors. GlassEdge still changes their brightness, over DDC/CI.
- Taps on a corner that has an action no longer click.
- While you type, the edges, corners and swipes do nothing, so your palm can't change anything. They wait until one second after the last key. You can change that in **Settings › While Typing**.
- GlassEdge uses private macOS frameworks to read the trackpad, so it can't be sold in the Mac App Store, and a macOS update can break parts of it.

## Code

- `EdgeKit/` finds the gestures and works out window positions. Run its tests with `cd EdgeKit && swift test`.
- `App/Input/` reads touches, `App/Controls/` presses keys and controls media, `App/Windows/` moves windows, `App/Lyrics/` finds and shows lyrics, and `App/Panel/` is the interface.
- `website/` is the Next.js project behind [glassedge.plyxs.in](https://glassedge.plyxs.in). See it on your Mac with `cd website && npm install && npm run dev`.
