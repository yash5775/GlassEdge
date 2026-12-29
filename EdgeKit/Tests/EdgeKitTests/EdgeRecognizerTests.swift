import Testing
@testable import EdgeKit

private let left = 4.0, right = Fingers.width - 4, top = Fingers.height - 4, bottom = 4.0
private let midX = Fingers.width / 2, midY = Fingers.height / 2

@Suite("Slides")
struct SlideTests {
    @Test func `half the pad covers all sixteen steps at 2x`() {
        var f = Fingers()
        f.land(x: right, y: 15)
        f.move(dy: Fingers.height / 2 + 0.01)
        f.lift()
        #expect(f.steps(.volume, .up) == 16)
        #expect(f.allSteps == 16)
        #expect(f.began == [.volume])
        #expect(f.ended == [.volume])
    }

    @Test(arguments: [(0.5, 4), (1.0, 8), (2.0, 16), (3.0, 24)])
    func `sensitivity scales the steps`(sensitivity: Double, expected: Int) {
        var f = Fingers { $0.sensitivity = sensitivity }
        f.land(x: right, y: 15)
        f.move(dy: Fingers.height / 2 + 0.01)
        #expect(f.steps(.volume, .up) == expected)
    }

    @Test func `the left edge dims the screen`() {
        var f = Fingers()
        f.land(x: left, y: 60)
        f.move(dy: -20)
        #expect(f.steps(.brightness, .down) == 8)
        #expect(f.steps(.brightness, .up) == 0)
    }

    @Test func `sides can be swapped`() {
        var f = Fingers { $0.swapSides = true }
        f.land(x: left, y: 20)
        f.move(dy: 20)
        #expect(f.began == [.volume])
    }

    @Test func `the top edge runs left to right`() {
        var f = Fingers()
        f.land(x: midX, y: top)
        f.move(dx: 20)
        #expect(f.steps(.keyLight, .up) == 8)
        f.move(dx: -20)
        #expect(f.steps(.keyLight, .down) == 8)
    }

    @Test func `top and bottom can be swapped`() {
        var f = Fingers { $0.swapTopAndBottom = true }
        f.land(x: 40, y: 2)
        f.move(dx: 40)
        f.lift()
        #expect(f.events.contains(.slideBegan(.keyLight)))
        #expect(!f.events.contains(.slideBegan(.media)))

        var g = Fingers { $0.swapTopAndBottom = true }
        g.land(x: 40, y: 72)
        g.move(dx: 40)
        g.lift()
        #expect(g.events.contains(.slideBegan(.media)))
    }

    @Test(arguments: [(20.0, MediaCommand.previous), (61.0, .playPause), (100.0, .next)])
    func `media taps move to the top with it`(x: Double, command: MediaCommand) {
        var top = Fingers { $0.swapTopAndBottom = true }
        top.tap(x: x, y: 72)
        #expect(top.events.contains(.mediaTap(command)))

        var bottom = Fingers { $0.swapTopAndBottom = true }
        bottom.tap(x: x, y: 2)
        #expect(!bottom.events.contains(.mediaTap(command)))
    }

    @Test func `switching media off leaves the swapped keyboard light on`() {
        var f = Fingers { $0.swapTopAndBottom = true; $0.mediaSlide = .off; $0.usesMediaButtons = false }
        f.land(x: 40, y: 2)
        f.move(dx: 40)
        #expect(f.events.contains(.slideBegan(.keyLight)))

        var g = Fingers { $0.swapTopAndBottom = true; $0.mediaSlide = .off; $0.usesMediaButtons = false }
        g.land(x: 40, y: 72)
        g.move(dx: 40)
        #expect(g.events.isEmpty)
    }

