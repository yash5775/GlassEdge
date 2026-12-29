import CoreGraphics
import Testing
@testable import EdgeKit

private let area = CGRect(x: 0, y: 32, width: 1470, height: 924)
private let current = CGRect(x: 200, y: 200, width: 800, height: 600)

@Suite("Window layout")
struct WindowLayoutTests {
    private func frame(_ target: WindowTarget, margin: CGFloat = 8) -> CGRect {
        WindowLayout.frame(for: target, in: area, margin: margin, current: current)
    }

    @Test func `halves fill the display without a margin`() {
        #expect(frame(.leftHalf, margin: 0) == CGRect(x: 0, y: 32, width: 735, height: 924))
        #expect(frame(.rightHalf, margin: 0) == CGRect(x: 735, y: 32, width: 735, height: 924))
    }

    @Test func `margins are even around and between windows`() {
        let left = frame(.leftHalf), right = frame(.rightHalf)
        #expect(left.minX == 8 && left.minY == 40 && left.maxY == 948)
        #expect(right.maxX == 1462)
        #expect(right.minX - left.maxX == 8)
    }

    @Test(arguments: WindowTarget.allCases)
    func `every target stays inside the display`(target: WindowTarget) {
        #expect(area.contains(frame(target)))
        #expect(area.contains(frame(target, margin: 0)))
    }

    @Test func `thirds line up with two thirds`() {
        #expect(frame(.leftTwoThirds).maxX == frame(.centerThird).maxX)
        #expect(frame(.rightTwoThirds).minX == frame(.centerThird).minX)
    }

    @Test func `centering keeps the size`() {
        #expect(frame(.center).size == current.size)
        #expect(abs(frame(.center).midX - area.midX) <= 1)
    }

    @Test func `a tiled window moves on to the next display`() {
        let other = CGRect(x: 1470, y: 0, width: 1920, height: 1080)
        let tiled = frame(.rightHalf)
        let next = WindowLayout.destination(for: .rightHalf, current: tiled, area: area, others: [other], margin: 8)
        #expect(next.target == .leftHalf && next.area == other)

        let first = WindowLayout.destination(for: .rightHalf, current: current, area: area, others: [other], margin: 8)
        #expect(first.target == .rightHalf && first.area == area)

        let last = WindowLayout.destination(for: .leftHalf, current: frame(.leftHalf), area: area, others: [other], margin: 8)
        #expect(last.target == .leftHalf && last.area == area)
    }

    @Test func `a dragged window gets its size back under the pointer`() {
        // Pulled out of the top right corner, 20 points to the left and 10 down.
        let dragged = frame(.topRight).offsetBy(dx: -20, dy: 10)
        for share in [0.1, 0.5, 0.9] {
            let grab = dragged.width * share
            let restored = WindowLayout.frame(restoring: current.size, of: dragged, grabbedAt: grab)
            #expect(restored.size == current.size && restored.minY == dragged.minY)
            #expect(abs(restored.minX + current.width * share - (dragged.minX + grab)) <= 1)
        }
    }

    @Test func `fitting moves a window only as far as it has to`() {
        #expect(WindowLayout.fit(current, in: area) == current.origin)
        #expect(WindowLayout.fit(current.offsetBy(dx: 600, dy: 300), in: area) == CGPoint(x: 670, y: 356))
        #expect(WindowLayout.fit(CGRect(x: 90, y: 90, width: 2000, height: 2000), in: area) == area.origin)
    }

    @Test func `windows make room for a strip at the top`() {
        let area = CGRect(x: 0, y: 32, width: 1470, height: 924), strip = CGRect(x: 531, y: 0, width: 408, height: 64)
        func cleared(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) -> CGRect? {
            WindowLayout.frame(CGRect(x: x, y: y, width: width, height: height), clearing: strip, in: area)
        }
        // One that fills the display gets lower, and keeps its lower edge.
        #expect(cleared(0, 32, 1470, 924) == CGRect(x: 0, y: 64, width: 1470, height: 892))
        // So does the upper half, or it would cover the lower one.
        #expect(cleared(8, 40, 1454, 450) == CGRect(x: 8, y: 64, width: 1454, height: 426))
        // A small one only moves.
        #expect(cleared(400, 50, 600, 300) == CGRect(x: 400, y: 64, width: 600, height: 300))
        // Beside it, below it, and on another display.
        #expect(cleared(0, 40, 500, 500) == nil)
        #expect(cleared(400, 64, 600, 300) == nil)
        #expect(cleared(1470, 0, 1920, 1080) == nil)
    }

    @Test func `a window that gets smaller stays under the pointer`() {
        let small = CGSize(width: 230, height: 320)
        let filled = frame(.fill)
        for grab in [0, 700, filled.width] {
            let restored = WindowLayout.frame(restoring: small, of: filled, grabbedAt: grab)
            #expect(restored.minX - 1 <= filled.minX + grab && filled.minX + grab <= restored.maxX + 1)
        }
    }
}

