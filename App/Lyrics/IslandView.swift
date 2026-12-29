import AppKit
import EdgeKit

/// Everything the island shows about a song.
struct LyricsScene: Equatable {
    var song: Song
    var cover: Cover?
    var lyrics: Lyrics?
    var clock = SongClock()
    /// Whether the cover's colors are behind the words.
    var hasColors = true
}

/// The words that are sung, below the camera, and all of them after a click. While nobody sings, it's just the
/// notch: the menu bar shows what is playing already.
///
/// Everything in it moves by itself once it's set up. The app only does something when a line ends.
final class IslandView: NSView {
    /// Lyrics, and when which of its lines is shown.
    private struct Track {
        let lyrics: Lyrics
        let turns: [Lyrics.Turn]

        init(_ lyrics: Lyrics) {
            self.lyrics = lyrics
            turns = lyrics.turns
        }
    }

    static let width: CGFloat = 560

    /// Called with the start of a line that was clicked.
    var onSeek: ((Double) -> Void)?

    private let look: IslandLook
    private var scene: LyricsScene?
    private var stage = IslandLook.Stage.hidden
    private var isPointedAt = false
    private var isPageOpen = false
    private var isCalm = false
    private var turning: Task<Void, Never>?
    private var closing: Task<Void, Never>?

    /// Long lines are broken here, so that they fit below the notch.
    private var rowTrack: Track?
    private var rows: [Int: LyricLine] = [:]
    private var pageTrack: Track?
    private var pageLayouts: [LyricLayout] = []
    private var pageTops: [CGFloat] = []
    private var pageLines: [Int: LyricLine] = [:]
    /// The line at the top of the page.
    private var focus = 0
    /// How far someone has scrolled away from it. The page goes back by itself.
    private var scroll: CGFloat?
    private var returning: Task<Void, Never>?

    private let body = CALayer()
    private let outline = CAShapeLayer()
    private let colors = CALayer()
    private let shade = CAGradientLayer()
    private let cover = CALayer()
    private let bars = CALayer()
    private let rowBox = CALayer()
    private let page = CALayer()
    private let pageBox = CALayer()
    private let title = CATextLayer()
    private let artist = CATextLayer()

