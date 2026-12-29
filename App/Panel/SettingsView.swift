import EdgeKit
import SwiftUI

struct SettingsView: View {
    @ObservedObject var model: AppModel
    let goBack: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            header
            Form {
                edges
                sliding
                typing
                monitors
                media
                lyrics
                windows
                general
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)
            // Rows fade out below the header instead of being cut off.
            .mask {
                VStack(spacing: 0) {
                    LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: 14)
                    Color.black
                }
            }
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            Button(action: goBack) {
                Label("Back", systemImage: "chevron.left")
                    .labelStyle(.iconOnly)
                    .font(.system(size: 13, weight: .medium))
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(SurfaceButtonStyle(shape: Circle()))
            .keyboardShortcut("[")
            .help("Back")
            Text("Settings").font(.headline)
            Spacer()
            Text("Version \(Bundle.main.version)").font(.subheadline).foregroundStyle(Color.detail)
        }
        .padding([.horizontal, .top], PanelView.margin)
    }

    // MARK: - Groups

    private var edges: some View {
        Section("Edges") {
            toggle(
                "Swap left and right",
                model.settings.swapSides ? "Volume left, brightness right" : "Brightness left, volume right",
                $model.settings.swapSides
            )
            toggle(
                "Swap top and bottom",
                swapDetail,
                $model.settings.swapTopAndBottom
            )
            Picker(selection: $model.settings.activeArea) {
                Text("Whole edge").tag(Settings.ActiveArea.whole)
                Text("Bottom ¾").tag(Settings.ActiveArea.threeQuarters)
                Text("Bottom half").tag(Settings.ActiveArea.half)
                Text("Bottom quarter").tag(Settings.ActiveArea.quarter)
            } label: {
                Text("Active area")
                Text("Where a slide on the left or right may start").foregroundStyle(Color.detail)
            }
            toggle(
                "Slide with two fingers",
                model.settings.slidesWithTwoFingers ? "One finger still works for taps" : "One finger slides an edge",
                $model.settings.slidesWithTwoFingers
            )
            toggle("Only with Fn or ⌥", "Hold one of them to slide", $model.settings.requiresModifier)
        }
    }

    private var swapDetail: String {
        let isSplit = model.settings.usesMediaButtons && model.settings.splitsMedia
        return switch (model.settings.swapTopAndBottom, isSplit) {
        case (false, false): "Key light top, media bottom"
        case (true, false): "Media top, key light bottom"
        case (false, true): "Key light and media buttons top, media slide bottom"
        case (true, true): "Media slide top, key light and media buttons bottom"
        }
    }

    private var sliding: some View {
        Section("While Sliding") {
            toggle("Hold the pointer", "It stays in place and out of sight", $model.settings.holdsPointer)
            toggle("Fine control", "Hold ⇧⌥ for quarter steps", $model.settings.fineControl)
            toggle("Precise sliding", "Always use quarter steps", $model.settings.alwaysFine)
        }
    }

    private var typing: some View {
        Section("While Typing") {
            Picker(selection: $model.settings.typingPause) {
                Text("Off").tag(0.0)
                Text("½ second").tag(0.5)
                Text("1 second").tag(1.0)
                Text("2 seconds").tag(2.0)
                Text("5 seconds").tag(5.0)
            } label: {
                Text("Ignore touches")
                Text(
                    model.settings.typingPause > 0
                        ? "Edges, corners and swipes wait after each key"
                        : "Edges, corners and swipes work while you type"
                )
                .foregroundStyle(Color.detail)
            }
        }
    }

    private var monitors: some View {
        Section("Displays") {
            toggle(
                "External monitors",
                "Slides change the monitor the pointer is on (DDC/CI). macOS shows no indicator for most of them.",
                $model.settings.monitorBrightness
            )
        }
    }

    private var media: some View {
        Section("Media") {
            Picker(selection: $model.settings.mediaSlide) {
                Text("Seek").tag(EdgeConfig.MediaSlide.seek)
                Text("Change track").tag(EdgeConfig.MediaSlide.skip)
                Text("Off").tag(EdgeConfig.MediaSlide.off)
            } label: {
                Text("Slide")
                Text(slideDetail).foregroundStyle(Color.detail)
            }
            Picker(selection: $model.settings.mediaButtons) {
                Text("With track").tag(Settings.MediaButtons.withTrack)
                Text("Separate").tag(Settings.MediaButtons.separate)
                Text("Off").tag(Settings.MediaButtons.off)
            } label: {
                Text("Buttons")
                Text(buttonsDetail).foregroundStyle(Color.detail)
            }
            toggle(
                "Double-tap to play or pause",
                model.settings.usesMediaButtons ? "A stray tap in the middle does nothing" : "Buttons are off",
                $model.settings.doubleTapToPlay
            )
            .disabled(!model.settings.usesMediaButtons)
        }
    }

    private var lyrics: some View {
        Section("Lyrics") {
            toggle(
                "Show lyrics",
                "The words of the song, in the notch. To find them, GlassEdge sends the song’s name to lrclib.net.",
                $model.settings.showsLyrics,
                legend: [
                    ("Click", "All words"), ("Click a line", "Go to it"),
                    ("Push up", "Hide them"), ("Click the notch", "Show them again"),
                ]
            )
            if model.settings.showsLyrics {
                Picker(selection: $model.settings.brightLyrics) {
                    Text("Soft").tag(false)
                    Text("Bright").tag(true)
                } label: {
                    Text("Colors")
                    Text("The cover’s colors behind the line that is sung").foregroundStyle(Color.detail)
                }
                toggle(
                    "Move windows below", "They go down a little, so that nothing is hidden behind the words",
                    $model.settings.lyricsMakeRoom
                )
                toggle(
                    "On every display", "Displays without a notch show one line below the menu bar",
                    $model.settings.lyricsOnEveryDisplay
                )
            }
        }
    }

    private var slideDetail: String {
        let edge = model.settings.swapTopAndBottom ? "top edge" : "bottom edge"
        return switch model.settings.mediaSlide {
        case .seek: "Slide the \(edge) to move through a song or video"
        case .skip: "A short swipe on the \(edge) for the next or previous track"
        case .off: "Sliding the \(edge) does nothing"
        }
    }

    private var buttonsDetail: String {
        let isTop = model.settings.swapTopAndBottom != model.settings.splitsMedia
        return model.settings.usesMediaButtons
            ? "Tap the \(isTop ? "top edge" : "bottom edge") for previous, play and next"
            : "Taps do nothing"
    }

    private var windows: some View {
        Section("Windows") {
            toggle(
                "Swipe on a window", "With two fingers, while pointing at the top of a window",
                $model.settings.windowSwipes,
                legend: [("↑", "Fill the screen"), ("← →", "Half"), ("↖ ↗ ↙ ↘", "Quarter"), ("↓", "Back or minimize")]
            )
            toggle(
                "Swipe on the Dock", "With two fingers, while pointing at an app", $model.settings.dockSwipes,
                legend: [("↑", "Show its windows"), ("← →", "Next window"), ("↓", "Hide it")]
            )
            toggle(
                "Resize together", "Drag the border between two windows to resize both",
                $model.settings.linkedResizing
            )
            toggle(
                "Haptic feedback",
                model.settings.haptics == .off
                    ? "Haptics are off in the main view"
                    : "The trackpad taps when a window finds a place, or gets its old size back",
                Binding { model.settings.windowHaptics } set: { model.setWindowHaptics($0) }
            )
            .disabled(model.settings.haptics == .off)
            toggle(
                "Keyboard shortcuts", "With ⌃ and ⌥ held down", $model.settings.windowShortcuts,
                legend: [
                    ("↑ ↓ ← →", "Half"), ("U I J K", "Quarter"), ("D F G", "Third"), ("E T", "Two thirds"),
                    ("C", "Center"), ("↩", "Fill the screen"), ("⌫", "Back"),
                ]
            )
        }
    }

    private var general: some View {
        Section("General") {
            toggle("Magic Mouse", "Slide along its edges too", $model.settings.usesMagicMouse)
            Picker("Appearance", selection: $model.settings.appearance) {
                Text("Automatic").tag(Settings.Appearance.automatic)
                Text("Light").tag(Settings.Appearance.light)
                Text("Dark").tag(Settings.Appearance.dark)
            }
            Toggle("Open at login", isOn: Binding { model.opensAtLogin } set: { model.setOpensAtLogin($0) })
                .toggleStyle(.switch)
                .controlSize(.mini)
            toggle("Check for updates", "Asks GitHub once a day", $model.settings.checksForUpdates)
        }
    }

    // MARK: - Rows

    /// - Parameter legend: What each movement or key does, shown while the setting is on.
    @ViewBuilder private func toggle(
        _ title: String, _ detail: String, _ isOn: Binding<Bool>, legend: [(String, String)] = []
    ) -> some View {
        Toggle(isOn: isOn) {
            Text(title)
            Text(detail).foregroundStyle(Color.detail)
        }
        .toggleStyle(.switch)
        .controlSize(.mini)

        if isOn.wrappedValue, !legend.isEmpty {
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 4) {
                ForEach(legend, id: \.0) { sign, meaning in
                    GridRow {
                        Text(sign).frame(minWidth: 52, alignment: .leading)
                        Text(meaning).foregroundStyle(Color.detail)
                    }
                }
            }
            .font(.subheadline)
        }
    }
}

extension Bundle {
    var version: String { infoDictionary?["CFBundleShortVersionString"] as? String ?? "" }
}
