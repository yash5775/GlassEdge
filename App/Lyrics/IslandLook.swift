import AppKit

/// The measurements of the island, for one display.
struct IslandLook {
    enum Stage {
        /// Just the notch, or nothing where there is none.
        case hidden
        /// The words that are sung now.
        case words
        /// All words.
        case page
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

    var hasNotch: Bool { notch != nil }
    /// Where things may begin on the page. The camera is above that.
    var top: CGFloat { notch?.height ?? 10 }
    /// Of the page, which is the highest.
    var height: CGFloat { top + 306 + 6 }

    // MARK: - Shapes

    /// - Parameter isSwollen: Whether the pointer is on it. It grows a little then, to show that it can be clicked,
    ///   and to make room for the handle below the words.
    func place(for stage: Stage, isSwollen: Bool) -> Place {
        var place = notch.map { aroundNotch(of: $0, for: stage) } ?? floating(for: stage)
        if isSwollen {
            place.shape.width += 10
            place.shape.height += stage == .words ? 11 : 3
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
    /// Below the notch: just enough for two lines, so that the island takes little of the display.
    private static let wordsHeight: CGFloat = 38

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
        case .words:
            let width = max(350, notch.width + 106)
            let (cover, bars) = besideCamera(width, inset: 14)
            return Place(shape: shape(width, notch.height + Self.wordsHeight, around: notch), cover: cover, bars: bars)
        case .page:
            return page(shape(460, notch.height + 306, around: notch))
        }
    }

    private func floating(for stage: Stage) -> Place {
        switch stage {
        case .hidden:
            Place(
                shape: IslandShape(width: 84, height: 32, radius: 16),
                cover: Spot(origin: CGPoint(x: 250, y: 6), scale: Self.small), bars: Spot(origin: CGPoint(x: 292, y: 8))
            )
        case .words:
            Place(
                shape: IslandShape(width: 400, height: 36, radius: 18),
                cover: Spot(origin: CGPoint(x: 90, y: 8), scale: Self.small), bars: Spot(origin: CGPoint(x: 448, y: 10))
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
    func light(for stage: Stage, in shape: IslandShape) -> (middle: CGPoint, scale: CGSize) {
        let full = Self.lightSize, middle = IslandView.width / 2
        guard stage != .page else { return (CGPoint(x: middle, y: full.height / 2), CGSize(width: 1, height: 1)) }
        return (
            CGPoint(x: middle, y: shape.height / 2),
            CGSize(width: (shape.width + 4) / 1.9 / full.height, height: shape.height / 0.8 / full.height)
        )
    }

    /// What lies over the colors. On the page it stays black around the camera, like the notch itself, and the
    /// colors rise out of it. Many small steps make a slope without a visible beginning or end. The words have no
    /// room for that, so their colors go up to the edge of the display.
    func shade(for stage: Stage) -> [CGColor] {
        guard hasNotch, stage == .page else { return Self.shadeSteps.map { _ in .clear } }
        return Self.shadeSteps.map { CGColor(gray: 0, alpha: 1 - $0 * $0 * (3 - 2 * $0)) }
    }

    /// Where the slope begins, from the lower edge of the camera, and how long it is.
    static let shadeStart: CGFloat = -12
    static let shadeDepth: CGFloat = 104
    static let shadeSteps: [CGFloat] = (0...16).map { CGFloat($0) / 16 }

    // MARK: - Words

    var rowStyle: LyricStyle {
        LyricStyle(
            size: 16, weight: NSFont.Weight(0.35), lineHeight: hasNotch ? 22 : 24, tracking: -0.01, blur: 0.4,
            dimmed: 0.62
        )
    }

    var pageStyle: LyricStyle {
        LyricStyle(size: 27, weight: .bold, lineHeight: 33, tracking: -0.02, blur: 2)
    }

    /// Where the words are while they're sung.
    var rowBox: CGRect {
        let shape = place(for: .words, isSwollen: false).shape
        return hasNotch
            ? CGRect(x: (IslandView.width - shape.width) / 2, y: top, width: shape.width, height: Self.wordsHeight)
            : CGRect(x: 94, y: 0, width: 372, height: 36)
    }

    /// How long a line can be.
    var rowRoom: CGFloat { hasNotch ? rowBox.width - 32 : 286 }
    var rowTop: CGFloat { hasNotch ? -2 : 6 }
    /// The next line waits below, smaller. There is only room for it below a notch.
    var showsNext: Bool { hasNotch }
    var nextTop: CGFloat { rowTop + (showsNext ? 19 : 22) }
    var nextScale: CGFloat { showsNext ? 0.8 : 1 }
}