    init(notch: CGSize?, scale: CGFloat) {
        look = IslandLook(notch: notch, scale: scale)
        super.init(frame: CGRect(x: 0, y: 0, width: Self.width, height: look.height))
        let root = CALayer()
        root.isGeometryFlipped = true
        layer = root
        wantsLayer = true
        CATransaction.withoutActions { build(in: root) }
        setAccessibilityElement(true)
        setAccessibilityRole(.staticText)
        setAccessibilityLabel("Lyrics")
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    // MARK: - What to show

    /// - Parameter scene: `nil` hides the island.
    func show(_ new: LyricsScene?) {
        let old = scene
        guard new != old else { return }
        scene = new
        guard let new else {
            isPageOpen = false
            turning?.cancel()
            return update()
        }
        isCalm = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if new.song != old?.song {
            title.string = new.song.title
            artist.string = new.song.artist
            isPageOpen = false
        }
        if new.cover != old?.cover, let picture = new.cover { show(picture, isFirst: old?.cover == nil) }
        if new.lyrics != old?.lyrics {
            clearLines()
            rowTrack = new.lyrics.map { lyrics in
                Track(lyrics.broken { [look] in look.rowStyle.width(of: $0) > look.rowRoom })
            }
            pageTrack = new.lyrics.map(Track.init)
            pageLayouts = []
            if new.lyrics == nil { isPageOpen = false }
        }
        if new.clock != old?.clock { (Array(rows.values) + pageLines.values).forEach { $0.follow(new.clock) } }
        update()
    }

    /// Shows the line that is sung now, and comes back when the next one starts.
    private func update() {
        turning?.cancel()
        let position = scene?.clock.now ?? 0
        let track = isPageOpen ? pageTrack : rowTrack
        let current = track?.turns.last { $0.time <= position }?.line
        let isPlaying = scene.map { $0.clock.rate > 0 } ?? false

        let next: IslandLook.Stage = scene == nil ? .hidden : isPageOpen ? .page : isPlaying && current != nil ? .words : .hidden
        let wasOnStage = stage == next
        if next == .words, let current { showRow(current, isMoving: wasOnStage) }
        if next == .page { showPage(at: position, current, isMoving: wasOnStage) }
        go(to: next)
        setAccessibilityValue(current.flatMap { track?.lyrics.lines[$0].text } ?? scene?.song.title)

        guard let clock = scene?.clock, clock.rate > 0, let turn = track?.turns.first(where: { $0.time > position }) else { return }
        turning = Task { [weak self] in
            try? await Task.sleep(for: .seconds((turn.time - position) / clock.rate + 0.005))
            if !Task.isCancelled { self?.update() }
        }
    }

    // MARK: - Stages

    private func go(to next: IslandLook.Stage) {
        let old = stage
        stage = next
        if next == .hidden { isPointedAt = false }
        let place = look.place(for: next, isSwollen: isPointedAt && next == .words)
        let move: Motion = isCalm ? .none
            : next != .hidden ? .spring(response: 0.42, damping: 0.8) : .spring(response: 0.38, damping: 1)
        outline.set("path", to: place.shape.path(from: CGPoint(x: Self.width / 2, y: 0)), move)
        body.set("opacity", to: Float(next == .hidden && !look.hasNotch ? 0 : 1), .ease(0.2))
        for (layer, spot) in [(cover, place.cover), (bars, place.bars)] {
            layer.set("position", to: NSValue(point: spot.origin), move)
            layer.set("transform.scale", to: spot.scale, move)
            layer.set("opacity", to: Float(next == .hidden ? 0 : 1), .ease(0.2))
        }

        let hasColors = scene?.hasColors == true && scene?.cover != nil && next != .hidden
            && !NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
        colors.set("opacity", to: Float(hasColors ? 1 : 0), .ease(hasColors ? 0.5 : 0.2))
        if hasColors { shade.set("colors", to: look.shade(for: next), old == .hidden ? .none : .ease(0.5)) }
        turnColors(hasColors && !isCalm)
        moveBars(next != .hidden && (scene?.clock.rate ?? 0) > 0 && !isCalm)

        rowBox.set("opacity", to: Float(next == .words ? 1 : 0), next == .words ? .ease(0.22, delay: 0.13) : .ease(0.11))
        page.set("opacity", to: Float(next == .page ? 1 : 0), next == .page ? .ease(0.24, delay: 0.09) : .ease(0.12))
        if old != next { updateTrackingAreas() }
    }

    private func turnColors(_ isTurning: Bool) {
        for (layer, glow) in zip(colors.sublayers ?? [], Cover.Glow.all) {
            guard isTurning else {
                layer.removeAnimation(forKey: "turn")
                continue
            }
            guard layer.animation(forKey: "turn") == nil else { continue }
            let turn = CABasicAnimation(keyPath: "transform.rotation")
            turn.fromValue = 0
            turn.toValue = glow.seconds > 0 ? 2 * Double.pi : -2 * Double.pi
            turn.duration = abs(glow.seconds)
            turn.timeOffset = 17
            turn.repeatCount = .infinity
            // It's too slow for anyone to see more, and this saves energy.
            turn.preferredFrameRateRange = CAFrameRateRange(minimum: 8, maximum: 30, preferred: 15)
            layer.add(turn, forKey: "turn")
        }
    }

    private func moveBars(_ isMoving: Bool) {
        for (layer, (time, ahead)) in zip(bars.sublayers ?? [], [(0.9, 0.0), (0.76, 0.22), (1.04, 0.42), (0.82, 0.12)]) {
            guard isMoving else {
                layer.removeAnimation(forKey: "beat")
                continue
            }
            guard layer.animation(forKey: "beat") == nil else { continue }
            let beat = CAKeyframeAnimation(keyPath: "transform.scale.y")
            beat.values = [0.3, 1, 0.5, 0.3]
            beat.keyTimes = [0, 0.3, 0.65, 1]
            beat.timingFunctions = Array(repeating: CAMediaTimingFunction(name: .easeInEaseOut), count: 3)
            beat.duration = time
            beat.timeOffset = ahead
            beat.repeatCount = .infinity
            beat.preferredFrameRateRange = .easygoing
            layer.add(beat, forKey: "beat")
        }
    }

    private func show(_ picture: Cover, isFirst: Bool) {
        cover.set("contents", to: picture.image, isFirst ? .none : .ease(0.3))
        for (layer, glow) in zip(colors.sublayers ?? [], picture.glows) {
            layer.set("contents", to: glow, isFirst ? .none : .ease(0.8))
        }
        bars.sublayers?.forEach { $0.set("backgroundColor", to: picture.tint, .ease(0.3)) }
    }

    // MARK: - The words that are sung

    /// How lines move up. Measured in Apple Music on an iPhone.
    private func roll(after delay: Double) -> Motion {
        isCalm ? .none : .spring(response: 0.64, damping: 0.9, delay: delay)
    }

    private func showRow(_ current: Int, isMoving: Bool) {
        guard let lyrics = rowTrack?.lyrics, let clock = scene?.clock else { return }
        let near = (current - 1)...(current + 1)
        for (index, row) in rows where !near.contains(index) {
            row.layer.removeFromSuperlayer()
            rows[index] = nil
        }
        for index in near where lyrics.lines.indices.contains(index) {
            let isKnown = rows[index] != nil
            // The one before fades out as it goes. When nothing was there before, nobody misses it.
            guard isKnown || index >= current else { continue }
            let row = rows[index] ?? makeRow(lyrics.lines[index], clock)
            if isMoving, !isKnown { place(row, away: index - current + 1, isMoving: false) }
            place(row, away: index - current, isMoving: isMoving)
            rows[index] = row
        }
    }

    private func makeRow(_ line: Lyrics.Line, _ clock: SongClock) -> LyricLine {
        let layout = LyricLayout(words: line.words.map(\.text), style: look.rowStyle)
        let row = LyricLine(line, layout: layout, scale: look.scale, isCalm: isCalm)
        row.layer.anchorPoint = CGPoint(x: 0.5, y: 0)
        row.follow(clock)
        row.makeWords()
        rowBox.addSublayer(row.layer)
        return row
    }

    /// - Parameter away: 0 for the line that is sung, 1 for the next one.
    private func place(_ row: LyricLine, away: Int, isMoving: Bool) {
        let fit = min(1, look.rowRoom / row.layout.size.width)
        let y = away < 0 ? look.rowTop - 24 : away == 0 ? look.rowTop : away == 1 ? look.nextTop : look.nextTop + 26
        let move = isMoving ? roll(after: away > 0 ? 0.05 : 0) : .none
        // Without the movement, a line that is over would only be in the way while it fades.
        let fade: Motion = isMoving && !(isCalm && away < 0) ? .ease(0.28) : .none
        let isShown = away == 0 || away == 1 && look.showsNext
        row.layer.set("position", to: NSValue(point: CGPoint(x: rowBox.bounds.midX, y: y)), move)
        row.layer.set("transform.scale", to: fit * (away > 0 && look.showsNext ? 0.8 : 1), move)
        row.layer.set("opacity", to: Float(isShown ? 1 : 0), fade)
        row.setSharp(away <= 0, fade)
    }

    // MARK: - All words

    private static let pageGap: CGFloat = 18
    /// Where the line that is sung sits in the list.
    private static let pageTop: CGFloat = 24

    private func showPage(at position: Double, _ current: Int?, isMoving: Bool) {
        guard let track = pageTrack, let clock = scene?.clock else { return }
        if pageLayouts.isEmpty {
            pageLayouts = track.lyrics.lines.map {
                LyricLayout(words: $0.words.map(\.text), style: look.pageStyle, width: pageBox.bounds.width - 16)
            }
            var top: CGFloat = 0
            pageTops = pageLayouts.map { layout in
                defer { top += layout.size.height + Self.pageGap }
                return top
            }
        }
        // In a break, the next line waits at the top.
        let new = current ?? track.lyrics.lines.firstIndex { $0.start > position } ?? track.lyrics.lines.count - 1
        let old = isMoving ? focus : new
        focus = new

        let offset = scroll ?? 0
        func y(_ index: Int, at focus: Int) -> CGFloat { Self.pageTop + pageTops[index] - pageTops[focus] + offset }
        let visible = -120...(pageBox.bounds.height + 20)
        for index in track.lyrics.lines.indices {
            let isVisible = visible.contains(y(index, at: new)) || visible.contains(y(index, at: old))
            guard isVisible else {
                pageLines.removeValue(forKey: index)?.layer.removeFromSuperlayer()
                continue
            }
            let isKnown = pageLines[index] != nil
            let line = pageLines[index] ?? makePageLine(index, clock)
            if !isKnown { CATransaction.withoutActions { line.layer.position = CGPoint(x: 8, y: y(index, at: old)) } }

            let away = index - new
            // Each line follows a moment after the one above it, as if they hung on rubber bands.
            let move = isMoving && scroll == nil ? roll(after: 0.035 + 0.05 * Double(min(max(away, 0), 6))) : .none
            let fade: Motion = isMoving ? .ease(0.26) : .none
            line.layer.set("position", to: NSValue(point: CGPoint(x: 8, y: y(index, at: new))), move)
            let brightness = scroll != nil ? 0.8 : away == 0 ? 1 : away < 0 ? (away == -1 ? 0.35 : 0) : max(1 - 0.16 * Double(away - 1), 0.4)
            line.layer.set("opacity", to: Float(brightness), fade)
            line.setSharp(index == current || scroll != nil, fade)
        }
    }

    private func makePageLine(_ index: Int, _ clock: SongClock) -> LyricLine {
        let line = LyricLine(pageTrack!.lyrics.lines[index], layout: pageLayouts[index], scale: look.scale, isCalm: isCalm)
        line.layer.anchorPoint = .zero
        line.follow(clock)
        pageBox.addSublayer(line.layer)
        pageLines[index] = line
        return line
    }

    private func clearLines() {
        (Array(rows.values) + pageLines.values).forEach { $0.layer.removeFromSuperlayer() }
        rows = [:]
        pageLines = [:]
        scroll = nil
    }

    // MARK: - Pointer

    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    private var shape: IslandShape { look.place(for: stage, isSwollen: false).shape }

    private func contains(_ point: CGPoint) -> Bool {
        outline.path?.contains(point) ?? false
    }

    /// A click on the notch opens the page too, even while nobody sings.
    override func hitTest(_ point: NSPoint) -> NSView? {
        guard stage != .hidden || look.hasNotch else { return nil }
        return contains(convert(point, from: superview)) ? self : nil
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        guard stage != .hidden else { return }
        let area = CGRect(x: (Self.width - shape.width) / 2, y: 0, width: shape.width, height: shape.height)
        addTrackingArea(NSTrackingArea(rect: area, options: [.mouseEnteredAndExited, .activeAlways], owner: self))
    }

    override func mouseEntered(with event: NSEvent) {
        closing?.cancel()
        isPointedAt = true
        go(to: stage)
    }

    override func mouseExited(with event: NSEvent) {
        // The shape has just grown or shrunk, and the pointer is still in it.
        guard let window, !contains(convert(window.mouseLocationOutsideOfEventStream, from: nil)) else { return }
        isPointedAt = false
        go(to: stage)
        guard isPageOpen else { return }
        closing = Task {
            try? await Task.sleep(for: .seconds(0.7))
            if !Task.isCancelled { setPageOpen(false) }
        }
    }

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        guard contains(point) else { return }
        guard isPageOpen, pageBox.frame.contains(point) else { return setPageOpen(!isPageOpen) }
        let inBox = CGPoint(x: point.x - pageBox.frame.minX, y: point.y - pageBox.frame.minY)
        let hit = pageLines.first { $0.value.layer.frame.insetBy(dx: 0, dy: -Self.pageGap / 2).contains(inBox) }
        guard let line = hit?.value.line else { return }
        endBrowsing()
        onSeek?(max(line.start - 0.05, 0))
    }

