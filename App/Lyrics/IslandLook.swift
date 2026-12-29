import AppKit

/// The measurements of the island, for one display.
struct IslandLook {
    enum Stage {
        /// Just the notch, or nothing where there is none.
        case hidden
        /// The cover and the sound bars beside the camera, while a song has no words to show right now.
        case rest
        /// The words that are sung now.
        case words
        /// All words.
        case page
    }

    /// How much room the words take while they're sung.
    enum Size: String, Codable, CaseIterable {
        /// Two lines, no wider than the cover and the sound bars beside the camera.
        case small
        /// Only the line that is sung.
        case oneLine
        /// The next one is close below it.
        case twoLines
        /// Two lines too, in larger type and with more room around them.
        case large
    }

    /// How the colors of the cover look behind the words that are sung. The page always has soft ones.
    enum Colors: String, Codable, CaseIterable {
        /// Black at the top, and soft colors that rise out of it.
        case dark
        /// Soft colors up to the edge of the display.
        case soft
        /// Strong ones.
        case bright
    }

    struct Spot {
        var origin: CGPoint
        var scale: CGFloat = 1
    }

    struct Place {
        var shape: IslandShape
        var cover: Spot
        var bars: Spot

        /// The middle of the handle at the lower edge.
        var handle: CGPoint { CGPoint(x: IslandView.width / 2, y: shape.height - 7.5) }

        /// Something on the way to another place. 0 is still here, 1 is there.
        func mixed(with other: Place, by share: CGFloat) -> Place {
            func mix(_ one: CGFloat, _ two: CGFloat) -> CGFloat { one + (two - one) * share }
            func mix(_ one: Spot, _ two: Spot) -> Spot {
                Spot(
                    origin: CGPoint(x: mix(one.origin.x, two.origin.x), y: mix(one.origin.y, two.origin.y)),
                    scale: mix(one.scale, two.scale)
                )
            }
            return Place(
                shape: IslandShape(
                    width: mix(shape.width, other.shape.width), height: mix(shape.height, other.shape.height),
                    radius: mix(shape.radius, other.shape.radius), ear: mix(shape.ear, other.shape.ear)
                ),
                cover: mix(cover, other.cover), bars: mix(bars, other.bars)
            )
        }
    }

    /// `nil` for displays without one.
    let notch: CGSize?
    let scale: CGFloat
    var size = Size.small

    var hasNotch: Bool { notch != nil }
    /// Where things may begin on the page. The camera is above that.
    var top: CGFloat { notch?.height ?? 10 }
    /// Of the page, which is the highest.
    var height: CGFloat { top + 306 + 6 }
    /// How it looks when it's closed. Without a notch there would be nothing it belongs to, so it's gone there.
    var closed: Stage { hasNotch ? .rest : .hidden }

    // MARK: - Shapes

    /// - Parameter isSwollen: Whether the pointer is on it. It grows a little then, to show that it can be clicked,
    ///   and to make room for the handle below the words.
    func place(for stage: Stage, isSwollen: Bool) -> Place {
        var place = notch.map { aroundNotch(of: $0, for: stage) } ?? floating(for: stage)
        if isSwollen {
            place.shape.width += 10
            place.shape.height += stage == .words ? rows.swell : 3
            if !hasNotch { place.shape.radius += 1.5 }
        }
        return place
    }

    /// The cover is as high as the menu bar allows, and grows to its full size on the page.
    private static let small: CGFloat = 20 / 52

    /// The curve of the notch itself, measured on a MacBook Air: macOS doesn't tell it. Higher shapes have the
    /// same curve, only larger. It grows slower than they do, as otherwise the page would be all corners.
    private func shape(_ width: CGFloat, _ height: CGFloat, around notch: CGSize) -> IslandShape {
        let size = pow(height / notch.height, Self.growth)
        return IslandShape(
            width: width, height: height, radius: notch.height * 10.2 / 32 * size, ear: notch.height * 5.6 / 32 * size
        )
    }

    private static let growth = 0.55
    /// What the cover and the sound bars need beside the camera, on each side.
    private static let side: CGFloat = 34

