import CMultitouch
import Foundation
import Testing
@testable import EdgeKit

@Suite("Seeking")
struct SeekTests {
    private let video = MediaPlayer(process: 10, bundle: "com.apple.WebKit.GPU", app: "com.apple.Safari")
    private let film = MediaPlayer(process: 20, bundle: "com.colliderli.iina")

    @Test func `the position moves on while playing`() {
        let playing = Playback(player: video, duration: 300, elapsed: 60, rate: 1, reportedAt: 1000)
        #expect(playing.position(at: 1010) == 70)
        #expect(playing.position(at: 9999) == 300)
        let paused = Playback(player: video, duration: 300, elapsed: 60, rate: 0, reportedAt: 1000)
        #expect(paused.position(at: 1010) == 60)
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
        #expect(Playback.pick(from: [paused, playing], front: "com.apple.Safari") == playing)
        #expect(Playback.pick(from: [paused, playing], front: "com.apple.finder") == playing)
        #expect(Playback.pick(from: [paused, playing], front: "com.colliderli.iina") == paused)
        #expect(Playback.pick(from: [playing, paused], front: "com.colliderli.iina") == playing)
        #expect(Playback.pick(from: [], front: "com.apple.Safari") == nil)
    }

    @Test func `when everything is paused, the app in front counts`() {
        let active = Playback(player: film, duration: 2600, elapsed: 1588, rate: 0, reportedAt: 1000)
        let other = Playback(player: video, duration: 900, elapsed: 60, rate: 0, reportedAt: 1000)
        #expect(Playback.pick(from: [active, other], front: "com.apple.Safari") == other)
        #expect(Playback.pick(from: [active, other], front: "com.apple.finder") == active)
        #expect(Playback.pick(from: [active, other], front: nil) == active)
    }

    @Test func `a jump counts until the player reports it`() {
        let jump = Playback(player: video, duration: 900, elapsed: 500, rate: 1, reportedAt: 1010)
        let old = Playback(player: video, duration: 900, elapsed: 60, rate: 1, reportedAt: 1000)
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

    @Test(arguments: [2, 4, 8, 16]) func `a speed travels in the fraction of a second`(speed: Int) {
        let position = SpeedSignal.position(near: 7384.96, speed: speed)
        #expect(Int(position) == 7384)
        // What the extension does with it. Chrome rounds positions to a millionth of a second.
        let arrived = (position * 1_000_000).rounded() / 1_000_000
        #expect(abs(arrived.truncatingRemainder(dividingBy: 1) * 1000 - 0.37 - Double(speed)) < 0.005)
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