    @Test(arguments: [false, true])
    func `volume and brightness switch off separately, on whichever side they are`(isSwapped: Bool) {
        func slide(x: Double, _ configure: (inout EdgeConfig) -> Void) -> [EdgeEvent] {
            var f = Fingers { $0.swapSides = isSwapped; configure(&$0) }
            f.land(x: x, y: 30)
            f.move(dy: 20)
            f.lift()
            return f.events
        }
        let volume = isSwapped ? 2.0 : 120.0, brightness = isSwapped ? 120.0 : 2.0

        #expect(slide(x: volume) { $0.usesVolumeEdge = false }.isEmpty)
        #expect(slide(x: brightness) { $0.usesVolumeEdge = false }.contains(.slideBegan(.brightness)))
        #expect(slide(x: brightness) { $0.usesBrightnessEdge = false }.isEmpty)
        #expect(slide(x: volume) { $0.usesBrightnessEdge = false }.contains(.slideBegan(.volume)))
    }

    @Test func `the first step comes as soon as the slide is recognized`() {
        var f = Fingers()
        f.land(x: right, y: 20)
        f.move(dy: 2.6)
        #expect(f.steps(.volume, .up) == 1)
    }

    @Test func `turning around steps back`() {
        var f = Fingers()
        f.land(x: right, y: 20)
        f.move(dy: 20)
        f.move(dy: -20)
        #expect(f.steps(.volume, .up) == 8)
        #expect(f.steps(.volume, .down) == 8)
    }

    @Test func `a slide may wander off its edge`() {
        var f = Fingers()
        f.land(x: right, y: 10)
        f.move(dy: 10)
        f.move(dx: -30, dy: 27.1)
        #expect(f.steps(.volume, .up) == 16)
        #expect(f.ended.isEmpty)
    }

    @Test func `one slide follows another`() {
        var f = Fingers()
        for _ in 0..<2 {
            f.land(x: right, y: 20)
            f.move(dy: 10)
            f.lift()
            f.hold(0.05)
        }
        #expect(f.began == [.volume, .volume])
        #expect(f.ended == [.volume, .volume])
    }

    @Test func `the direction decides where two edges meet`() {
        var up = Fingers()
        up.land(x: right, y: bottom)
        up.move(dy: 15)
        #expect(up.began == [.volume])

        var across = Fingers()
        across.land(x: right, y: bottom)
        across.move(dx: -15)
        #expect(across.began == [.media])
    }

    @Test func `the active area limits where a slide starts`() {
        var high = Fingers { $0.activeArea = 0.5 }
        high.land(x: right, y: midY + 5)
        high.move(dy: 15)
        #expect(high.began.isEmpty)

        var low = Fingers { $0.activeArea = 0.5 }
        low.land(x: right, y: midY - 5)
        low.move(dy: 30)
        #expect(low.began == [.volume])
    }

    @Test func `a lost device ends the slide`() {
        var f = Fingers()
        f.land(x: right, y: 20)
        f.move(dy: 10)
        #expect(f.recognizer.cancel() == [.slideEnded(.volume)])
        #expect(f.recognizer.cancel().isEmpty)
    }
}

@Suite("Quarter steps")
struct FineTests {
    @Test func `Shift and Option split each step into four`() {
        var f = Fingers()
        f.keys = [.shift, .option]
        f.land(x: right, y: 20)
        f.move(dy: 20)
        #expect(f.steps(.volume, .up) == 34)
        #expect(f.hasFineSteps)
    }

    @Test func `one of the two keys is not enough`() {
        var f = Fingers()
        f.keys = [.option]
        f.land(x: right, y: 20)
        f.move(dy: 20)
        #expect(f.steps(.volume, .up) == 8)
        #expect(!f.hasFineSteps)
    }

    @Test func `fine control can be switched off`() {
        var f = Fingers { $0.fineControl = false }
        f.keys = [.shift, .option]
        f.land(x: right, y: 20)
        f.move(dy: 20)
        #expect(!f.hasFineSteps)
    }

    @Test func `precise sliding needs no keys`() {
        var f = Fingers { $0.alwaysFine = true }
        f.land(x: right, y: 20)
        f.move(dy: 20)
        #expect(f.steps(.volume, .up) == 34)
        #expect(f.hasFineSteps)
    }
}

