import Foundation

/// A song as its player names it.
public struct Song: Sendable, Hashable, Codable {
    public var title: String
    public var artist: String
    public var album: String

    public init(title: String, artist: String, album: String = "") {
        self.title = title
        self.artist = artist
        self.album = album
    }
}

/// Works out what to ask for to find the lyrics of what is playing.
public enum LyricsSearch {
    /// Shorter is a sound, and longer a film, a podcast or a whole concert.
    private static let durations = 40.0...1200.0

    /// What to look for, the most likely first. Empty when it doesn't look like a song, so that nobody is told
    /// about the other videos people watch. The artist is empty when nobody knows who it is.
    public static func songs(for song: Song, duration: Double, isWebsite: Bool) -> [Song] {
        guard durations.contains(duration), !song.title.isEmpty else { return [] }
        let title = clean(song.title)
        // Websites that know the album know the rest too.
        guard isWebsite, song.album.isEmpty else {
            guard !song.artist.isEmpty, !title.isEmpty else { return [] }
            let artists = [song.artist] + song.artist.split(separator: /\s*(?:,|&|;)\s*/).prefix(1).map(String.init)
            return artists.prefix(artists[1] == artists[0] ? 1 : 2).map { Song(title: title, artist: $0, album: song.album) }
        }

        let channel = song.artist.replacing(/\s+-\s+Topic$/, with: "").replacing(/\s*VEVO$/, with: "")
        if song.artist != channel, song.artist.hasSuffix("Topic") { return [Song(title: title, artist: channel)] }
        // Videos are often called "Artist - Title (Official Video)", or "Title - Film | Singer | Composer".
        let parts = clean(title.split(separator: "|").first.map(String.init) ?? title)
            .split(separator: /\s+[-–—]\s+/, maxSplits: 1).map { clean(String($0)) }.filter { !$0.isEmpty }
        if parts.count == 2 {
            return [Song(title: parts[1], artist: parts[0]), Song(title: parts[0], artist: "")]
        }
        guard let name = parts.first else { return [] }
        if song.artist != channel { return [Song(title: name, artist: channel)] }
        let isMusic = song.title.contains(/\b(?:song|official|lyrics?|lyrical|audio|music|full\s+video)\b/.ignoresCase())
        return isMusic ? [Song(title: name, artist: channel), Song(title: name, artist: "")] : []
    }

    /// Takes away what isn't part of the name.
    static func clean(_ title: String) -> String {
        let extra = /[(\[][^)\]]*\b(?:official|video|audio|lyrics?|lyrical|visuali[sz]er|hd|hq|4k|mv|m\/v|remaster(?:ed)?|explicit|feat|ft|with|prod|from)\b[^)\]]*[)\]]/
        let words = /\b(?:official\s+)?(?:(?:full|lyrical?|lyrics?|music|hd|4k)\s+)*(?:video\s+song|music\s+video|lyrics?\s+video|full\s+song|official\s+video|official\s+audio|video|lyrical)\b:?/
        return title
            .replacing(extra.ignoresCase(), with: "")
            .replacing(/\s+-\s+[^-]*\bremaster(?:ed)?\b.*$/.ignoresCase(), with: "")
            .replacing(/\s+(?:feat|ft)\.?\s.*$/.ignoresCase(), with: "")
            .replacing(words.ignoresCase(), with: "")
            .replacing(/["“”]/, with: "")
            .replacing(/\s+/, with: " ")
            .trimmingCharacters(in: CharacterSet(charactersIn: " -–—|:"))
    }
}

/// One answer of LRCLIB. It has several for most songs.
public struct LyricsRecord: Sendable, Decodable {
    var trackName: String?
    var duration: Double?
    var instrumental: Bool?
    var syncedLyrics: String?
    /// Has a time for every word when `hasWordSync` says so.
    var lyricsfile: String?
    var hasWordSync: Bool?

    /// The words in the best form there is.
    public var lyrics: Lyrics? {
        if hasWordSync == true, let lyrics = lyricsfile.flatMap(Lyrics.init(lyricsFile:)) { return lyrics }
        return syncedLyrics.flatMap(Lyrics.init(lrc:))
    }

    /// Picks the record that fits the song. Another recording has the same words at other times, so the length
    /// has to match.
    public static func best(of records: [LyricsRecord], title: String, duration: Double) -> LyricsRecord? {
        let wanted = letters(title)
        let fitting = records.filter { record in
            guard record.instrumental != true, record.syncedLyrics != nil || record.hasWordSync == true,
                  let length = record.duration, abs(length - duration) <= 3
            else { return false }
            let name = letters(LyricsSearch.clean(record.trackName ?? ""))
            return !name.isEmpty && (wanted.contains(name) || name.contains(wanted))
        }
        return fitting.min { rank($0, duration) < rank($1, duration) }
    }

    private static func rank(_ record: LyricsRecord, _ duration: Double) -> (Int, Double) {
        (record.hasWordSync == true ? 0 : 1, abs((record.duration ?? 0) - duration))
    }

    private static func letters(_ text: String) -> String {
        String(text.folding(options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive], locale: nil)
            .unicodeScalars.filter(CharacterSet.alphanumerics.contains))
    }
}
