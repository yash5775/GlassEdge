import CMultitouch
import Testing
@testable import EdgeKit

@Suite("Seeking")
struct SeekTests {
    @Test func `the position moves on while playing`() {
        let playing = Playback(duration: 300, elapsed: 60, rate: 1, reportedAt: 1000)
        #expect(playing.position(at: 1010) == 70)
        #expect(playing.position(at: 9999) == 300)
        let paused = Playback(duration: 300, elapsed: 60, rate: 0, reportedAt: 1000)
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
