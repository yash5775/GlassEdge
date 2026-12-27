import AppKit
import EdgeKit
import SwiftUI

/// Shows where a song or video will go on while a finger slides along the media edge, and its speed after a
/// change. macOS has its own indicators for volume and brightness, but none for this.
final class SeekDisplay {
    private static let size = CGSize(width: 340, height: 72)
    fileprivate static let cornerRadius: CGFloat = 22
    /// From the bottom of the screen, above where players have their own controls.
    private static let distance: CGFloat = 96

    private let model = SeekModel()
    private var panel: NSPanel?
    private var isShown = false
    private var hiding: Task<Void, Never>?

    func show(_ scrub: Scrub, target: Double, in player: MediaPlayer) {
        model.show(scrub, target: target, in: player)
        open()
    }

    /// macOS only lets apps control the player it calls active. When that is another one, this says how to
    /// change it.
    func explain(that active: MediaPlayer, keepsControlsFrom player: MediaPlayer, isPlaying: Bool) {
        let video = player.running?.localizedName.map { "in \($0)" } ?? "the video"
        model.show(
            SeekModel.Note(
                title: "\(active.running?.localizedName ?? "Another app") has the controls",
                detail: isPlaying ? "To switch, pause and play \(video)." : "To switch, play \(video)."
            ), in: player)
        open()
    }

    func show(speed: Double, in player: MediaPlayer) {
        model.show(SeekModel.Note(title: speed == 1 ? "Normal speed" : "Speed \(speed.formatted())×"), in: player)
        open()
    }

    /// - Parameter isBusy: The player couldn't be asked right now.
    func explainMissingSpeed(in player: MediaPlayer, isBusy: Bool = false) {
        let detail = if isBusy {
            "Try again in a moment."
        } else if player.isBrowser {
            "YouTube needs the GlassEdge extension."
        } else {
            "\(player.running?.localizedName ?? "This app") doesn't offer it."
        }
        model.show(SeekModel.Note(title: "The speed didn't change", detail: detail), in: player)
        open()
    }

    private func open() {
        hiding?.cancel()
        hiding = nil
        let panel = panel ?? makePanel()
        self.panel = panel
        guard !isShown else { return }
        isShown = true

        if !panel.isVisible {
            guard let area = Display.underPointer?.area else { return }
            panel.setFrame(
                Display.flip(CGRect(
                    x: (area.midX - Self.size.width / 2).rounded(), y: area.maxY - Self.distance - Self.size.height,
                    width: Self.size.width, height: Self.size.height
                )), display: true)
            panel.alphaValue = 0
            panel.orderFrontRegardless()
        }
        fade(panel, to: 1, during: 0.14)
    }

    /// Stays for a moment, so it can still be read after the finger is lifted.
    func hide() {
        guard isShown, let panel else { return }
        hiding?.cancel()
        hiding = Task {
            let time: UInt64 = model.note?.detail == nil ? 700_000_000 : 3_000_000_000
            guard (try? await Task.sleep(nanoseconds: time)) != nil else { return }
            isShown = false
            fade(panel, to: 0, during: 0.2)
            guard (try? await Task.sleep(nanoseconds: 220_000_000)) != nil else { return }
            panel.orderOut(nil)
        }
    }

    private func fade(_ panel: NSPanel, to alpha: CGFloat, during duration: TimeInterval) {
        NSAnimationContext.runAnimationGroup { context in
            context.duration = duration
            context.timingFunction = CAMediaTimingFunction(controlPoints: 0.23, 1, 0.32, 1)
            panel.animator().alphaValue = alpha
        }
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: CGRect(origin: .zero, size: Self.size), styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: false
        )
        // Above videos that fill the screen.
        panel.level = .popUpMenu
        // Always dark, like the controls in video players. Light glass gets lost over a moving picture.
        panel.appearance = NSAppearance(named: .darkAqua)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.contentView = Backdrop.make(
            cornerRadius: Self.cornerRadius, content: NSHostingView(rootView: SeekView(model: model))
        )
        return panel
    }
}

