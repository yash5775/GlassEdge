import AppKit
import EdgeKit

/// Where a song is, as seconds of the clock layers run on.
struct SongClock: Equatable {
    /// Seconds from the start of the song, at `time`.
    var position = 0.0
    var time = CACurrentMediaTime()
    /// 0 while it's paused.
    var rate = 0.0

    var now: Double { position + (CACurrentMediaTime() - time) * rate }
}

/// One line of lyrics. The light that runs through its words belongs to the time of the song, so it's always
/// right, also after a jump. The numbers are the ones Apple Music uses on the web.
final class LyricLine {
    let layer = CALayer()
    let line: Lyrics.Line
    let layout: LyricLayout

    /// The sharp words, with the light in them.
    private let words = CALayer()
    /// A blurred picture of the whole line, for as long as it isn't sung.
    private let still = CALayer()
    private let scale: CGFloat
    private let isCalm: Bool
    private var hasWords = false

    /// How bright words are before they're sung.
    private static let dimmed: CGFloat = 0.5
    /// A layer takes a start at 0 for "right now", so the songs start later than that.
    private static let songStart = 1000.0

    /// - Parameter isCalm: For "Reduce motion": the whole line lights up at once and nothing moves in it.
    init(_ line: Lyrics.Line, layout: LyricLayout, scale: CGFloat, isCalm: Bool) {
        self.line = line
        self.layout = layout
        self.scale = scale
        self.isCalm = isCalm
        let bounds = CGRect(origin: .zero, size: layout.size)
        layer.bounds = bounds
        words.frame = bounds
        words.actions = ["sublayers": NSNull()]
        words.opacity = 0
        still.frame = bounds.insetBy(dx: -LyricPicture.margin, dy: -LyricPicture.margin)
        still.contentsScale = scale
        still.contents = LyricPicture.draw(
            layout.pieces.map { ($0.text, $0.frame) }, in: layout.style, size: layout.size, scale: scale,
            opacity: Self.dimmed, blur: isCalm ? 0 : layout.style.blur
        )
        layer.addSublayer(still)
        layer.addSublayer(words)
    }

    /// Whether the line is sharp, because it's sung or because someone looks for a line.
    func setSharp(_ isSharp: Bool, _ motion: Motion) {
        if isSharp { makeWords() }
        words.set("opacity", to: Float(isSharp ? 1 : 0), motion)
        still.set("opacity", to: Float(isSharp ? 0 : 1), motion)
    }

    /// Makes the words ready, which takes a moment, before they're needed.
    func makeWords() {
        guard !hasWords else { return }
        hasWords = true
        for piece in layout.pieces {
            let word = line.words[piece.word]
            if line.isExact, word.isHeld, !isCalm, Self.canSplit(piece.text) {
                addLetters(of: piece, word)
            } else {
                addWord(piece, word)
            }
        }
    }

    func follow(_ clock: SongClock) {
        CATransaction.withoutActions {
            words.speed = Float(clock.rate)
            words.timeOffset = Self.songStart + clock.position
            words.beginTime = layer.convertTime(clock.time, from: nil)
        }
    }

    // MARK: - Light

    private func addWord(_ piece: LyricLayout.Piece, _ word: Lyrics.Word) {
        let (holder, light) = makeLight(piece.text, piece.frame)
        guard !isCalm else {
            light.colors = [CGColor.white, CGColor.white]
            return
        }
        let time = max(word.end - word.start, 0.05)
        run(light, from: word.start, for: time, values: [-0.2, 1], at: [0, 1], isReversed: piece.isReversed)
        let lift = CABasicAnimation(keyPath: "transform.translation.y")
        lift.fromValue = 0
        lift.toValue = -0.059 * layout.style.size
        add(lift, to: holder, from: word.start + 0.1, for: time)
    }