@Suite("Leaving other touches alone")
struct RejectionTests {
    @Test func `pointing from the middle does nothing`() {
        var f = Fingers()
        f.land(x: midX, y: midY)
        f.move(dx: 55, dy: 30)
        f.lift()
        #expect(f.events.isEmpty)
    }

    @Test(arguments: [(-20.0, 0.0), (-20.0, 20.0), (-15.0, -15.0)])
    func `moving inward from an edge does nothing`(dx: Double, dy: Double) {
        var f = Fingers()
        f.land(x: right, y: midY)
        f.move(dx: dx, dy: dy)
        f.lift()
        #expect(f.began.isEmpty)
    }

    @Test func `two fingers landing together scroll`() {
        var f = Fingers()
        f.land(1, x: right, y: 20)
        f.land(2, x: right - 20, y: 20)
        for _ in 0..<20 {
            f.move(1, dy: 1, over: 0.01)
            f.move(2, dy: 1, over: 0.01)
        }
        f.lift()
        #expect(f.began.isEmpty)
    }

    @Test func `a second finger ends the slide until both lift`() {
        var f = Fingers()
        f.land(1, x: right, y: 20)
        f.move(1, dy: 10)
        f.land(2, x: midX, y: midY)
        #expect(f.ended == [.volume])
        let steps = f.allSteps
        f.move(1, dy: 10)
        #expect(f.allSteps == steps)
        f.lift()
        f.hold(0.05)
        f.land(1, x: right, y: 20)
        f.move(1, dy: 10)
        #expect(f.began == [.volume, .volume])
    }

    @Test func `a resting thumb doesn't get in the way`() {
        var f = Fingers()
        f.land(1, x: midX, y: 14)
        f.hold(0.5)
        f.land(2, x: right, y: 20)
        f.move(2, dy: 20)
        f.lift(2)
        #expect(f.steps(.volume, .up) == 8)
    }

    @Test func `the edge ignores a finger that lands while another is pointing`() {
        var f = Fingers()
        f.land(1, x: midX, y: midY)
        f.move(1, dx: 20)
        f.land(2, x: right, y: 20)
        f.move(2, dy: 20)
        #expect(f.began.isEmpty)
    }

    @Test func `a finger that paused and points again still counts as pointing`() {
        var f = Fingers()
        f.land(1, x: midX, y: midY)
        f.hold(0.5)
        f.move(1, dx: 20, over: 0.1)
        f.land(2, x: right, y: 20)
        f.move(2, dy: 20)
        #expect(f.began.isEmpty)
    }

    @Test func `a thumb that rests and then drifts does nothing`() {
        var f = Fingers()
        f.land(x: midX, y: bottom)
        f.hold(1)
        f.move(dx: 20)
        f.lift()
        #expect(f.began.isEmpty)
        #expect(f.commands.isEmpty)
    }

    @Test func `palms are ignored`() {
        var f = Fingers()
        f.land(x: right, y: 20, diameter: 28)
        f.move(dy: 30)
        f.lift()
        #expect(f.events.isEmpty)
    }

    @Test func `edges can wait for a modifier key`() {
        var bare = Fingers { $0.requiresModifier = true }
        bare.land(x: right, y: 20)
        bare.move(dy: 20)
        #expect(bare.began.isEmpty)

        for keys in [HeldKeys.function, .option] {
            var held = Fingers { $0.requiresModifier = true }
            held.keys = keys
            held.land(x: right, y: 20)
            held.move(dy: 20)
            #expect(held.began == [.volume])
            held.keys = []
            held.move(dy: 5)
            #expect(held.ended == [.volume])
        }
    }

