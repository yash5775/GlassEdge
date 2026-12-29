import AppKit
import EdgeKit
import SwiftUI

/// The island as it hangs from the notch, only smaller, to choose its look by. It's made of the same parts as the
/// real one, but nothing in it moves.
struct IslandPreview: NSViewRepresentable {
    let size: IslandLook.Size
    let colors: IslandLook.Colors
    let cover: Cover?
    /// How much smaller it is.
    let zoom: CGFloat

    func makeNSView(context: Context) -> IslandPreviewView { IslandPreviewView(size, zoom: zoom) }
    func updateNSView(_ view: IslandPreviewView, context: Context) { view.show(cover, in: colors) }
}

final class IslandPreviewView: NSView {
    private let look: IslandLook
    private let zoom: CGFloat
    private var cover: Cover?

    private let island = CALayer()
    private let light = CoverLight(size: IslandLook.lightSize, time: 40)
    private let shade = CAGradientLayer()
    private let picture = CALayer()
    private let bars = (0..<4).map { _ in CALayer() }

    init(_ size: IslandLook.Size, zoom: CGFloat) {
        // As large as the notch of a MacBook Air.
        look = IslandLook(notch: CGSize(width: 179, height: 32), scale: 2, size: size)
        self.zoom = zoom
        super.init(frame: .zero)
        let root = CALayer()
        root.isGeometryFlipped = true
        layer = root
        wantsLayer = true
        CATransaction.withoutActions { build(in: root) }
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override var isFlipped: Bool { true }

    /// Clicks are for the button around it.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func layout() {
        super.layout()
        CATransaction.withoutActions { island.position = CGPoint(x: bounds.midX, y: 0) }
    }

    func show(_ cover: Cover?, in colors: IslandLook.Colors) {
        let (middle, size) = look.light(for: .words, colors, in: look.place(for: .words, isSwollen: false).shape)
        CATransaction.withoutActions {
            light.layer.position = middle
            light.layer.transform = CATransform3DMakeScale(size.width, size.height, 1)
            shade.colors = look.shade(for: .words, colors)
        }
        guard let cover else { return }
        if cover != self.cover {
            self.cover = cover
            picture.contents = cover.image
            bars.forEach { $0.backgroundColor = cover.tint }
            light.show(cover)
        }
        light.set(isShown: true, isTurning: false, isBright: colors == .bright)
    }

    private func build(in root: CALayer) {
        let place = look.place(for: .words, isSwollen: false)
        let top = CGPoint(x: IslandView.width / 2, y: 0)
        let outline = CAShapeLayer()
        island.anchorPoint = CGPoint(x: 0.5, y: 0)
        island.bounds = CGRect(x: 0, y: 0, width: IslandView.width, height: look.height)
        island.transform = CATransform3DMakeScale(zoom, zoom, 1)
        island.backgroundColor = .black
        outline.path = place.shape.path(from: top)
        island.mask = outline
        root.addSublayer(island)

        shade.frame = island.bounds
        shade.locations = look.shadeLocations
        island.addSublayer(light.layer)
        island.addSublayer(shade)

        // A real display has no picture here.
        let notch = CAShapeLayer()
        notch.path = look.place(for: .hidden, isSwollen: false).shape.path(from: top)
        island.addSublayer(notch)

        picture.frame = CGRect(origin: place.cover.origin, size: CGSize(width: 20, height: 20))
        picture.cornerRadius = 4
        picture.masksToBounds = true
        island.addSublayer(picture)
        for (index, height) in [7.0, 14, 9, 5].enumerated() {
            let bar = bars[index]
            bar.frame = CGRect(
                x: place.bars.origin.x + CGFloat(index) * 5, y: place.bars.origin.y + (16 - height) / 2, width: 3, height: height
            )
            bar.cornerRadius = 1.5
            island.addSublayer(bar)
        }

        let lines = [["Colors ", "of ", "the ", "evening"], ["melt ", "into ", "the ", "sea"]]
        for (index, words) in lines.prefix(look.showsNext ? 2 : 1).enumerated() {
            let line = Lyrics.Line(words: words.enumerated().map { place, text in
                Lyrics.Word(text: text, start: Double(place) / 2, end: Double(place + 1) / 2)
            }, isExact: true)
            let row = LyricLine(line, layout: LyricLayout(words: words, style: look.rowStyle), scale: look.scale, isCalm: false)
            row.layer.anchorPoint = CGPoint(x: 0.5, y: 0)
            row.layer.position = CGPoint(x: top.x, y: look.rowBox.minY + look.rowTop(away: index))
            if index > 0 { row.layer.transform = CATransform3DMakeScale(look.nextScale, look.nextScale, 1) }
            // The song stands still in the middle of the first line.
            row.follow(SongClock(position: 1.2, rate: 0))
            row.setSharp(index == 0, .none)
            island.addSublayer(row.layer)
        }
    }
}
