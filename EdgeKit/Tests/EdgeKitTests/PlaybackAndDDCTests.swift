import CMultitouch
import Foundation
import Testing
@testable import EdgeKit

@Suite("Seeking")
struct SeekTests {
    private let video = MediaPlayer(process: 10, bundle: "com.apple.WebKit.GPU", app: "com.apple.Safari")
    private let film = MediaPlayer(process: 20, bundle: "com.colliderli.iina")
    private let phone = MediaPlayer(process: 30, bundle: "com.apple.airplay.receiver")

    private func pick(_ found: [Playback], front: String?, last: MediaPlayer? = nil, uses: [Int32: Double] = [:]) -> Playback? {
        Playback.order(found, front: front, last: last, uses: uses).first
    }

    @Test func `the position moves on while playing`() {
        let playing = Playback(player: video, duration: 300, elapsed: 60, rate: 1, reportedAt: 1000)
        #expect(playing.position(at: 1010) == 70)
        #expect(playing.position(at: 9999) == 300)
        let paused = Playback(player: video, duration: 300, elapsed: 60, rate: 0, reportedAt: 1000)
        #expect(paused.position(at: 1010) == 60)
    }

    @Test func `a song is over once its time has passed`() {
        let playing = Playback(player: film, duration: 200, elapsed: 190, rate: 1, reportedAt: 1000)
        #expect(!playing.isOver(at: 1009))
        #expect(playing.isOver(at: 1010))
        let paused = Playback(player: film, duration: 200, elapsed: 190, rate: 0, reportedAt: 1000)
        #expect(!paused.isOver(at: 9999))
    }

    @Test func `the time bar stands where the film is`() {
        let playing = Playback(player: film, duration: 5400, elapsed: 2600, rate: 1, reportedAt: 1000)
        #expect(playing.isShown(by: 50, in: 0...100, at: 1100))
        #expect(playing.isShown(by: 2699, in: 0...5400, at: 1100))
        #expect(playing.isShown(by: 0.5, in: 0...1, at: 1100))
        #expect(!playing.isShown(by: 80, in: 0...100, at: 1100))
        // The brightness of the picture, which is in the middle too.
        #expect(!playing.isShown(by: 0, in: -100...100, at: 1100))
    }

    @Test func `a short clip may be a few seconds off, and a live stream has no time bar`() {
        let clip = Playback(player: film, duration: 20, elapsed: 4, rate: 0, reportedAt: 0)
        #expect(clip.isShown(by: 8, in: 0...20, at: 0))
        #expect(!clip.isShown(by: 12, in: 0...20, at: 0))
        let live = Playback(player: film, duration: 0, elapsed: 0, rate: 1, reportedAt: 0)
        #expect(!live.isShown(by: 0, in: 0...100, at: 0))
    }

    @Test func `one pad width covers a song`() {
        let scrub = Scrub(start: 60, duration: 200)
        #expect(scrub.target(offset: 0.5, sensitivity: 2) == 160)
        #expect(scrub.target(offset: -1, sensitivity: 2) == 0)
        #expect(scrub.target(offset: 1, sensitivity: 2) == 199)
    }

    @Test func `long videos move at most ten minutes per width`() {
        let scrub = Scrub(start: 3600, duration: 7200)
        #expect(scrub.target(offset: 0.5, sensitivity: 2) == 3900)
        #expect(scrub.target(offset: 0.5, sensitivity: 1) == 3750)
    }

    @Test func `what plays comes before a paused video that macOS calls active`() {
        let paused = Playback(player: film, duration: 2600, elapsed: 1588, rate: 0, reportedAt: 1000)
        let playing = Playback(player: video, duration: 900, elapsed: 60, rate: 1, reportedAt: 1000)
        #expect(pick([paused, playing], front: "com.apple.Safari") == playing)
        #expect(pick([paused, playing], front: "com.apple.finder") == playing)
        #expect(pick([paused, playing], front: "com.colliderli.iina") == paused)
        #expect(pick([playing, paused], front: "com.colliderli.iina") == playing)
        #expect(pick([], front: "com.apple.Safari") == nil)
    }

    @Test func `when everything is paused, the app in front counts`() {
        let active = Playback(player: film, duration: 2600, elapsed: 1588, rate: 0, reportedAt: 1000)
        let other = Playback(player: video, duration: 900, elapsed: 60, rate: 0, reportedAt: 1000)
        #expect(pick([active, other], front: "com.apple.Safari") == other)
        #expect(pick([active, other], front: "com.apple.finder") == active)
        #expect(pick([active, other], front: nil) == active)
    }

    @Test func `the video in front comes before music that plays elsewhere`() {
        let music = Playback(player: film, duration: 200, elapsed: 10, rate: 1, reportedAt: 1000)
        let playing = Playback(player: video, duration: 900, elapsed: 60, rate: 1.25, reportedAt: 1000)
        #expect(pick([music, playing], front: "com.apple.Safari") == playing)
        #expect(pick([music, playing], front: "com.apple.finder") == music)
    }

    @Test func `a video that was just paused is played again`() {
        let music = Playback(player: film, duration: 200, elapsed: 10, rate: 1, reportedAt: 1000)
        let paused = Playback(player: video, duration: 900, elapsed: 60, rate: 0, reportedAt: 1000)
        #expect(pick([music, paused], front: "com.apple.Safari", last: video) == paused)
        // An old video in some tab must not start instead of pausing the music.
        #expect(pick([music, paused], front: "com.apple.Safari", last: film) == music)
        #expect(pick([music, paused], front: "com.apple.Safari") == music)
        #expect(pick([music, paused], front: "com.apple.finder", last: video) == music)
    }