    @Test func `switched-off edges stay quiet`() {
        var f = Fingers {
            $0.usesKeyLightEdge = false
            $0.mediaSlide = .off
            $0.usesMediaButtons = false
            $0.corners = []
        }
        f.land(x: midX, y: top)
        f.move(dx: 20)
        f.lift()
        f.land(x: midX, y: bottom)
        f.move(dx: 20)
        f.lift()
        f.tap(x: midX, y: bottom)
        f.tap(x: midX, y: bottom)
        #expect(f.events.isEmpty)
    }
}

@Suite("While typing")
struct TypingTests {
    @Test func `slides, taps and corners do nothing`() {
        var f = Fingers()
        f.isTyping = true
        f.land(x: right, y: 20)
        f.move(dy: 30)
        f.lift()
        f.tap(x: midX, y: bottom)
        f.tap(x: right, y: top)
        f.tap(x: right, y: top)
        #expect(f.events.isEmpty)
    }

    @Test func `a thumb that was on an edge before the first key doesn't slide`() {
        var f = Fingers()
        f.land(x: midX, y: bottom)
        f.isTyping = true
        f.hold(0.05)
        f.move(dx: 20)
        #expect(f.began.isEmpty)
        // Still the same thumb, after the typing has stopped.
        f.isTyping = false
        f.move(dx: 20)
        f.lift()
        #expect(f.began.isEmpty)
        #expect(f.commands.isEmpty)
    }

    @Test func `a palm that stays down afterwards does nothing until it lifts`() {
        var f = Fingers()
        f.isTyping = true
        f.land(x: right, y: 20)
        f.isTyping = false
        f.hold(1)
        f.move(dy: 30)
        #expect(f.events.isEmpty)

        f.lift()
        f.land(x: right, y: 20)
        f.move(dy: 20)
        #expect(f.began == [.volume])
    }

    @Test func `a key ends a slide, once`() {
        var f = Fingers()
        f.land(x: right, y: 15)
        f.move(dy: 20)
        let steps = f.allSteps
        f.isTyping = true
        f.move(dy: 20)
        f.isTyping = false
        f.move(dy: 10)
        f.lift()
        #expect(f.allSteps == steps)
        #expect(f.began == [.volume])
        #expect(f.ended == [.volume])
    }

    @Test func `two taps with a key in between are not a double-tap`() {
        var f = Fingers()
        f.tap(x: right, y: top)
        f.isTyping = true
        f.hold(0.02)
        f.isTyping = false
        f.tap(x: right, y: top)
        #expect(f.cornerTaps == [.cornerTap(.topRight, count: 1), .cornerTap(.topRight, count: 1)])
    }

    @Test func `two fingers don't slide either`() {
        var f = Fingers { $0.slidesWithTwoFingers = true }
        f.isTyping = true
        f.land(1, x: right, y: 20)
        f.land(2, x: right - 20, y: 20)
        f.moveTogether([1, 2], dy: 20)
        f.lift()
        #expect(f.events.isEmpty)
    }
}

@Suite("Two fingers")
struct TwoFingerTests {
    /// Moves fingers 1 and 2 side by side, in the same frames.
    private func slide(_ f: inout Fingers, dx: Double = 0, dy: Double = 0) {
        f.moveTogether([1, 2], dx: dx, dy: dy)
    }

    private func pair(_ x: Double, _ y: Double, _ x2: Double, _ y2: Double) -> Fingers {
        var f = Fingers { $0.slidesWithTwoFingers = true }
        f.land(1, x: x, y: y)
        f.land(2, x: x2, y: y2)
        return f
    }

    @Test func `two fingers on an edge slide it`() {
        var f = pair(right, 20, right - 20, 20)
        slide(&f, dy: 20)
        #expect(f.steps(.volume, .up) == 8)
        f.lift()
        #expect(f.ended == [.volume])
    }

    @Test func `it doesn't matter which finger lands first`() {
        var f = pair(right - 20, 20, right, 20)
        slide(&f, dy: -10)
        #expect(f.steps(.volume, .down) == 4)
    }