    private func aroundNotch(of notch: CGSize, for stage: Stage) -> Place {
        let middle = IslandView.width / 2
        let coverY = (notch.height - 20) / 2, barsY = (notch.height - 16) / 2
        func besideCamera(_ width: CGFloat, inset: CGFloat) -> (Spot, Spot) {
            (
                Spot(origin: CGPoint(x: middle - width / 2 + inset, y: coverY), scale: Self.small),
                Spot(origin: CGPoint(x: middle + width / 2 - inset - 18, y: barsY))
            )
        }
        switch stage {
        case .hidden:
            let (cover, bars) = besideCamera(notch.width, inset: 8)
            return Place(shape: shape(notch.width, notch.height, around: notch), cover: cover, bars: bars)
        case .rest:
            let width = notch.width + 2 * Self.side
            let (cover, bars) = besideCamera(width, inset: 8)
            return Place(shape: shape(width, notch.height, around: notch), cover: cover, bars: bars)
        case .words:
            // The small size only grows down, so that nothing moves beside the camera.
            let width = size == .small ? notch.width + 2 * Self.side : max(rows.width, notch.width + 106)
            let (cover, bars) = besideCamera(width, inset: size == .small ? 8 : 14)
            return Place(shape: shape(width, notch.height + rows.height, around: notch), cover: cover, bars: bars)
        case .page:
            return page(shape(460, notch.height + 306, around: notch))
        }
    }

    private func floating(for stage: Stage) -> Place {
        switch stage {
        case .hidden, .rest:
            Place(
                shape: IslandShape(width: 84, height: 32, radius: 16),
                cover: Spot(origin: CGPoint(x: 250, y: 6), scale: Self.small), bars: Spot(origin: CGPoint(x: 292, y: 8))
            )
        case .words where size == .large:
            Place(
                shape: IslandShape(width: rows.width, height: rows.height, radius: 22),
                cover: Spot(origin: CGPoint(x: 92, y: 10), scale: 24 / 52), bars: Spot(origin: CGPoint(x: 446, y: 14))
            )
        case .words:
            Place(
                shape: IslandShape(width: rows.width, height: rows.height, radius: rows.height / 2),
                cover: Spot(
                    origin: CGPoint(x: (IslandView.width - rows.width) / 2 + 10, y: (rows.height - 20) / 2), scale: Self.small
                ),
                bars: Spot(origin: CGPoint(x: (IslandView.width + rows.width) / 2 - 32, y: (rows.height - 16) / 2))
            )
        case .page: page(IslandShape(width: 460, height: top + 306, radius: 30))
        }
    }

    private func page(_ shape: IslandShape) -> Place {
        Place(
            shape: shape,
            cover: Spot(origin: CGPoint(x: 72, y: top + 12)), bars: Spot(origin: CGPoint(x: 470, y: top + 30))
        )
    }

    // MARK: - Colors

    /// The colors as they're drawn, which is how the page shows them.
    static let lightSize = CGSize(width: 720, height: 344)

    /// Where the middle of the colors is, and how much smaller they are. The page shows a part of them. Around the
    /// words there is so little room that this part would be nearly one color, so all of them are squeezed into it.
    /// Dark ones stay as they are on the page.
    func light(for stage: Stage, _ colors: Colors, in shape: IslandShape) -> (middle: CGPoint, scale: CGSize) {
        let full = Self.lightSize, middle = IslandView.width / 2
        guard stage != .page, colors != .dark else { return (CGPoint(x: middle, y: full.height / 2), CGSize(width: 1, height: 1)) }
        return (
            CGPoint(x: middle, y: shape.height / 2),
            CGSize(width: (shape.width + 4) / 1.9 / full.height, height: shape.height / 0.8 / full.height)
        )
    }

    /// What lies over the colors. On the page it stays black around the camera, like the notch itself, and the
    /// colors rise out of it. Many small steps make a slope without a visible beginning or end. The words have
    /// little room for that, so only dark colors have it there, and it ends at the lower edge of the island.
    func shade(for stage: Stage, _ colors: Colors) -> [CGColor] {
        guard stage == .page ? hasNotch : colors == .dark else { return Self.shadeSteps.map { _ in .clear } }
        let depth = stage == .page
            ? Self.shadeDepth : place(for: .words, isSwollen: false).shape.height + 2 - top - Self.shadeStart
        return Self.shadeSteps.map { step in
            let share = min(step * Self.shadeDepth / depth, 1)
            return CGColor(gray: 0, alpha: 1 - share * share * (3 - 2 * share))
        }
    }

