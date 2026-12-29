import Foundation
import Testing
@testable import EdgeKit

@Suite("Lyrics")
struct LyricsTests {
    private let lrc = """
        [ti:Low Tide]
        [00:10.00] The harbour lights go out at ten
        [00:13.50]I count the boats
        [00:16.00]
        [00:30.00] ♪
        [01:02.25][01:40.5] Meet me at low tide
        """

    @Test func `lines start when the file says`() throws {
        let lyrics = try #require(Lyrics(lrc: lrc))
        #expect(lyrics.lines.map(\.text) == [
            "The harbour lights go out at ten", "I count the boats", "Meet me at low tide", "Meet me at low tide",
        ])
        #expect(lyrics.lines.map(\.start) == [10, 13.5, 62.25, 100.5])
        #expect(Lyrics(lrc: "Just words\nwithout times") == nil)
        #expect(Lyrics(lrc: "[00:10.00]\n[00:12.00] ♪") == nil)
    }

    @Test func `words fill the time until the next line`() throws {
        let line = try #require(Lyrics(lrc: lrc)).lines[0]
        #expect(line.words.map(\.text) == ["The ", "harbour ", "lights ", "go ", "out ", "at ", "ten"])
        #expect(line.end < 13.5 && line.end > 13)
        for (word, next) in zip(line.words, line.words.dropFirst()) { #expect(word.end == next.start) }
        #expect(line.words[1].end - line.words[1].start > line.words[3].end - line.words[3].start)
        // The last line has no end, so it's as long as people usually take.
        let last = try #require(Lyrics(lrc: lrc)).lines[3]
        #expect(last.end > 102 && last.end < 106)
    }

    private let file = """
        version: '1.0'
        metadata:
          title: Low Tide
          text: not a line
        lines:
        - text: It's low tide
          start_ms: 1680
          end_ms: 5000
          words:
          - text: 'It''s '
            start_ms: 1680
          - text: 'low '
            start_ms: 2100
          - text: tide
            start_ms: 2600
        - text: 'Ten: a road'
          start_ms: 6000
          end_ms: 8000
        plain: |
          It's low tide
          Ten: a road
        """

    @Test func `every word has its own time`() throws {
        let lyrics = try #require(Lyrics(lyricsFile: file))
        #expect(lyrics.lines.map(\.text) == ["It's low tide", "Ten: a road"])
        #expect(lyrics.lines[0].isExact && !lyrics.lines[1].isExact)
        #expect(lyrics.lines[0].words == [
            .init(text: "It's ", start: 1.68, end: 2.1), .init(text: "low ", start: 2.1, end: 2.6),
            .init(text: "tide", start: 2.6, end: 5),
        ])
        #expect(lyrics.lines[0].words.map(\.isHeld) == [false, false, true])
        #expect(lyrics.lines[1].start == 6 && lyrics.lines[1].end <= 8)
        #expect(Lyrics(lyricsFile: "version: '1.0'\nlines:\n") == nil)
    }

    @Test func `a line comes in early, and leaves for a long break`() throws {
        let lyrics = try #require(Lyrics(lines: [
            line("One", 10, 12), line("Two", 12.2, 14), line("Three", 30, 32), line("Four", 31, 33),
        ]))
        let turns = lyrics.turns
        #expect(turns.map(\.line) == [nil, 0, 1, nil, 2, 3, nil])
        #expect(turns.map(\.time) == [0, 9.6, 12, 15.2, 29.6, 31, 34.2])
    }

    @Test func `long lines break near the middle`() throws {
        let lyrics = try #require(Lyrics(lrc: "[00:10.00] The harbour lights go out at ten\n[00:14.00] I count"))
        let broken = lyrics.broken { $0.count > 20 }
        #expect(broken.lines.map(\.text) == ["The harbour lights", "go out at ten", "I count"])
        #expect(broken.lines[1].start == lyrics.lines[0].words[3].start)
        #expect(lyrics.broken { $0.count > 1000 } == lyrics)
        // One word can't be broken.
        #expect(lyrics.broken { _ in true }.lines.count == 9)
    }

    private func line(_ text: String, _ start: Double, _ end: Double) -> Lyrics.Line {
        .init(words: [.init(text: text, start: start, end: end)], isExact: true)
    }
}