    @Test func `the top edge takes them side by side`() {
        var f = pair(40, 72, 58, 72)
        slide(&f, dx: 20)
        #expect(f.began == [.keyLight])
    }

    @Test func `one finger no longer slides`() {
        var f = Fingers { $0.slidesWithTwoFingers = true }
        f.land(x: right, y: 20)
        f.move(dy: 30)
        f.lift()
        #expect(f.began.isEmpty)
    }

    @Test func `corners still take taps with one finger`() {
        var f = Fingers { $0.slidesWithTwoFingers = true }
        f.tap(x: 118, y: 70)
        f.tap(x: 118, y: 70)
        #expect(f.cornerTaps.last == .cornerTap(.topRight, count: 2))
    }

    @Test func `scrolling away from the edges is left alone`() {
        var f = pair(50, 20, 70, 20)
        slide(&f, dy: 30)
        #expect(f.events.isEmpty)
    }

    @Test func `swiping in from the edge is left alone`() {
        var f = pair(right, 30, right - 20, 30)
        slide(&f, dx: -30)
        #expect(f.began.isEmpty)
    }

    @Test func `zooming is left alone`() {
        var f = pair(right, 30, right - 20, 30)
        for _ in 0..<20 {
            f.move(1, dy: 2, over: 0.01)
            f.move(2, dy: -0.5, over: 0.01)
        }
        #expect(f.began.isEmpty)
    }

    @Test func `lifting one finger ends the slide`() {
        var f = pair(right, 20, right - 20, 20)
        slide(&f, dy: 10)
        f.lift(2)
        #expect(f.ended == [.volume])
        let steps = f.allSteps
        f.move(1, dy: 20)
        #expect(f.allSteps == steps)
        f.lift()
        f.hold(0.05)
        f.land(1, x: right, y: 20)
        f.land(2, x: right - 20, y: 20)
        slide(&f, dy: 10)
        #expect(f.began == [.volume, .volume])
    }

    @Test func `a third finger ends it`() {
        var f = pair(right, 20, right - 20, 20)
        slide(&f, dy: 10)
        f.land(3, x: midX, y: 20)
        #expect(f.ended == [.volume])
    }

    @Test func `a second finger that comes later doesn't count`() {
        var f = Fingers { $0.slidesWithTwoFingers = true }
        f.land(1, x: right, y: 20)
        f.hold(0.25)
        f.land(2, x: right - 20, y: 20)
        slide(&f, dy: 20)
        #expect(f.began.isEmpty)
    }

    @Test func `a click ends the wait`() {
        var f = pair(right, 20, right - 20, 20)
        f.press()
        slide(&f, dy: 20)
        #expect(f.began.isEmpty)
    }
}

@Suite("Corners")
struct CornerTests {
    @Test func `two taps count as a double-tap`() {
        var f = Fingers()
        f.tap(x: right, y: top)
        f.hold(0.1)
        f.tap(x: right, y: top)
        #expect(f.cornerTaps == [.cornerTap(.topRight, count: 1), .cornerTap(.topRight, count: 2)])
    }

    @Test func `slow taps don't`() {
        var f = Fingers()
        f.tap(x: right, y: top)
        f.hold(1)
        f.tap(x: right, y: top)
        #expect(f.cornerTaps == [.cornerTap(.topRight, count: 1), .cornerTap(.topRight, count: 1)])
    }

    @Test func `a third tap starts over`() {
        var f = Fingers()
        for _ in 0..<3 {
            f.tap(x: right, y: top)
            f.hold(0.1)
        }
        #expect(f.cornerTaps.last == .cornerTap(.topRight, count: 1))
    }

    @Test func `taps in different corners don't add up`() {
        var f = Fingers { $0.corners = Set(Corner.allCases) }
        f.tap(x: right, y: top)
        f.tap(x: left, y: top)
        #expect(f.cornerTaps == [.cornerTap(.topRight, count: 1), .cornerTap(.topLeft, count: 1)])
    }

