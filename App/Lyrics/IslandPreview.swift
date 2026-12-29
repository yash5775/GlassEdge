import AppKit
import SwiftUI

/// The island as it hangs from the notch, drawn small enough to choose its look by. Words would be too small to
/// read, so there are lines in their place. Nothing in it moves.
struct IslandPreview: View {
    let size: IslandLook.Size
    let colors: IslandLook.Colors
    let cover: Cover?

    /// The display around it.
    static let height: CGFloat = 32
    /// As large as the notch of a MacBook Air.
    private static let notch = CGSize(width: 179, height: 32)
    /// How much smaller it is. It's a little higher than it would be, to tell the sizes apart.
    private static let zoom = CGSize(width: 0.127, height: 0.21)

    var body: some View {
        let look = IslandLook(notch: Self.notch, scale: 2, size: size)
        let shape = look.place(for: .words, isSwollen: false).shape
        let top = look.rowBox.minY, line = look.rowStyle.lineHeight, zoom = Self.zoom
        IslandDrawing(
            look: look, colors: colors, cover: cover,
            notch: CGSize(width: (Self.notch.width * zoom.width).rounded(), height: (Self.notch.height * zoom.height).rounded()),
            line: (
                CGSize(width: 19, height: 2),
                ((top + look.rowTop(away: 0) + line / 2) * zoom.height).rounded() - 1
            ),
            next: look.showsNext ? (
                CGSize(width: 13, height: 1.5),
                ((top + look.rowTop(away: 1) + line * look.nextScale / 2) * zoom.height).rounded() - 1
            ) : nil
        )
        .frame(width: (shape.width * zoom.width).rounded(), height: (shape.height * zoom.height).rounded())
        .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 4, bottomTrailingRadius: 4))
        .frame(maxWidth: .infinity, minHeight: Self.height, maxHeight: Self.height, alignment: .top)
        .background(Color.primary.opacity(0.12))
    }
}

/// The colors of the island, seen from so close that there is nothing else.
struct IslandColorsPreview: View {
    let colors: IslandLook.Colors
    let cover: Cover?

    var body: some View {
        IslandDrawing(
            look: IslandLook(notch: CGSize(width: 179, height: 32), scale: 2, size: .large), colors: colors, cover: cover,
            notch: CGSize(width: 34, height: 9), line: (CGSize(width: 44, height: 2.5), 16.5),
            next: (CGSize(width: 31, height: 2), 22)
        )
        .frame(height: IslandPreview.height)
    }
}

private struct IslandDrawing: View {
    /// A line of words, and how far down it is.
    typealias Line = (size: CGSize, top: CGFloat)

    let look: IslandLook
    let colors: IslandLook.Colors
    let cover: Cover?
    let notch: CGSize
    let line: Line
    let next: Line?

    var body: some View {
        ZStack(alignment: .top) {
            IslandLight(look: look, colors: colors, cover: cover)
            // A real display has no picture here.
            UnevenRoundedRectangle(bottomLeadingRadius: notch.height / 3, bottomTrailingRadius: notch.height / 3)
                .fill(.black)
                .frame(width: notch.width, height: notch.height)
            // The song stands still in the middle of the first line.
            draw(line, LinearGradient(
                stops: [.init(color: .white, location: 0.5), .init(color: Self.dimmed, location: 0.5)],
                startPoint: .leading, endPoint: .trailing
            ))
            if let next { draw(next, Self.dimmed) }
        }
    }

    private static let dimmed = Color.white.opacity(0.55)

    private func draw(_ line: Line, _ style: some ShapeStyle) -> some View {
        Capsule().fill(style)
            .frame(width: line.size.width, height: line.size.height)
            .padding(.top, line.top)
    }
}

/// What is behind the words, drawn like in the real island and then squeezed into the view.
private struct IslandLight: NSViewRepresentable {
    let look: IslandLook
    let colors: IslandLook.Colors
    let cover: Cover?

    func makeNSView(context: Context) -> IslandLightView { IslandLightView(look) }
    func updateNSView(_ view: IslandLightView, context: Context) { view.show(cover, in: colors) }
}

final class IslandLightView: NSView {
    private let look: IslandLook
    private let shape: IslandShape
    private var cover: Cover?

    private let island = CALayer()
    private let light = CoverLight(size: IslandLook.lightSize, time: 40)
    private let shade = CAGradientLayer()

    init(_ look: IslandLook) {
        self.look = look
        shape = look.place(for: .words, isSwollen: false).shape
        super.init(frame: .zero)
        let root = CALayer()
        root.isGeometryFlipped = true
        root.masksToBounds = true
        layer = root
        wantsLayer = true
        CATransaction.withoutActions {
            island.anchorPoint = CGPoint(x: 0.5, y: 0)
            island.bounds = CGRect(x: 0, y: 0, width: IslandView.width, height: look.height)
            island.backgroundColor = .black
            root.addSublayer(island)
            shade.frame = island.bounds
            shade.locations = look.shadeLocations
            island.addSublayer(light.layer)
            island.addSublayer(shade)
        }
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override var isFlipped: Bool { true }

    /// Clicks are for the button around it.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func layout() {
        super.layout()
        CATransaction.withoutActions {
            island.position = CGPoint(x: bounds.midX, y: 0)
            island.transform = CATransform3DMakeScale(bounds.width / shape.width, bounds.height / shape.height, 1)
        }
    }

    func show(_ cover: Cover?, in colors: IslandLook.Colors) {
        let (middle, size) = look.light(for: .words, colors, in: shape)
        CATransaction.withoutActions {
            light.layer.position = middle
            light.layer.transform = CATransform3DMakeScale(size.width, size.height, 1)
            shade.colors = look.shade(for: .words, colors)
        }
        guard let cover else { return }
        if cover != self.cover {
            self.cover = cover
            light.show(cover)
        }
        light.set(isShown: true, isTurning: false, isBright: colors == .bright)
    }
}