    /// Where its steps are, in shares of the height of the page.
    var shadeLocations: [NSNumber] {
        Self.shadeSteps.map { ((top + Self.shadeStart + $0 * Self.shadeDepth) / height) as NSNumber }
    }

    /// Where the slope begins, from the lower edge of the camera, and how long it can be.
    private static let shadeStart: CGFloat = -12
    private static let shadeDepth: CGFloat = 104
    private static let shadeSteps: [CGFloat] = (0...16).map { CGFloat($0) / 16 }

    // MARK: - Words

    /// The measurements of the words while they're sung.
    private struct Rows {
        /// Of the island. The height begins below the notch. The small one is as wide as the notch wants.
        var width: CGFloat
        var height: CGFloat
        var type: CGFloat
        var lineHeight: CGFloat
        var blur: CGFloat = 0.9
        var top: CGFloat
        /// Where the next line waits, smaller. There is only room for it below a notch.
        var next: CGFloat?
        var nextScale: CGFloat = 0.8
        /// What stays free on both sides of a line together.
        var margin: CGFloat
        /// How much higher the island gets while it's pointed at, to make room for the handle.
        var swell: CGFloat
    }

    private var rows: Rows {
        switch (size, hasNotch) {
        case (.small, true):
            Rows(
                width: 0, height: 35, type: 14, lineHeight: 19, blur: 0.4, top: -1, next: 16, nextScale: 0.86,
                margin: 24, swell: 11
            )
        case (.small, false): Rows(width: 300, height: 32, type: 14, lineHeight: 20, top: 6, margin: 84, swell: 11)
        case (.oneLine, true): Rows(width: 408, height: 28, type: 17, lineHeight: 24, top: 0, margin: 36, swell: 9)
        // Just enough for two lines, so that the island takes little of the display.
        case (.twoLines, true):
            Rows(width: 350, height: 38, type: 16, lineHeight: 22, blur: 0.4, top: -2, next: 17, margin: 32, swell: 11)
        case (.large, true):
            Rows(width: 408, height: 72, type: 19, lineHeight: 26, top: 5, next: 32, margin: 44, swell: 3)
        case (.large, false): Rows(width: 400, height: 44, type: 17, lineHeight: 26, top: 9, margin: 100, swell: 11)
        case (_, false): Rows(width: 400, height: 36, type: 16, lineHeight: 24, top: 6, margin: 114, swell: 11)
        }
    }

    var rowStyle: LyricStyle {
        LyricStyle(
            size: rows.type, weight: NSFont.Weight(0.35), lineHeight: rows.lineHeight, tracking: -0.01, blur: rows.blur,
            dimmed: 0.62
        )
    }

    var pageStyle: LyricStyle {
        LyricStyle(size: 27, weight: .bold, lineHeight: 33, tracking: -0.02, blur: 2)
    }

    /// Where the words are while they're sung. Below a notch, a line that is over fades out as it goes up behind the
    /// camera, so this begins a little higher.
    var rowBox: CGRect {
        let shape = place(for: .words, isSwollen: false).shape
        return CGRect(
            x: (IslandView.width - shape.width) / 2, y: shape.height - rows.height - rise,
            width: shape.width, height: rows.height + rise
        )
    }

    /// The lines of the small size reach below the cover, and shouldn't touch it.
    private var rise: CGFloat { !hasNotch ? 0 : size == .small ? 5 : 9 }
    /// How far into the box lines are faded.
    var rowFade: CGFloat { hasNotch ? rise + 3 : 0 }

    /// How long a line can be.
    var rowRoom: CGFloat { rowBox.width - rows.margin }
    var showsNext: Bool { rows.next != nil }
    var nextScale: CGFloat { showsNext ? rows.nextScale : 1 }

    /// The upper edge of a line in the box.
    /// - Parameter away: 0 for the line that is sung, 1 for the next one, 2 for where that one comes from.
    func rowTop(away: Int) -> CGFloat {
        let step = rows.lineHeight, next = rows.next ?? rows.top + step
        return rise + (away < 0 ? rows.top - step : away == 0 ? rows.top : next + CGFloat(away - 1) * step)
    }
}
