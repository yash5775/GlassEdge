import AppKit
import CoreImage

/// The cover of a song, and the colors behind its lyrics.
nonisolated struct Cover: Sendable, Equatable {
    /// One blurred copy of the cover. Several turn behind the lyrics at their own pace, so the colors never
    /// look the same.
    struct Glow: Sendable {
        let size: CGFloat
        /// Where it starts, in the island.
        let origin: CGPoint
        /// For one turn. Negative turns to the left.
        let seconds: Double
        let opacity: Float

        static let all = [
            Glow(size: 620, origin: CGPoint(x: -30, y: -130), seconds: 64, opacity: 1),
            Glow(size: 380, origin: CGPoint(x: 270, y: -60), seconds: -46, opacity: 0.85),
            Glow(size: 360, origin: CGPoint(x: -60, y: -30), seconds: 52, opacity: 0.7),
        ]

        static let blur: CGFloat = 42
        /// The blur reaches out of the cover by this much.
        static let margin = blur * 3
        /// Nobody can see the pixels of something this soft.
        static let scale: CGFloat = 0.25
    }

    let image: CGImage
    /// One for each of `Glow.all`.
    let glows: [CGImage]
    /// A light color from the cover, for the sound bars.
    let tint: CGColor

    static func == (one: Cover, two: Cover) -> Bool { one.image === two.image }

    private static let context = CIContext(options: [.workingColorSpace: CGColorSpace(name: CGColorSpace.sRGB)!])

    /// Takes a moment, so it's done in the background.
    @concurrent static func make(from data: Data) async -> Cover? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                  kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: 300,
              ] as CFDictionary)
        else { return nil }
        let picture = CIImage(cgImage: image)
        // Quiet and dark, so that white words are easy to read in front of any cover.
        let colors = picture
            .applyingFilter("CIColorControls", parameters: [kCIInputSaturationKey: 1.7])
            .applyingFilter("CIColorMatrix", parameters: [
                "inputRVector": CIVector(x: 0.42, y: 0, z: 0), "inputGVector": CIVector(x: 0, y: 0.42, z: 0),
                "inputBVector": CIVector(x: 0, y: 0, z: 0.42),
            ])
        let glows = Glow.all.compactMap { glow -> CGImage? in
            let size = glow.size * Glow.scale, margin = Glow.margin * Glow.scale
            let scaled = colors.transformed(by: CGAffineTransform(
                scaleX: size / picture.extent.width, y: size / picture.extent.height
            ))
            let blurred = scaled.applyingGaussianBlur(sigma: Glow.blur * Glow.scale)
            return context.createCGImage(blurred, from: CGRect(x: 0, y: 0, width: size, height: size).insetBy(dx: -margin, dy: -margin))
        }
        guard glows.count == Glow.all.count else { return nil }
        return Cover(image: image, glows: glows, tint: tint(of: picture))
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