@Suite("Finding lyrics")
struct LyricsSearchTests {
    private func search(_ title: String, _ artist: String, album: String = "", web: Bool = true, _ duration: Double = 200) -> [Song] {
        LyricsSearch.songs(for: Song(title: title, artist: artist, album: album), duration: duration, isWebsite: web)
    }

    @Test func `music apps name songs properly`() {
        #expect(search("Low Tide", "Harbour Lights", album: "Coast", web: false) == [Song(title: "Low Tide", artist: "Harbour Lights", album: "Coast")])
        #expect(search("Low Tide (feat. Ann)", "Harbour Lights", web: false).first?.title == "Low Tide")
        #expect(search("Low Tide - 2011 Remaster", "Harbour Lights", web: false).first?.title == "Low Tide")
        #expect(search("Low Tide (Ann's Version)", "Harbour Lights", web: false).first?.title == "Low Tide (Ann's Version)")
        #expect(search("Low Tide", "Ann Lee, Harbour Lights & Co", web: false).map(\.artist) == ["Ann Lee, Harbour Lights & Co", "Ann Lee"])
        #expect(search("Low Tide", "", web: false).isEmpty)
        #expect(search("Episode 12", "A Podcast", web: false, 3600).isEmpty)
    }

    @Test func `videos are called many things`() {
        let song = Song(title: "Low Tide", artist: "Harbour Lights")
        #expect(search("Harbour Lights - Low Tide (Official Video)", "HarbourLightsVEVO").first == song)
        #expect(search("Harbour Lights – Low Tide [4K Remastered]", "Some Channel").first == song)
        #expect(search("Low Tide", "Harbour Lights - Topic") == [song])
        #expect(search("Low Tide", "Harbour Lights", album: "Coast") == [Song(title: "Low Tide", artist: "Harbour Lights", album: "Coast")])
        #expect(search("Low Tide - Full Video | The Coast | Ann Lee | Sea Records", "Sea Records").contains { $0.title == "Low Tide" })
        #expect(search("Lyrical: Low Tide Full Video Song | The Coast", "Sea Records").first?.title == "Low Tide")
    }

    @Test func `other videos stay private`() {
        #expect(search("How to repair a bike", "Bike Channel").isEmpty)
        #expect(search("My holiday", "Ann").isEmpty)
        #expect(search("Harbour Lights - Low Tide", "Channel", 5000).isEmpty)
    }

    private func records(_ json: String) throws -> [LyricsRecord] {
        try JSONDecoder().decode([LyricsRecord].self, from: Data(json.utf8))
    }

    @Test func `the recording has to be the same one`() throws {
        let found = try records("""
            [{"trackName": "Low Tide", "duration": 260, "syncedLyrics": "[00:01.00] a"},
             {"trackName": "Low Tide", "duration": 201, "syncedLyrics": "[00:02.00] b"},
             {"trackName": "Low Tide", "duration": 200, "syncedLyrics": null},
             {"trackName": "High Tide", "duration": 200, "syncedLyrics": "[00:03.00] c"},
             {"trackName": "Low Tide", "duration": 200, "instrumental": true, "syncedLyrics": "[00:04.00] d"},
             {"trackName": "LOW TIDE!", "duration": 202, "syncedLyrics": "[00:05.00] e", "hasWordSync": true,
              "lyricsfile": "lines:\\n- text: f\\n  start_ms: 6000\\n  words:\\n  - text: f\\n    start_ms: 6000"}]
            """)
        #expect(LyricsRecord.best(of: found, title: "Low Tide", duration: 200)?.lyrics?.lines[0].start == 6)
        #expect(LyricsRecord.best(of: Array(found.prefix(5)), title: "Low Tide", duration: 200)?.lyrics?.lines[0].start == 2)
        #expect(LyricsRecord.best(of: found, title: "Low Tide", duration: 300) == nil)
    }
}