extension MediaPlayer {
    /// Whether it plays on a website.
    var isBrowser: Bool {
        guard !isSafari, let website = URL(string: "https://www.youtube.com") else { return true }
        return NSWorkspace.shared.urlsForApplications(toOpen: website).contains {
            Bundle(url: $0)?.bundleIdentifier.map(belongs) ?? false
        }
    }

    /// The app people see.
    fileprivate var running: NSRunningApplication? {
        NSRunningApplication.runningApplications(withBundleIdentifier: app ?? bundle).first
    }
}

private final class SeekModel: ObservableObject {
    struct Note {
        let title: String
        var detail: String?
    }

    @Published private(set) var note: Note?
    @Published private(set) var scrub = Scrub(start: 0, duration: 1)
    @Published private(set) var target = 0.0
    @Published private(set) var icon: NSImage?
    private var player: MediaPlayer?

    func show(_ scrub: Scrub, target: Double, in player: MediaPlayer) {
        if note != nil { note = nil }
        if scrub != self.scrub { self.scrub = scrub }
        if target != self.target { self.target = target }
        show(player)
    }

    func show(_ note: Note, in player: MediaPlayer) {
        self.note = note
        show(player)
    }

    private func show(_ player: MediaPlayer) {
        guard player != self.player else { return }
        self.player = player
        icon = player.running?.icon
    }
}

private struct SeekView: View {
    /// Keeps white text readable at 4.5:1 or better, even over a white page.
    private static let dimming = Color.black.opacity(0.45)
    private static let detail = Color.white.opacity(0.8)

    @ObservedObject var model: SeekModel

    var body: some View {
        HStack(spacing: 12) {
            if let icon = model.icon {
                Image(nsImage: icon)
                    .resizable()
                    .frame(width: 36, height: 36)
                    .accessibilityHidden(true)
            }
            if let note = model.note { text(of: note) } else { times }
        }
        .padding(.horizontal, 18)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(.white)
        .background(Self.dimming, in: RoundedRectangle(cornerRadius: SeekDisplay.cornerRadius, style: .continuous))
    }

    private func text(of note: SeekModel.Note) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(note.title)
                .font(.system(size: 15, weight: .semibold))
            if let detail = note.detail {
                Text(detail)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Self.detail)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var times: some View {
        VStack(spacing: 7) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(Clock.text(model.target))
                    .font(.system(size: 24, weight: .semibold))
                if Int(model.target) != Int(model.scrub.start) {
                    Text(Clock.change(from: model.scrub.start, to: model.target))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Self.detail)
                }
                Spacer(minLength: 0)
                Text(Clock.text(model.scrub.duration))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Self.detail)
            }
            .monospacedDigit()
            .lineLimit(1)
            SeekBar(start: model.scrub.start / model.scrub.duration, target: model.target / model.scrub.duration)
                .frame(height: 12)
        }
    }
}

/// The whole track. The filled part ends where it will go on, and the small line is where it was.
private struct SeekBar: View {
    let start: Double
    let target: Double

    var body: some View {
        Canvas { context, size in
            let bar = CGRect(x: 0, y: size.height / 2 - 3, width: size.width, height: 6)
            let shape = Path(roundedRect: bar, cornerRadius: 3, style: .continuous)
            context.fill(shape, with: .color(.white.opacity(0.25)))
            var filled = context
            filled.clip(to: shape)
            filled.fill(Path(CGRect(x: 0, y: bar.minY, width: size.width * target, height: 6)), with: .color(.white))
            let mark = CGRect(x: min(max(size.width * start - 1, 0), size.width - 2), y: 0, width: 2, height: size.height)
            context.fill(Path(roundedRect: mark, cornerRadius: 1), with: .color(.white.opacity(0.8)))
        }
    }
}