    @Test func `corners without an action stay quiet`() {
        var f = Fingers()
        f.tap(x: left, y: top)
        f.tap(x: left, y: top)
        #expect(f.cornerTaps.isEmpty)
    }

    @Test func `pressing and holding is not a tap`() {
        var f = Fingers()
        f.land(x: right, y: top)
        f.hold(0.5)
        f.lift()
        #expect(f.cornerTaps.isEmpty)
    }
}

@Suite("Media edge")
struct MediaTests {
    @Test func `dragging scrubs by pad widths`() throws {
        var f = Fingers()
        f.land(x: 30, y: bottom)
        f.move(dx: 61)
        #expect(f.began == [.media])
        #expect(abs(try #require(f.lastScrub) - 0.5) < 0.001)
        f.move(dx: -61)
        #expect(abs(try #require(f.lastScrub)) < 0.001)
    }

    @Test func `one swipe skips one track`() {
        var f = Fingers { $0.mediaSlide = .skip }
        f.land(x: 30, y: bottom)
        f.move(dx: 80)
        f.lift()
        f.hold(0.05)
        f.land(x: 90, y: bottom)
        f.move(dx: -30)
        #expect(f.commands == [.next, .previous])
    }

    @Test(arguments: [0.5, 0.75, 2.0, 3.0])
    func `a short swipe is enough at any sensitivity`(sensitivity: Double) {
        var f = Fingers { $0.mediaSlide = .skip; $0.sensitivity = sensitivity }
        f.land(x: 60, y: bottom)
        f.move(dx: 9)
        f.lift()
        f.hold(0.05)
        f.land(x: 60, y: bottom)
        f.move(dx: -9)
        f.lift()
        #expect(f.commands == [.next, .previous])
    }

    @Test(arguments: [0.5, 3.0])
    func `a finger that only drifts skips nothing`(sensitivity: Double) {
        var f = Fingers { $0.mediaSlide = .skip; $0.sensitivity = sensitivity }
        f.land(x: 30, y: bottom)
        f.move(dx: 6)
        f.lift()
        #expect(f.commands.isEmpty)
    }

    @Test(arguments: [(20.0, MediaCommand.previous), (61.0, .playPause), (100.0, .next)])
    func `taps depend on where they land`(x: Double, command: MediaCommand) {
        var f = Fingers()
        f.tap(x: x, y: bottom)
        #expect(f.commands == [command])
    }

    @Test func `pressing the pad clicks instead`() {
        var f = Fingers()
        f.land(x: midX, y: bottom)
        f.press()
        f.lift()
        f.land(x: right, y: top)
        f.press()
        f.lift()
        #expect(f.commands.isEmpty)
        #expect(f.cornerTaps.isEmpty)
    }

    @Test func `a tap right after pointing is a click`() {
        var f = Fingers()
        f.land(x: midX, y: midY)
        f.move(dy: -30)
        f.lift()
        f.hold(0.3)
        f.tap(x: midX, y: bottom)
        #expect(f.commands.isEmpty)
        f.hold(1)
        f.tap(x: midX, y: bottom)
        #expect(f.commands == [.playPause])
    }

    @Test func `a thumb that taps while a finger rests is clicking`() {
        var f = Fingers()
        f.land(1, x: midX, y: midY)
        f.hold(1.2)
        f.land(2, x: midX, y: bottom)
        f.hold(0.05)
        f.lift(2)
        #expect(f.commands.isEmpty)
    }

    @Test func `play can ask for a double-tap`() {
        var f = Fingers { $0.doubleTapToPlay = true }
        f.tap(x: midX, y: bottom)
        #expect(f.commands.isEmpty)
        f.hold(0.1)
        f.tap(x: midX, y: bottom)
        #expect(f.commands == [.playPause])
    }

