import Foundation

/// The words of a song, and when each of them is sung. All times are seconds from the start of the song.
public struct Lyrics: Sendable, Equatable {
    public struct Word: Sendable, Equatable {
        /// With the space after it. Can also be a part of a word.
        public var text: String
        public var start: Double
        public var end: Double

        public init(text: String, start: Double, end: Double) {
            self.text = text
            self.start = start
            self.end = end
        }

        /// Whether it's short and sung for long, so that its letters can swell one after the other. Apple Music
        /// on the web draws the line at the same place.
        public var isHeld: Bool { end - start >= 1 && text.trimmingCharacters(in: .whitespaces).count <= 7 }
    }

    public struct Line: Sendable, Equatable {
        public var words: [Word]
        /// Whether the times of its words are known. They're worked out from their length otherwise.
        public var isExact: Bool

        public var start: Double { words.first?.start ?? 0 }
        public var end: Double { words.last?.end ?? 0 }
        public var text: String { words.map(\.text).joined().trimmingCharacters(in: .whitespaces) }

        public init(words: [Word], isExact: Bool) {
            self.words = words
            self.isExact = isExact
        }
    }

    /// Sorted by when they start. Never empty, and neither are their words.
    public let lines: [Line]

    public init?(lines: [Line]) {
        let lines = lines.filter { !$0.text.isEmpty }.sorted { $0.start < $1.start }
        guard !lines.isEmpty else { return nil }
        self.lines = lines
    }

    // MARK: - What to show when

    /// A line comes in a moment before it's sung, so that there is time to look at it.
    private static let lead = 0.4
    /// Music without words has to go on for this long to count as a break.
    private static let shortestBreak = 5.0
    /// How long the last line stays before a break.
    private static let linger = 1.2

    /// When something changes, and the line there is from then on. `nil` stands for music without words.
    public struct Turn: Sendable, Equatable {
        public let time: Double
        public let line: Int?
    }

    public var turns: [Turn] {
        var turns = [Turn(time: 0, line: nil)]
        for (index, line) in lines.enumerated() {
            let lastEnd = index > 0 ? lines[index - 1].end : 0
            let isAfterBreak = index > 0 && line.start - lastEnd >= Self.shortestBreak
            if isAfterBreak { turns.append(Turn(time: lastEnd + Self.linger, line: nil)) }
            // The last word before it is still sung to its end, unless two voices overlap.
            let time = min(line.start, max(line.start - Self.lead, lastEnd))
            turns.append(Turn(time: max(time, turns.last!.time), line: index))
        }
        turns.append(Turn(time: lines.last!.end + Self.linger, line: nil))
        return turns
    }

    // MARK: - Fitting

    /// Breaks long lines in the middle, as often as it takes.
    public func broken(where isTooLong: (String) -> Bool) -> Lyrics {
        func parts(of line: Line) -> [Line] {
            guard isTooLong(line.text), let cut = Self.middle(of: line.words) else { return [line] }
            let halves = [line.words[..<cut], line.words[cut...]]
            return halves.flatMap { parts(of: Line(words: Array($0), isExact: line.isExact)) }
        }
        return Lyrics(lines: lines.flatMap(parts)) ?? self
    }

    /// The space closest to the middle.
    private static func middle(of words: [Word]) -> Int? {
        let total = words.reduce(0) { $0 + $1.text.count }
        var length = 0
        var best: (cut: Int, distance: Int)?
        for (index, word) in words.enumerated().dropLast() {
            length += word.text.count
            guard word.text.last?.isWhitespace == true else { continue }
            let distance = abs(total - 2 * length)
            if distance < best?.distance ?? .max { best = (index + 1, distance) }
        }
        return best?.cut
    }
}

// MARK: - Reading

extension Lyrics {
    /// Reads LRC, which says when each line starts: `[01:23.45] Words of the line`. A line without words means
    /// that the one before it is over.
    public init?(lrc: String) {
        var starts: [(time: Double, text: String)] = []
        for row in lrc.split(whereSeparator: \.isNewline) {
            var rest = row[...]
            var times: [Double] = []
            while let stamp = rest.prefixMatch(of: /\s*\[(\d+):(\d+(?:[.:]\d+)?)\]/) {
                let seconds = Double(stamp.2.replacing(":", with: ".")) ?? 0
                times.append((Double(stamp.1) ?? 0) * 60 + seconds)
                rest = rest[stamp.range.upperBound...]
            }
            // Some files also have times inside of the line. The other format is better for those.
            let text = rest.replacing(/<\d+:\d+(?:[.:]\d+)?>/, with: "").trimmingCharacters(in: .whitespaces)
            starts += times.map { ($0, text.contains(where: \.isLetter) || text.contains(where: \.isNumber) ? text : "") }
        }
        starts.sort { $0.time < $1.time }
        self.init(lines: starts.indices.compactMap { index in
            let (time, text) = starts[index]
            guard !text.isEmpty else { return nil }
            let next = index + 1 < starts.count ? starts[index + 1].time : .infinity
            return Line(words: Self.guess(text, from: time, until: next), isExact: false)
        })
    }

