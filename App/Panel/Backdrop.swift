import AppKit

/// The material behind GlassEdge's own surfaces: Liquid Glass where macOS has it, a blurred background
/// before that. Both follow the Mac's glass and "Reduce transparency" settings by themselves.
enum Backdrop {
    static func make(cornerRadius: CGFloat, content: NSView? = nil) -> NSView {
        if #available(macOS 26.0, *) {
            let glass = NSGlassEffectView()
            glass.cornerRadius = cornerRadius
            glass.contentView = content
            // In the key window the glass casts a faint shadow of its own. The window's square bounds cut it
            // off, and macOS would then outline that square. The window has a shadow already, so clip this one.
            glass.wantsLayer = true
            glass.layer?.cornerRadius = cornerRadius
            glass.layer?.cornerCurve = .continuous
            glass.layer?.masksToBounds = true
            return glass
        }
        let effect = NSVisualEffectView()
        effect.material = .popover
        effect.state = .active
        effect.maskImage = mask(cornerRadius: cornerRadius)
        if let content {
            content.autoresizingMask = [.width, .height]
            content.frame = effect.bounds
            effect.addSubview(content)
        }
        return effect
    }

    /// A stretchable rounded rectangle. Unlike a layer's corner radius, it also shapes the window's shadow.
    private static func mask(cornerRadius: CGFloat) -> NSImage {
        let side = cornerRadius * 2 + 1
        let image = NSImage(size: NSSize(width: side, height: side), flipped: false) { rect in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: rect, xRadius: cornerRadius, yRadius: cornerRadius).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: cornerRadius, left: cornerRadius, bottom: cornerRadius, right: cornerRadius)
        image.resizingMode = .stretch
        return image
    }
}