    @Test(arguments: [EdgeConfig.MediaSlide.seek, .skip, .off])
    func `the buttons work whatever a slide does`(slide: EdgeConfig.MediaSlide) {
        var f = Fingers { $0.mediaSlide = slide }
        for x in [20, midX, 100] {
            f.tap(x: x, y: bottom)
            f.hold(1)
        }
        #expect(f.commands == [.previous, .playPause, .next])
    }

    @Test(arguments: [false, true])
    func `without its slide the edge only takes taps`(takesTwoFingers: Bool) {
        var f = Fingers { $0.mediaSlide = .off; $0.slidesWithTwoFingers = takesTwoFingers }
        f.land(1, x: 30, y: bottom)
        if takesTwoFingers { f.land(2, x: 50, y: bottom) }
        f.moveTogether([1, 2], dx: 50)
        f.lift()
        #expect(f.began.isEmpty)
        #expect(f.commands.isEmpty)

        f.hold(1)
        f.tap(x: 100, y: bottom)
        #expect(f.commands == [.next])
    }

    @Test func `without its buttons the edge only slides`() throws {
        var f = Fingers { $0.usesMediaButtons = false }
        for x in [20, midX, midX, 100] { f.tap(x: x, y: bottom) }
        #expect(f.commands.isEmpty)

        f.land(x: 30, y: bottom)
        f.move(dx: 61)
        #expect(f.began == [.media])
        #expect(abs(try #require(f.lastScrub) - 0.5) < 0.001)
    }

    @Test(arguments: [false, true])
    func `the buttons can be on the other edge than the slide`(isSwapped: Bool) throws {
        let slideEdge = isSwapped ? top : bottom, buttonsEdge = isSwapped ? bottom : top
        var f = Fingers { $0.splitsMedia = true; $0.swapTopAndBottom = isSwapped; $0.usesKeyLightEdge = false }
        for x in [20, midX, 100] {
            f.tap(x: x, y: buttonsEdge)
            f.hold(1)
        }
        #expect(f.commands == [.previous, .playPause, .next])

        // Each edge does only its own part.
        for x in [20, midX, 100] {
            f.tap(x: x, y: slideEdge)
            f.hold(1)
        }
        f.land(x: 30, y: buttonsEdge)
        f.move(dx: 40)
        f.lift()
        #expect(f.commands.count == 3)
        #expect(f.began.isEmpty)

        f.hold(1)
        f.land(x: 30, y: slideEdge)
        f.move(dx: 61)
        #expect(f.began == [.media])
        #expect(abs(try #require(f.lastScrub) - 0.5) < 0.001)
    }

    @Test func `the buttons share an edge with the keyboard light`() {
        var f = Fingers { $0.splitsMedia = true }
        f.land(x: 30, y: top)
        f.move(dx: 40)
        f.lift()
        #expect(f.began == [.keyLight])
        #expect(f.commands.isEmpty)

        f.hold(1)
        f.tap(x: 100, y: top)
        #expect(f.commands == [.next])
        #expect(f.began == [.keyLight])
    }

    @Test func `without the media slide, the side edge still starts in the corner`() {
        var f = Fingers { $0.mediaSlide = .off }
        f.land(x: right, y: bottom)
        f.move(dy: 15)
        #expect(f.began == [.volume])
    }
}

@Suite("Magic Mouse")
struct MouseTests {
    @Test func `the sides work like the pad's`() {
        var f = Fingers(.mouse)
        f.land(x: 48, y: 30)
        f.move(dy: 30)
        #expect(f.began == [.volume])
        #expect(f.steps(.volume, .up) == 10)
    }

    @Test func `nothing else does`() {
        var f = Fingers(.mouse) { $0.corners = Set(Corner.allCases) }
        f.land(x: 25, y: 86)
        f.move(dx: 15)
        f.lift()
        f.tap(x: 25, y: 3)
        f.tap(x: 49, y: 88)
        f.tap(x: 49, y: 88)
        #expect(f.began.isEmpty)
        #expect(f.commands.isEmpty)
        #expect(f.cornerTaps.isEmpty)
    }
}