@Suite("Two-finger swipes")
struct SwipeTests {
    private func direction(_ dx: CGFloat, _ dy: CGFloat, diagonals: Bool = true) -> SwipeTracker.Direction? {
        var tracker = SwipeTracker(allowsDiagonals: diagonals)
        for _ in 0..<10 { tracker.add(dx: dx / 10, dy: dy / 10) }
        return tracker.direction
    }

    @Test func `eight directions`() {
        #expect(direction(0, 80) == .up)
        #expect(direction(0, -80) == .down)
        #expect(direction(-80, 0) == .left)
        #expect(direction(80, 0) == .right)
        #expect(direction(60, 60) == .upRight)
        #expect(direction(-60, 60) == .upLeft)
        #expect(direction(60, -60) == .downRight)
        #expect(direction(-60, -60) == .downLeft)
        #expect(direction(25, 80) == .up)
    }

    @Test func `four on the Dock`() {
        #expect(direction(60, 50, diagonals: false) == .right)
        #expect(direction(-50, -60, diagonals: false) == .down)
    }

    @Test func `small movements choose nothing`() {
        #expect(direction(20, 20) == nil)
    }

    @Test func `sliding back cancels, however long the swipe was`() {
        var tracker = SwipeTracker(allowsDiagonals: true)
        for _ in 0..<50 { tracker.add(dx: 0, dy: 20) }
        #expect(tracker.direction == .up)
        for _ in 0..<3 { tracker.add(dx: 0, dy: -20) }
        #expect(tracker.direction == nil)
    }

    @Test func `the direction doesn't flicker on a border`() {
        var tracker = SwipeTracker(allowsDiagonals: true)
        tracker.add(dx: 0, dy: 80)
        tracker.add(dx: 45, dy: 0)
        #expect(tracker.direction == .up)
        tracker.add(dx: 30, dy: 0)
        #expect(tracker.direction == .upRight)
    }
}

@Suite("Shared dividers")
struct DividerTests {
    private let left = WindowInfo(id: 1, owner: 10, frame: CGRect(x: 8, y: 40, width: 700, height: 900))
    private let right = WindowInfo(id: 2, owner: 20, frame: CGRect(x: 716, y: 40, width: 700, height: 900))

    @Test func `found between windows, and only there`() throws {
        let divider = try #require(Divider.find(at: CGPoint(x: 710, y: 400), in: [left, right]))
        #expect(divider.axis == .vertical && divider.leading == left && divider.trailing == right)
        #expect(Divider.find(at: CGPoint(x: 690, y: 400), in: [left, right]) == nil)
        #expect(Divider.find(at: CGPoint(x: 710, y: 10), in: [left, right]) == nil)
    }

    @Test func `a window in front hides it`() {
        let front = WindowInfo(id: 3, owner: 30, frame: CGRect(x: 600, y: 300, width: 300, height: 300))
        #expect(Divider.find(at: CGPoint(x: 710, y: 400), in: [front, left, right]) == nil)
        #expect(Divider.find(at: CGPoint(x: 710, y: 700), in: [front, left, right]) != nil)
    }

    @Test func `distant windows share nothing`() {
        var far = right
        far.frame.origin.x += 40
        #expect(Divider.find(at: CGPoint(x: 712, y: 400), in: [left, far]) == nil)
    }

    @Test func `the neighbor keeps the gap and its far side`() throws {
        let divider = try #require(Divider.find(at: CGPoint(x: 710, y: 400), in: [left, right]))
        let wider = CGRect(x: 8, y: 40, width: 800, height: 900)
        #expect(divider.neighborFrame(afterResizing: 1, to: wider) == CGRect(x: 816, y: 40, width: 600, height: 900))
        let pushed = CGRect(x: 516, y: 40, width: 900, height: 900)
        #expect(divider.neighborFrame(afterResizing: 2, to: pushed) == CGRect(x: 8, y: 40, width: 500, height: 900))
    }

    @Test func `moving a window leaves the neighbor alone`() throws {
        let divider = try #require(Divider.find(at: CGPoint(x: 710, y: 400), in: [left, right]))
        #expect(divider.neighborFrame(afterResizing: 1, to: left.frame.offsetBy(dx: 30, dy: 0)) == nil)
        #expect(divider.neighborFrame(afterResizing: 1, to: left.frame) == nil)
    }

    @Test func `the neighbor is never squeezed away`() throws {
        let divider = try #require(Divider.find(at: CGPoint(x: 710, y: 400), in: [left, right]))
        let huge = CGRect(x: 8, y: 40, width: 1400, height: 900)
        #expect(try #require(divider.neighborFrame(afterResizing: 1, to: huge)).width == 120)
    }

    @Test func `stacked windows work too`() throws {
        let above = WindowInfo(id: 1, owner: 10, frame: CGRect(x: 0, y: 40, width: 800, height: 400))
        let below = WindowInfo(id: 2, owner: 20, frame: CGRect(x: 0, y: 440, width: 800, height: 400))
        let divider = try #require(Divider.find(at: CGPoint(x: 300, y: 441), in: [above, below]))
        #expect(divider.axis == .horizontal)
        let taller = CGRect(x: 0, y: 40, width: 800, height: 500)
        #expect(divider.neighborFrame(afterResizing: 1, to: taller) == CGRect(x: 0, y: 540, width: 800, height: 300))
    }
}
