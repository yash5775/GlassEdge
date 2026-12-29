import AppKit
import EdgeKit

/// Everything the island shows about a song.
struct LyricsScene: Equatable {
    var song: Song
    var cover: Cover?
    var lyrics: Lyrics?
    var clock = SongClock()
    var size = IslandLook.Size.small
    var colors = IslandLook.Colors.soft
    /// Whether someone has put the words away, back into the notch.
    var isTucked = false
}

/// The words that are sung, below the camera, and all of them after a click. While nobody sings, only the cover and
/// the sound bars stay beside the camera.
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

    /// How much of the display the words take while they're sung.
    var wordsSize: CGSize {
        let shape = look.place(for: .words, isSwollen: false).shape
        return CGSize(width: shape.width, height: shape.height)
    }

    /// Called with the start of a line that was clicked.
    var onSeek: ((Double) -> Void)?
    /// Called when the words are put away, and when they're wanted back.
    var onTuck: ((Bool) -> Void)?

    private var look: IslandLook
    private var scene: LyricsScene?
    private var stage = IslandLook.Stage.hidden
    /// Whether there are words in it.
    private var isOpen: Bool { stage == .words || stage == .page }
    private var isPointedAt = false
    private var isPageOpen = false
    private var isCalm = false
    /// Where the click that is going on began, and whether it has become a drag.
    private var press: (start: CGPoint, isDrag: Bool)?
    /// Whether the pointer is so close to the handle that a click would use it.
    private var isAtHandle = false
    private var turning: Task<Void, Never>?
    private var closing: Task<Void, Never>?
    private var pointing: Task<Void, Never>?

    /// What two fingers have been doing since they touched the trackpad.
    private enum Swipe {
        /// They scroll through the words.
        case list
        /// They pull the island up or down, by this much so far. Down is positive.
        case island(CGFloat)
        /// They've already done something. The rest of the movement does nothing.
        case done
    }

    private var swipe = Swipe.list
    /// How far the island is pushed back into the notch. 1 is all the way.
    private var push: CGFloat = 0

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
    private let light = CoverLight(size: IslandLook.lightSize)
    private let shade = CAGradientLayer()
    private let cover = CALayer()
    private let bars = CALayer()
    private let handle = CAShapeLayer()
    private let rowBox = CALayer()
    private let rowFade = CAGradientLayer()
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
        setAccessibilityCustomActions([
            NSAccessibilityCustomAction(name: "Show all words") { [weak self] in
                self?.open()
                return true
            },
            NSAccessibilityCustomAction(name: "Hide lyrics") { [weak self] in
                self?.onTuck?(true)
                return true
            },
        ])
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
        if new.isTucked { isPageOpen = false }
        if new.cover != old?.cover, let picture = new.cover { show(picture, isFirst: old?.cover == nil) }
        let isResized = new.size != look.size
        if isResized {
            look.size = new.size
            placeRows()
        }
        if isResized || new.lyrics != old?.lyrics {
            clearRows()
            rowTrack = new.lyrics.map { lyrics in
                Track(lyrics.broken { [look] in look.rowStyle.width(of: $0) > look.rowRoom })
            }
        }
        if new.lyrics != old?.lyrics {
            clearPage()
            pageTrack = new.lyrics.map(Track.init)
            pageLayouts = []
            if new.lyrics == nil { isPageOpen = false }
        }
        if new.clock != old?.clock { (Array(rows.values) + pageLines.values).forEach { $0.follow(new.clock) } }
        update()
        if isResized { updateTrackingAreas() }
    }

    /// Shows the line that is sung now, and comes back when the next one starts.
    private func update() {
        turning?.cancel()
        let position = scene?.clock.now ?? 0
        let track = isPageOpen ? pageTrack : rowTrack
        let current = track?.turns.last { $0.time <= position }?.line
        let isPlaying = scene.map { $0.clock.rate > 0 } ?? false

        let hasWords = isPlaying && current != nil && scene?.isTucked == false
        let next: IslandLook.Stage = scene == nil ? .hidden : isPageOpen ? .page : hasWords ? .words : look.closed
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
        let old = stage, wasOpen = isOpen
        stage = next
        if old != next { isAtHandle = false }
        if next == look.closed, old != next { isPointedAt = isPointedAt && look.hasNotch && isPointerInNotch }
        var place = look.place(for: next, isSwollen: isPointedAt && next != .page)
        if push > 0 { place = place.mixed(with: look.place(for: look.closed, isSwollen: false), by: push) }
        let clarity = max(1 - push * 1.6, 0)
        // It sticks to the fingers while they push it.
        let move: Motion = isCalm || push > 0 ? .none
            : isOpen ? .spring(response: 0.42, damping: 0.8) : .spring(response: 0.38, damping: 1)
        outline.set("path", to: place.shape.path(from: CGPoint(x: Self.width / 2, y: 0)), move)
        func fade(_ seconds: Double, after delay: Double = 0) -> Motion { push > 0 ? .none : .ease(seconds, delay: delay) }
        // Where there is no notch, pointing at the place shows something that can be clicked.
        let isSeen = next != .hidden || !look.hasNotch && isPointedAt
        body.set("opacity", to: Float(isSeen || look.hasNotch ? 1 : 0), .ease(0.2))
        for (layer, spot) in [(cover, place.cover), (bars, place.bars)] {
            layer.set("position", to: NSValue(point: spot.origin), move)
            layer.set("transform.scale", to: spot.scale, move)
            // They stay beside the camera when it closes.
            layer.set("opacity", to: Float(!isSeen ? 0 : look.hasNotch ? 1 : clarity), fade(0.2))
        }
        handle.set("position", to: NSValue(point: place.handle), move)
        showHandle()

        let hasColors = scene?.cover != nil && isOpen
            && !NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
        colors.set("opacity", to: Float(hasColors ? clarity : 0), fade(hasColors ? 0.5 : 0.2))
        let tone = scene?.colors ?? .soft
        if hasColors {
            shade.set("colors", to: look.shade(for: next, tone), !wasOpen ? .none : .ease(next == .page ? 0.5 : 0.22))
        }
        let (middle, size) = look.light(for: next, tone, in: place.shape)
        light.layer.set("position", to: NSValue(point: middle), move)
        light.layer.set("transform.scale.x", to: size.width, move)
        light.layer.set("transform.scale.y", to: size.height, move)
        light.set(isShown: hasColors, isTurning: !isCalm, isBright: tone == .bright && next == .words)
        moveBars(next != .hidden && (scene?.clock.rate ?? 0) > 0 && !isCalm)

        // The words grow and shrink with the island, so that they stay between the cover and the bars.
        for (box, home) in [(rowBox, IslandLook.Stage.words), (page, .page)] {
            let width = look.place(for: home, isSwollen: false).shape.width
            box.set("transform.scale", to: min(place.shape.width / width, 1), move)
        }
        // The handle comes up to the words, so they have to be gone by then.
        rowBox.set("opacity", to: Float(next == .words ? max(1 - push * 2.8, 0) : 0), next == .words ? fade(0.22, after: 0.13) : .ease(0.11))
        page.set("opacity", to: Float(next == .page ? clarity : 0), next == .page ? fade(0.24, after: 0.09) : .ease(0.12))
        if old != next { updateTrackingAreas() }
    }

    /// The handle to push the words away with. It's a plain line at first, and an arrow when it can be clicked.
    private func showHandle() {
        let isShown = isPointedAt && isOpen || push > 0
        let isArrow = isShown && (isAtHandle || push > 0)
        handle.set("path", to: isArrow ? Self.arrow : Self.line, isCalm ? .none : .spring(response: 0.3, damping: 0.8))
        let brightness = isArrow ? 0.9 * min((1 - push) * 2.5, 1) : 0.4
        handle.set("opacity", to: Float(isShown ? brightness : 0), .ease(0.15))
    }

    private static let line = handle(width: 32, rise: 0), arrow = handle(width: 24, rise: 6)

    private static func handle(width: CGFloat, rise: CGFloat) -> CGPath {
        let path = CGMutablePath()
        path.addLines(between: [
            CGPoint(x: -width / 2, y: rise / 2), CGPoint(x: 0, y: -rise / 2), CGPoint(x: width / 2, y: rise / 2),
        ])
        return path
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
        light.show(picture)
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
        let move = isMoving ? roll(after: away > 0 ? 0.05 : 0) : .none
        // Without the movement, a line that is over would only be in the way while it fades.
        let fade: Motion = isMoving && !(isCalm && away < 0) ? .ease(0.28) : .none
        row.layer.set("position", to: NSValue(point: CGPoint(x: rowBox.bounds.midX, y: look.rowTop(away: away))), move)
        row.layer.set("transform.scale", to: fit * (away > 0 ? look.nextScale : 1), move)
        row.layer.set("opacity", to: Float(away == 0 || away == 1 && look.showsNext ? 1 : 0), fade)
        row.setSharp(away <= 0, fade)
    }

    private func clearRows() {
        rows.values.forEach { $0.layer.removeFromSuperlayer() }
        rows = [:]
    }

    /// Puts the box of the lines where they belong at this size.
    private func placeRows() {
        CATransaction.withoutActions {
            let box = look.rowBox
            rowBox.bounds.size = box.size
            rowBox.position = CGPoint(x: box.midX, y: box.minY)
            rowFade.frame = rowBox.bounds
            rowFade.locations = [0, (look.rowFade / box.height) as NSNumber]
        }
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

    private func clearPage() {
        pageLines.values.forEach { $0.layer.removeFromSuperlayer() }
        pageLines = [:]
        scroll = nil
    }

    // MARK: - Pointer

    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    private var shape: IslandShape { look.place(for: stage, isSwollen: isPointedAt && stage != .page).shape }

    private func contains(_ point: CGPoint) -> Bool {
        outline.path?.contains(point) ?? false
    }

    private var isPointerInNotch: Bool {
        guard let window else { return false }
        let point = convert(window.mouseLocationOutsideOfEventStream, from: nil)
        return look.place(for: look.closed, isSwollen: false).shape.path(from: CGPoint(x: Self.width / 2, y: 0)).contains(point)
    }

    /// A click on the notch opens the page too, even while nobody sings or the words are put away.
    override func hitTest(_ point: NSPoint) -> NSView? {
        guard stage != .hidden || look.hasNotch || isPointedAt else { return nil }
        return contains(convert(point, from: superview)) ? self : nil
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        let area = CGRect(x: (Self.width - shape.width) / 2, y: 0, width: shape.width, height: shape.height)
        addTrackingArea(NSTrackingArea(
            rect: area, options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways], owner: self
        ))
    }

    override func mouseEntered(with event: NSEvent) {
        closing?.cancel()
        pointing?.cancel()
        guard stage == .hidden, !look.hasNotch else { return setPointedAt(true) }
        // There is nothing to see here, and a window may be behind it. The pointer has to rest where the words were.
        guard scene?.isTucked == true else { return }
        pointing = Task {
            try? await Task.sleep(for: .seconds(0.6))
            if !Task.isCancelled { setPointedAt(true) }
        }
    }

    private func setPointedAt(_ isPointedAt: Bool) {
        guard isPointedAt != self.isPointedAt else { return }
        self.isPointedAt = isPointedAt
        if !isPointedAt { isAtHandle = false }
        go(to: stage)
        updateTrackingAreas()
    }

    override func mouseMoved(with event: NSEvent) {
        let isAtHandle = isAtHandle(convert(event.locationInWindow, from: nil))
        guard isAtHandle != self.isAtHandle else { return }
        self.isAtHandle = isAtHandle
        showHandle()
    }

    /// The handle is thin, so everything around it counts as well.
    private func isAtHandle(_ point: CGPoint) -> Bool {
        guard isPointedAt, isOpen, contains(point) else { return false }
        return abs(point.x - Self.width / 2) < 70 && point.y > shape.height - (stage == .page ? 26 : 16)
    }

    override func mouseExited(with event: NSEvent) {
        pointing?.cancel()
        // The shape has just grown or shrunk, and the pointer is still in it.
        guard let window, !contains(convert(window.mouseLocationOutsideOfEventStream, from: nil)) else { return }
        setPointedAt(false)
        guard isPageOpen else { return }
        closing = Task {
            try? await Task.sleep(for: .seconds(0.7))
            if !Task.isCancelled { setPageOpen(false) }
        }
    }

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        press = contains(point) ? (point, false) : nil
    }

    /// The island can be pushed with the pointer too.
    override func mouseDragged(with event: NSEvent) {
        guard let press else { return }
        let distance = convert(event.locationInWindow, from: nil).y - press.start.y
        guard press.isDrag || abs(distance) > 4 else { return }
        self.press?.isDrag = true
        pull(by: distance)
        if push == 0, isPageOpen, distance > 0 { self.press = nil }
    }

    override func mouseUp(with event: NSEvent) {
        guard let press else { return }
        self.press = nil
        if press.isDrag {
            letGo(at: convert(event.locationInWindow, from: nil).y - press.start.y)
        } else {
            click(at: press.start)
        }
    }

    private func click(at point: CGPoint) {
        if isAtHandle(point) {
            onTuck?(true)
            return
        }
        guard isPageOpen else { return open() }
        guard pageBox.frame.contains(point) else { return setPageOpen(false) }
        let inBox = CGPoint(x: point.x - pageBox.frame.minX, y: point.y - pageBox.frame.minY)
        let hit = pageLines.first { $0.value.layer.frame.insetBy(dx: 0, dy: -Self.pageGap / 2).contains(inBox) }
        guard let line = hit?.value.line else { return }
        endBrowsing()
        onSeek?(max(line.start - 0.05, 0))
    }

    /// Opens the page, also when the words were put away.
    private func open() {
        guard pageTrack != nil else { return }
        if scene?.isTucked == true { onTuck?(false) }
        setPageOpen(true)
    }

    /// Pushes the island back into the notch, or pulls the page out of it. Down is positive.
    private func pull(by distance: CGFloat) {
        if distance > Self.far, !isPageOpen {
            push = 0
            open()
        } else if isOpen, !isCalm {
            let way = shape.height - look.place(for: look.closed, isSwollen: false).shape.height
            // It never goes all the way by itself, so that it's still clear what the fingers hold.
            push = min(max(-distance, 0) / min(way, 150), 0.85)
            go(to: stage)
        }
    }

    private func letGo(at distance: CGFloat) {
        push = 0
        if -distance > Self.far, isOpen { onTuck?(true) } else { go(to: stage) }
    }

    /// How far it has to be pushed or pulled. Less is easily an accident.
    private static let far: CGFloat = 22

    override func scrollWheel(with event: NSEvent) {
        if event.phase.contains(.began) {
            let point = convert(event.locationInWindow, from: nil)
            swipe = isPageOpen && pageBox.frame.contains(point) ? .list : .island(0)
        } else if event.phase.isEmpty, event.momentumPhase.isEmpty {
            swipe = .list  // the wheel of a mouse
        }
        switch swipe {
        case .list: browse(event)
        case .island(let start):
            // "Natural" scrolling moves with the fingers. Otherwise it runs against them.
            let distance = start + (event.isDirectionInvertedFromDevice ? 1 : -1) * event.scrollingDeltaY
            swipe = .island(distance)
            if event.phase.contains(.ended) {
                swipe = .done
                letGo(at: distance)
            } else if event.phase.contains(.cancelled) {
                swipe = .done
                letGo(at: 0)
            } else {
                let wasOpen = isPageOpen
                pull(by: distance)
                if isPageOpen, !wasOpen { swipe = .done }
            }
        case .done: break
        }
    }

    private func browse(_ event: NSEvent) {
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
        colors.addSublayer(light.layer)
        shade.frame = bounds
        shade.locations = look.shadeLocations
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

        handle.path = Self.line
        handle.fillColor = nil
        handle.strokeColor = .white
        handle.lineWidth = 4
        handle.lineCap = .round
        handle.lineJoin = .round
        handle.opacity = 0
        // Otherwise a picture of the old lines would stay and fade out whenever a line comes or goes.
        for box in [rowBox, pageBox] { box.actions = ["sublayers": NSNull()] }
        rowBox.anchorPoint = CGPoint(x: 0.5, y: 0)
        rowFade.colors = [CGColor.clear, CGColor.black]
        rowBox.mask = rowFade
        placeRows()
        rowBox.opacity = 0
        body.addSublayer(rowBox)

        page.anchorPoint = CGPoint(x: 0.5, y: 0)
        page.frame = bounds
        page.opacity = 0
        for (layer, y, size, weight, opacity) in [
            (title, 18, 16, NSFont.Weight.semibold, 1), (artist, 39, 14, .regular, 0.72),
        ] as [(CATextLayer, CGFloat, CGFloat, NSFont.Weight, CGFloat)] {
            layer.frame = CGRect(x: 136, y: look.top + y, width: 288, height: size + 5)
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
        body.addSublayer(handle)
        go(to: .hidden)
    }
}
