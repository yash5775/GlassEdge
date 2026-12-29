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

    /// - Parameter isSwollen: Whether the pointer is on it. It grows a little then, to show that it can be clicked.
    func place(for stage: Stage, isSwollen: Bool) -> Place {
        var place = notch.map { aroundNotch(of: $0, for: stage) } ?? floating(for: stage)
        if isSwollen {
            place.shape.width += 10
            place.shape.height += 3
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
            let width = max(408, notch.width + 106)
            let (cover, bars) = besideCamera(width, inset: 14)
            return Place(shape: shape(width, notch.height + 72, around: notch), cover: cover, bars: bars)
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
                shape: IslandShape(width: 400, height: 44, radius: 22),
                cover: Spot(origin: CGPoint(x: 92, y: 10), scale: 24 / 52), bars: Spot(origin: CGPoint(x: 446, y: 14))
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

    /// What lies over the colors, from top to bottom. Around the camera it stays black, as the Dynamic Island
    /// does, and the colors begin below it. The page has the most words, so it's the darkest.
    func shade(for stage: Stage) -> [CGColor] {
        let bottom = switch (stage, hasNotch) {
        case (.page, true): 0.51
        case (.page, false): 0.64
        default: hasNotch ? 0.25 : 0.45
        }
        return [CGColor(gray: 0, alpha: hasNotch ? 1 : bottom), CGColor(gray: 0, alpha: bottom)]
    }

    // MARK: - Words

    var rowStyle: LyricStyle {
        LyricStyle(size: hasNotch ? 19 : 17, weight: NSFont.Weight(0.35), lineHeight: 26, tracking: -0.012, blur: 0.9)
    }

    var pageStyle: LyricStyle {
        LyricStyle(size: 27, weight: .bold, lineHeight: 33, tracking: -0.02, blur: 2)
    }

    /// Where the words are while they're sung.
    var rowBox: CGRect {
        let shape = place(for: .words, isSwollen: false).shape
        return hasNotch
            ? CGRect(x: (IslandView.width - shape.width) / 2, y: top, width: shape.width, height: 72)
            : CGRect(x: 94, y: 4, width: 372, height: 36)
    }

    /// How long a line can be.
    var rowRoom: CGFloat { hasNotch ? rowBox.width - 44 : 300 }
    var rowTop: CGFloat { 5 }
    /// Where the next line waits. There is only room for it below a notch.
    var nextTop: CGFloat { hasNotch ? 32 : 31 }
    var showsNext: Bool { hasNotch }
}