    override func scrollWheel(with event: NSEvent) {
        guard isPageOpen, event.scrollingDeltaY != 0, let last = pageTops.last else { return }
        let step = event.hasPreciseScrollingDeltas ? event.scrollingDeltaY : event.scrollingDeltaY * 12
        let start = scroll ?? 0
        scroll = min(max(start + step, pageTops[focus] - last), pageTops[focus])
        update()
        returning?.cancel()
        returning = Task {
            try? await Task.sleep(for: .seconds(4.5))
            if !Task.isCancelled { endBrowsing() }
        }
    }

    private func endBrowsing() {
        returning?.cancel()
        guard scroll != nil else { return }
        scroll = nil
        update()
    }

    private func setPageOpen(_ isOpen: Bool) {
        guard isOpen != isPageOpen, !isOpen || pageTrack != nil else { return }
        isPageOpen = isOpen
        returning?.cancel()
        scroll = nil
        update()
    }

    // MARK: - Layers

    private func build(in root: CALayer) {
        let scale = look.scale
        body.frame = bounds
        body.backgroundColor = .black
        outline.frame = bounds
        outline.path = look.place(for: .hidden, isSwollen: false).shape.path(from: CGPoint(x: Self.width / 2, y: 0))
        body.mask = outline
        body.opacity = look.hasNotch ? 1 : 0
        root.addSublayer(body)

        colors.frame = bounds
        colors.opacity = 0
        for glow in Cover.Glow.all {
            let layer = CALayer()
            layer.frame = CGRect(origin: glow.origin, size: CGSize(width: glow.size, height: glow.size))
                .insetBy(dx: -Cover.Glow.margin, dy: -Cover.Glow.margin)
            layer.opacity = glow.opacity
            colors.addSublayer(layer)
        }
        shade.frame = bounds
        shade.locations = [(look.top + 8) / bounds.height, (look.top + 84) / bounds.height].map { $0 as NSNumber }
        colors.addSublayer(shade)
        body.addSublayer(colors)

        cover.bounds = CGRect(x: 0, y: 0, width: 52, height: 52)
        cover.anchorPoint = .zero
        cover.cornerRadius = 11
        cover.cornerCurve = .continuous
        cover.masksToBounds = true
        cover.contentsGravity = .resizeAspectFill
        cover.minificationFilter = .trilinear
        cover.backgroundColor = CGColor(gray: 1, alpha: 0.12)
        body.addSublayer(cover)

        bars.bounds = CGRect(x: 0, y: 0, width: 18, height: 16)
        bars.anchorPoint = .zero
        for index in 0..<4 {
            let bar = CALayer()
            bar.frame = CGRect(x: CGFloat(index) * 5, y: 0, width: 3, height: 16)
            bar.cornerRadius = 1.5
            bar.backgroundColor = .white
            bar.setValue(0.3, forKeyPath: "transform.scale.y")
            bars.addSublayer(bar)
        }
        body.addSublayer(bars)

        // Otherwise a picture of the old lines would stay and fade out whenever a line comes or goes.
        for box in [rowBox, pageBox] { box.actions = ["sublayers": NSNull()] }
        rowBox.frame = look.rowBox
        rowBox.masksToBounds = true
        rowBox.opacity = 0
        body.addSublayer(rowBox)

        page.frame = bounds
        page.opacity = 0
        for (layer, y, size, weight, opacity) in [
            (title, 18, 16, NSFont.Weight.semibold, 1), (artist, 39, 14, .regular, 0.72),
        ] as [(CATextLayer, CGFloat, CGFloat, NSFont.Weight, CGFloat)] {
            layer.frame = CGRect(x: 136, y: look.top + y, width: 316, height: size + 5)
            layer.font = NSFont.systemFont(ofSize: size, weight: weight)
            layer.fontSize = size
            layer.foregroundColor = CGColor(gray: 1, alpha: opacity)
            layer.truncationMode = .end
            layer.contentsScale = scale
            page.addSublayer(layer)
        }
        pageBox.frame = CGRect(x: 64, y: look.top + 64, width: 432, height: 238)
        // Lines fade away at the top and at the bottom.
        let fade = CAGradientLayer()
        fade.frame = pageBox.bounds
        fade.colors = [CGColor.clear, CGColor.black, CGColor.black, CGColor.clear]
        fade.locations = [0, 0.084, 0.57, 1]
        pageBox.mask = fade
        page.addSublayer(pageBox)
        body.addSublayer(page)
        go(to: .hidden)
    }
}