    /// The letters of a word that is held swell and glow one after the other, and settle again.
    private func addLetters(of piece: LyricLayout.Piece, _ word: Lyrics.Word) {
        let line = CTLineCreateWithAttributedString(layout.style.attributed(piece.text))
        let letters = piece.text.map(String.init)
        let step = (word.end - word.start) / Double(max(piece.text.trimmingCharacters(in: .whitespaces).count, 1))
        let size = layout.style.size
        var index = 0
        for (number, letter) in letters.enumerated() where letter != " " {
            index = letters[..<number].reduce(0) { $0 + $1.utf16.count }
            let left = CTLineGetOffsetForStringIndex(line, index, nil)
            let right = CTLineGetOffsetForStringIndex(line, index + letter.utf16.count, nil)
            let frame = CGRect(x: piece.frame.minX + left, y: piece.frame.minY, width: right - left, height: piece.frame.height)
            let (holder, light) = makeLight(letter, frame)
            let start = word.start + step * Double(number)
            run(light, from: start, for: 1, values: [-0.2, 0.9, 1], at: [0, 0.5, 1], isReversed: false)

            holder.shadowColor = .white
            holder.shadowOffset = .zero
            holder.shadowOpacity = 0
            for (keyPath, values) in [
                ("transform.scale", [1, 1.05, 1]), ("transform.translation.y", [0, -0.0603 * size, -0.059 * size]),
                ("shadowOpacity", [0, 0.4, 0]), ("shadowRadius", [0, 0.147 * size, 0.059 * size]),
            ] as [(String, [CGFloat])] {
                let swell = CAKeyframeAnimation(keyPath: keyPath)
                swell.values = values
                swell.keyTimes = [0, 0.5, 1]
                add(swell, to: holder, from: start, for: 1)
            }
        }
    }

    /// Letters of these scripts look the same on their own as in a word.
    private static func canSplit(_ text: String) -> Bool {
        text.unicodeScalars.allSatisfy { $0.value < 0x0590 || (0x3000...0x9FFF).contains($0.value) || (0xAC00...0xD7A3).contains($0.value) }
    }

    /// - Returns: A layer that can move and glow, and in it the light that the text cuts out.
    private func makeLight(_ text: String, _ frame: CGRect) -> (CALayer, CAGradientLayer) {
        let holder = CALayer(), light = CAGradientLayer(), mask = CALayer()
        holder.frame = frame
        light.frame = holder.bounds.insetBy(dx: -LyricPicture.margin, dy: -LyricPicture.margin)
        light.colors = [CGColor.white, CGColor(gray: 1, alpha: Self.dimmed)]
        light.startPoint = CGPoint(x: -0.2, y: 0.5)
        light.endPoint = CGPoint(x: 0, y: 0.5)
        mask.frame = light.bounds
        mask.contentsScale = scale
        mask.contents = LyricPicture.draw(
            [(text, holder.bounds)], in: layout.style, size: frame.size, scale: scale
        )
        light.mask = mask
        holder.addSublayer(light)
        words.addSublayer(holder)
        return (holder, light)
    }

    /// Lets the light run through a word. It has a soft edge, a fifth of the word long.
    private func run(
        _ light: CAGradientLayer, from start: Double, for time: Double, values: [CGFloat], at times: [NSNumber], isReversed: Bool
    ) {
        // The margin around the word isn't part of the way.
        let margin = LyricPicture.margin / light.bounds.width
        func x(_ share: CGFloat) -> CGFloat {
            let x = margin + share * (1 - 2 * margin)
            return isReversed ? 1 - x : x
        }
        for (keyPath, ahead) in [("startPoint", 0.0), ("endPoint", 0.2)] {
            let run = CAKeyframeAnimation(keyPath: keyPath)
            run.values = values.map { NSValue(point: CGPoint(x: x($0 + ahead), y: 0.5)) }
            run.keyTimes = times
            add(run, to: light, from: start, for: time)
        }
    }

    /// Adds something that happens at a time of the song.
    private func add(_ animation: CAPropertyAnimation, to layer: CALayer, from start: Double, for time: Double) {
        animation.beginTime = Self.songStart + start
        animation.duration = time
        animation.fillMode = .both
        animation.isRemovedOnCompletion = false
        animation.preferredFrameRateRange = .easygoing
        layer.add(animation, forKey: animation.keyPath)
    }
}