    /// Spreads the words of a line over the time it has. Long words take longer.
    private static func guess(_ text: String, from start: Double, until next: Double) -> [Word] {
        let pieces = text.matches(of: /\S+\s*/).map { String($0.output) }
        // At the pace people usually sing, or faster when the next line comes sooner.
        let time = min((next - start) * 0.92, 1 + 0.125 * Double(text.count))
        let weights = pieces.map { Double($0.count + 1) }
        let total = weights.reduce(0, +)
        var at = start
        return zip(pieces, weights).map { piece, weight in
            defer { at += time * weight / total }
            return Word(text: piece, start: at, end: at + time * weight / total)
        }
    }

    /// Reads the file LRCLIB has for songs with a time for every word. It's YAML, always written the same way:
    ///
    ///     lines:
    ///     - text: Both words
    ///       start_ms: 1680
    ///       end_ms: 2900
    ///       words:
    ///       - text: 'Both '
    ///         start_ms: 1680
    ///       - text: words
    ///         start_ms: 2100
    public init?(lyricsFile: String) {
        struct Entry {
            var text: String
            var start: Double?
            var end: Double?
            var words: [(text: String, start: Double?)] = []
        }
        var entries: [Entry] = []
        var isInside = false
        for row in lyricsFile.split(whereSeparator: \.isNewline) {
            if row.first?.isLetter == true {
                isInside = row.hasPrefix("lines:")
                continue
            }
            guard isInside, let field = row.wholeMatch(of: /(\s*)(- )?(\w+):\s?(.*)/) else { continue }
            let isWord = field.1.count >= 2 && (field.2 != nil || field.1.count >= 4)
            let value = String(field.4)
            switch (field.3, isWord) {
            case ("text", false): entries.append(Entry(text: Self.plain(value)))
            case ("text", true) where !entries.isEmpty: entries[entries.count - 1].words.append((Self.plain(value), nil))
            case ("start_ms", false) where !entries.isEmpty: entries[entries.count - 1].start = Self.seconds(value)
            case ("end_ms", false) where !entries.isEmpty: entries[entries.count - 1].end = Self.seconds(value)
            case ("start_ms", true) where entries.last?.words.isEmpty == false:
                entries[entries.count - 1].words[entries.last!.words.count - 1].start = Self.seconds(value)
            default: break
            }
        }

        self.init(lines: entries.indices.compactMap { index in
            let entry = entries[index]
            guard let start = entry.start, entry.text.contains(where: { $0.isLetter || $0.isNumber }) else { return nil }
            let next = entries[(index + 1)...].lazy.compactMap(\.start).first ?? .infinity
            let end = entry.end.flatMap { $0 > start ? $0 : nil }
            guard !entry.words.isEmpty, entry.words.allSatisfy({ $0.start != nil }) else {
                return Line(words: Self.guess(entry.text, from: start, until: end ?? next), isExact: false)
            }
            let starts = entry.words.map { $0.start! }
            let last = max(end ?? min(next, starts.last! + 1), starts.last! + 0.1)
            return Line(words: entry.words.enumerated().map { number, word in
                let following = number + 1 < starts.count ? starts[number + 1] : last
                return Word(text: word.text, start: starts[number], end: max(following, starts[number]))
            }, isExact: true)
        })
    }

    private static func seconds(_ milliseconds: String) -> Double? {
        Double(milliseconds.trimmingCharacters(in: .whitespaces)).map { $0 / 1000 }
    }

    /// Takes the quotes off.
    private static func plain(_ value: String) -> String {
        let value = value.last == "\r" ? String(value.dropLast()) : value
        if value.count >= 2, value.first == "'", value.last == "'" {
            return String(value.dropFirst().dropLast()).replacing("''", with: "'")
        }
        if value.count >= 2, value.first == "\"", value.last == "\"" {
            return (try? JSONDecoder().decode(String.self, from: Data(value.utf8))) ?? String(value.dropFirst().dropLast())
        }
        return value
    }
}
