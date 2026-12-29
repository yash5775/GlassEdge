import AppKit
import CoreText

/// How lyrics are set.
struct LyricStyle: Equatable {
    var size: CGFloat
    var weight: NSFont.Weight
    var lineHeight: CGFloat
    /// In shares of the size.
    var tracking: CGFloat
    /// How much lines that aren't sung right now are blurred.
    var blur: CGFloat
    /// How bright words are before they're sung.
    var dimmed: CGFloat = 0.5

    func attributed(_ text: String) -> NSAttributedString {
        NSAttributedString(string: text, attributes: [
            .font: NSFont.systemFont(ofSize: size, weight: weight), .kern: size * tracking,
            .foregroundColor: NSColor.white,
        ])
    }

    func width(of text: String) -> CGFloat {
        CTLineGetTypographicBounds(CTLineCreateWithAttributedString(attributed(text)), nil, nil, nil)
    }
}

/// Where each word of a line goes. Wraps when it has to, into rows of about the same length.
struct LyricLayout {
    struct Piece {
        /// The index of its word.
        let word: Int
        let text: String
        /// Its origin is at the top left.
        let frame: CGRect
        /// Whether it's read from right to left.
        let isReversed: Bool
    }

    let style: LyricStyle
    let pieces: [Piece]
    let size: CGSize

    /// - Parameter width: How long a row can be. Without it, everything is in one row.
    init(words: [String], style: LyricStyle, width: CGFloat = 100_000) {
        self.style = style
        let text = style.attributed(words.joined())
        let typesetter = CTTypesetterCreateWithAttributedString(text)
        var ranges = Self.rows(of: typesetter, length: text.length, width: width)
        if ranges.count > 1 {
            var narrow = width / 2, wide = width
            for _ in 0..<6 {
                let middle = (narrow + wide) / 2
                let rows = Self.rows(of: typesetter, length: text.length, width: middle)
                if rows.count > ranges.count { narrow = middle } else { (wide, ranges) = (middle, rows) }
            }
        }

        var pieces: [Piece] = []
        var longest: CGFloat = 0
        for (row, range) in ranges.enumerated() {
            let line = CTTypesetterCreateLine(typesetter, range)
            longest = max(longest, CTLineGetTypographicBounds(line, nil, nil, nil) - CTLineGetTrailingWhitespaceWidth(line))
            var start = 0
            for (index, word) in words.enumerated() {
                let end = start + word.utf16.count
                let from = max(start, range.location), to = min(end, range.location + range.length)
                start = end
                guard from < to else { continue }
                let one = CTLineGetOffsetForStringIndex(line, from, nil), two = CTLineGetOffsetForStringIndex(line, to, nil)
                pieces.append(Piece(
                    word: index, text: text.attributedSubstring(from: NSRange(from..<to)).string,
                    frame: CGRect(
                        x: min(one, two), y: CGFloat(row) * style.lineHeight,
                        width: abs(two - one), height: style.lineHeight
                    ),
                    isReversed: two < one
                ))
            }
        }
        self.pieces = pieces
        size = CGSize(width: longest, height: CGFloat(max(ranges.count, 1)) * style.lineHeight)
    }

    private static func rows(of typesetter: CTTypesetter, length: Int, width: CGFloat) -> [CFRange] {
        var rows: [CFRange] = []
        var start = 0
        while start < length {
            let count = max(CTTypesetterSuggestLineBreak(typesetter, start, width), 1)
            rows.append(CFRange(location: start, length: count))
            start += count
        }
        return rows
    }
}

/// Text as a picture, so that it can be moved and lit without drawing it again.
enum LyricPicture {
    /// Room for letters that reach out of their box, and for the blur.
    static let margin: CGFloat = 8

    /// - Parameters:
    ///   - pieces: Texts and the frames of their boxes.
    ///   - size: Of the picture, without the margin around it.
    static func draw(
        _ pieces: [(text: String, frame: CGRect)], in style: LyricStyle, size: CGSize, scale: CGFloat,
        opacity: CGFloat = 1, blur: CGFloat = 0
    ) -> CGImage? {
        let full = CGSize(width: size.width + 2 * margin, height: size.height + 2 * margin)
        guard let context = CGContext(
            data: nil, width: Int((full.width * scale).rounded(.up)), height: Int((full.height * scale).rounded(.up)),
            bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        context.scaleBy(x: scale, y: scale)
        if blur > 0 {
            // Core Graphics has no blur, but its shadows have one. So the text goes out of the picture, and only
            // its shadow stays.
            context.setShadow(
                offset: CGSize(width: full.width * scale, height: 0), blur: blur * 2 * scale,
                color: CGColor(gray: 1, alpha: opacity)
            )
            context.translateBy(x: -full.width, y: 0)
        } else {
            context.setAlpha(opacity)
        }
        let font = NSFont.systemFont(ofSize: style.size, weight: style.weight)
        for (text, frame) in pieces {
            let above = (style.lineHeight - font.ascender + font.descender) / 2 + font.ascender
            let line = CTLineCreateWithAttributedString(style.attributed(text))
            // The space after an Arabic word is on its left, and Core Text doesn't leave room for it there.
            let space = isReversed(line) ? CTLineGetTrailingWhitespaceWidth(line) : 0
            context.textPosition = CGPoint(x: margin + frame.minX + space, y: full.height - margin - frame.minY - above)
            CTLineDraw(line, context)
        }
        return context.makeImage()
    }

    private static func isReversed(_ line: CTLine) -> Bool {
        let runs = CTLineGetGlyphRuns(line) as! [CTRun]
        return runs.first.map { CTRunGetStatus($0).contains(.rightToLeft) } ?? false
    }
}