    @Test func `when everything is paused, a tap plays what someone sees, or else what they used last`() {
        // The iPhone is connected, so macOS calls it active.
        let music = Playback(player: phone, duration: 200, elapsed: 10, rate: 0, reportedAt: 1000)
        let clip = Playback(player: video, duration: 900, elapsed: 60, rate: 0, reportedAt: 1000)
        let movie = Playback(player: film, duration: 2600, elapsed: 60, rate: 0, reportedAt: 1000)
        let found = [music, clip, movie]
        #expect(pick(found, front: "com.apple.Safari", last: phone, uses: [30: 500, 10: 400]) == clip)
        #expect(pick(found, front: "com.apple.finder", uses: [30: 500, 10: 400]) == music)
        #expect(pick(found, front: "com.apple.finder", uses: [30: 400, 10: 500]) == clip)
        #expect(pick(found, front: "com.apple.finder") == music)
        // The rest follows, in case the first one can't be reached.
        let order = Playback.order(found, front: "com.colliderli.iina", uses: [30: 400, 10: 500])
        #expect(order == [movie, clip, music])
    }

    @Test func `nothing else starts while something plays`() {
        let music = Playback(player: phone, duration: 200, elapsed: 10, rate: 1, reportedAt: 1000)
        let clip = Playback(player: video, duration: 900, elapsed: 60, rate: 0, reportedAt: 1000)
        #expect(Playback.order([music, clip], front: "com.apple.Safari", uses: [10: 900]) == [music])
    }

    @Test func `an iPhone that can't be heard over AirPlay is paused`() {
        let phone = MediaPlayer(process: 941, bundle: "com.apple.airplay.receiver")
        let claim = Playback(player: phone, duration: 294, elapsed: 14, rate: 1, reportedAt: 1000)
        let playing = Playback(player: video, duration: 900, elapsed: 60, rate: 1, reportedAt: 1000)
        #expect(claim.corrected(audible: [10]).rate == 0)
        #expect(claim.corrected(audible: [10, 941]) == claim)
        // A muted video is still playing.
        #expect(playing.corrected(audible: []) == playing)
        let found = [claim, playing].map { $0.corrected(audible: [10]) }
        #expect(pick(found, front: "com.apple.finder") == playing)
    }

    @Test func `a jump counts until the player reports it`() {
        let old = Playback(player: video, duration: 900, elapsed: 60, rate: 1, reportedAt: 1000)
        let jump = old.moved(to: 500, at: 1010)
        #expect(old.corrected(by: jump).position(at: 1012) == 502)
        // It was paused for the jump and plays again.
        let paused = Playback(player: video, duration: 900, elapsed: 60, rate: 0, reportedAt: 1005)
        #expect(paused.corrected(by: jump).position(at: 1012) == 502)
        let new = Playback(player: video, duration: 900, elapsed: 503, rate: 1, reportedAt: 1013)
        #expect(new.corrected(by: jump) == new)
        let nextVideo = Playback(player: video, duration: 300, elapsed: 0, rate: 1, reportedAt: 1000)
        #expect(nextVideo.corrected(by: jump) == nextVideo)
        let elsewhere = Playback(player: film, duration: 900, elapsed: 0, rate: 1, reportedAt: 1000)
        #expect(elsewhere.corrected(by: jump) == elsewhere)
        #expect(old.corrected(by: nil) == old)
    }

    @Test func `times read like in a video player`() {
        let english = Locale(identifier: "en_US")
        #expect(Clock.text(5.9, locale: english) == "0:05")
        #expect(Clock.text(754, locale: english) == "12:34")
        #expect(Clock.text(3723, locale: english) == "1:02:03")
        #expect(Clock.change(from: 60.9, to: 140.1, locale: english) == "+1:20")
        #expect(Clock.change(from: 60, to: 45, locale: english) == "−0:15")
        #expect(Clock.change(from: 60.2, to: 60.7, locale: english) == "+0:00")
    }
}

@Suite("Monitor messages")
struct DDCTests {
    @Test func `known messages`() {
        #expect(DDC.set(DDC.brightness, to: 50) == [0x84, 0x03, 0x10, 0x00, 0x32, 0x9A])
        #expect(DDC.get(DDC.brightness) == [0x82, 0x01, 0x10, 0xFD])
    }

    private func reply(current: UInt8, maximum: UInt8, code: UInt8 = 0x10) -> [UInt8] {
        let body: [UInt8] = [0x6E, 0x88, 0x02, 0x00, code, 0x00, 0x00, maximum, 0x00, current]
        return body + [body.reduce(0x50, ^)]
    }

    @Test func `replies are checked before they are trusted`() throws {
        let value = try #require(DDC.value(in: reply(current: 40, maximum: 100), for: DDC.brightness))
        #expect(value.current == 40 && value.maximum == 100)
        #expect(DDC.value(in: reply(current: 40, maximum: 100, code: 0x12), for: DDC.brightness) == nil)
        #expect(DDC.value(in: reply(current: 40, maximum: 0), for: DDC.brightness) == nil)
        var damaged = reply(current: 40, maximum: 100)
        damaged[9] = 41
        #expect(DDC.value(in: damaged, for: DDC.brightness) == nil)
        #expect(DDC.value(in: [], for: DDC.brightness) == nil)
        #expect(DDC.value(in: [UInt8](repeating: 0, count: 11), for: DDC.brightness) == nil)
    }
}

@Suite("Touch records")
struct ContactLayoutTests {
    @Test func `fields sit where the framework writes them`() {
        #expect(MemoryLayout<MTContact>.stride == 96)
        #expect(MemoryLayout<MTContact>.offset(of: \.state) == 20)
        #expect(MemoryLayout<MTContact>.offset(of: \.normalized) == 32)
        #expect(MemoryLayout<MTContact>.offset(of: \.majorAxis) == 60)
    }
}
