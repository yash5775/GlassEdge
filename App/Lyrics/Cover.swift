import AppKit
import CoreImage

/// The cover of a song, and the colors behind its lyrics.
nonisolated struct Cover: Sendable, Equatable {
    let image: CGImage
    /// A blurred copy for the colors behind the lyrics, `side` pixels wide and high. Four numbers for each pixel.
    let light: [UInt16]
    /// A light color from the cover, for the sound bars.
    let tint: CGColor

    static let side = 128
    private static let blur = 8.0
    /// How far the blur reaches out of the cover.
    private static let margin = 24

    static func == (one: Cover, two: Cover) -> Bool { one.image === two.image }

    private static let context = CIContext(options: [.workingColorSpace: CGColorSpace(name: CGColorSpace.sRGB)!])

    /// Takes a moment, so it's done in the background.
    @concurrent static func make(from data: Data) async -> Cover? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                  kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: 300,
              ] as CFDictionary)
        else { return nil }
        return Cover(image)
    }

    /// A made-up one, to show how the colors look while no song is playing: an evening by the sea.
    @concurrent static func sample() async -> Cover? {
        let side = 200.0, space = CGColorSpace(name: CGColorSpace.sRGB)!
        guard let context = CGContext(
            data: nil, width: Int(side), height: Int(side), bitsPerComponent: 8, bytesPerRow: 0, space: space,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        func color(_ red: Double, _ green: Double, _ blue: Double) -> CGColor {
            CGColor(srgbRed: red / 255, green: green / 255, blue: blue / 255, alpha: 1)
        }
        let sky = [color(255, 158, 66), color(240, 82, 128), color(98, 62, 190)]
        guard let slope = CGGradient(colorsSpace: space, colors: sky as CFArray, locations: [0.3, 0.6, 1]) else { return nil }
        context.drawLinearGradient(slope, start: .zero, end: CGPoint(x: 0, y: side), options: [])
        context.setFillColor(color(255, 226, 150))
        context.fillEllipse(in: CGRect(x: 104, y: 52, width: 60, height: 60))
        context.setFillColor(color(18, 108, 150))
        context.fill(CGRect(x: 0, y: 0, width: side, height: 66))
        return context.makeImage().map { Cover($0) }
    }

    private init(_ image: CGImage) {
        self.image = image
        let picture = CIImage(cgImage: image)
        light = Self.light(of: picture)
        tint = Self.tint(of: picture)
    }

    /// Blurred beyond its own edges, so that the copies melt into each other. All colors come closer to the one
    /// of the whole cover, so that they belong together and none of them shouts.
    private static func light(of picture: CIImage) -> [UInt16] {
        let whole = picture.applyingFilter("CIAreaAverage", parameters: [kCIInputExtentKey: CIVector(cgRect: picture.extent)])
        let calm = whole.clampedToExtent().cropped(to: picture.extent).applyingFilter(
            "CIDissolveTransition", parameters: [kCIInputTargetImageKey: picture, kCIInputTimeKey: 0.8]
        )
        let size = CGFloat(side - 2 * margin)
        let small = calm.transformed(by: CGAffineTransform(
            scaleX: size / picture.extent.width, y: size / picture.extent.height
        ), highQualityDownsample: true)
        var pixels = [UInt16](repeating: 0, count: side * side * 4)
        context.render(
            small.applyingGaussianBlur(sigma: blur), toBitmap: &pixels, rowBytes: side * 8,
            bounds: CGRect(x: -margin, y: -margin, width: side, height: side), format: .RGBAh,
            colorSpace: CGColorSpace(name: CGColorSpace.sRGB)
        )
        return pixels
    }

    /// The liveliest color, made light enough to stand out on black.
    private static func tint(of picture: CIImage) -> CGColor {
        let side = 6
        let small = picture.transformed(by: CGAffineTransform(
            scaleX: CGFloat(side) / picture.extent.width, y: CGFloat(side) / picture.extent.height
        ), highQualityDownsample: true)
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        context.render(
            small, toBitmap: &pixels, rowBytes: side * 4, bounds: CGRect(x: 0, y: 0, width: side, height: side),
            format: .RGBA8, colorSpace: CGColorSpace(name: CGColorSpace.sRGB)
        )
        let colors = stride(from: 0, to: pixels.count, by: 4).map { at -> NSColor in
            let part = pixels[at..<at + 3].map { CGFloat($0) / 255 }
            return NSColor(srgbRed: part[0], green: part[1], blue: part[2], alpha: 1)
        }
        func life(_ color: NSColor) -> CGFloat { color.saturationComponent * color.brightnessComponent }
        let liveliest = colors.max { life($0) < life($1) }
        guard let liveliest else { return .white }
        return NSColor(
            hue: liveliest.hueComponent, saturation: min(liveliest.saturationComponent, 0.45), brightness: 0.92, alpha: 1
        ).cgColor
    }
}
