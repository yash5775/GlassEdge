@preconcurrency import IOSurface
import Metal
import QuartzCore

/// The colors of a cover, moving slowly behind the words.
///
/// It's made the way Apple Music does it: not a gradient, but the cover itself. Three blurred copies of it turn
/// slowly on top of each other, and all of them are bent, as if they were printed on cloth. That way the colors
/// have the shapes of the cover, and never look the same.
final class CoverLight {
    let layer = CALayer()

    private let size: CGSize
    private var old: MTLTexture?
    private var new: MTLTexture?
    /// The way from `old` to `new`.
    private var change = Passage(from: 1, to: 1)
    /// 0 for soft colors, 1 for bright ones.
    private var brightness = Passage(from: 0, to: 0)
    /// How long the colors have been moving.
    private var time: Double
    private var moving: Task<Void, Never>?
    private var surfaces: [(IOSurface, MTLTexture)] = []

    /// One pixel for this many points. The colors are so soft that nobody can tell.
    private static let grain: CGFloat = 2
    /// The colors move by less than a point in between.
    private static let pause = Duration.milliseconds(50)
    /// Something that changes takes more pictures, or it would be seen to change in steps.
    private static let shortPause = Duration.milliseconds(16)

    /// Something on its way from one value to another.
    private struct Passage {
        var from: Double
        var to: Double
        var start: CFTimeInterval = 0
        var duration = 0.5

        func share(at time: CFTimeInterval) -> Double { min(max((time - start) / duration, 0), 1) }
        func value(at time: CFTimeInterval) -> Double {
            let share = share(at: time)
            return from + (to - from) * share * share * (3 - 2 * share)
        }
    }

    private var isChanging: Bool {
        let now = CACurrentMediaTime()
        return change.share(at: now) < 1 || brightness.share(at: now) < 1
    }

    /// - Parameter time: Where the movement begins. That's somewhere else every time.
    init(size: CGSize, time: Double = .random(in: 0...900)) {
        self.size = size
        self.time = time
        layer.frame = CGRect(origin: .zero, size: size)
        layer.contentsGravity = .resize
        layer.opacity = 0
        layer.actions = ["contents": NSNull()]
    }

    deinit { moving?.cancel() }

    func show(_ cover: Cover) {
        guard let device = Painter.device else { return }
        let look = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .rgba16Float, width: Cover.side, height: Cover.side, mipmapped: false
        )
        guard let texture = device.makeTexture(descriptor: look) else { return }
        texture.replace(
            region: MTLRegionMake2D(0, 0, Cover.side, Cover.side), mipmapLevel: 0, withBytes: cover.light,
            bytesPerRow: Cover.side * 8
        )
        if new != nil { change = Passage(from: 0, to: 1, start: CACurrentMediaTime(), duration: 0.8) }
        old = new ?? texture
        new = texture
        if moving == nil { Task { await draw() } }
    }

    /// - Parameter isTurning: Whether they move. When they don't, they're drawn only once.
    func set(isShown: Bool, isTurning: Bool, isBright: Bool) {
        // While they fade away, they stay as they are.
        if isShown, brightness.to != (isBright ? 1 : 0) {
            let now = CACurrentMediaTime()
            let isSeen = (layer.presentation()?.superlayer?.opacity ?? 0) > 0
            let new: Double = isBright ? 1 : 0
            brightness = isSeen ? Passage(from: brightness.value(at: now), to: new, start: now) : Passage(from: new, to: new)
        }
        guard isShown, isTurning else {
            moving?.cancel()
            moving = nil
            if isShown { Task { await draw() } }
            return
        }
        guard moving == nil else { return }
        moving = Task { [weak self] in
            var last = CACurrentMediaTime()
            while !Task.isCancelled {
                let now = CACurrentMediaTime()
                self?.time += min(now - last, 0.2)
                last = now
                await self?.draw()
                try? await Task.sleep(for: self?.isChanging == true ? Self.shortPause : Self.pause)
            }
        }
    }

    private func draw() async {
        guard let painter = await Painter.shared, let old, let new, let (surface, target) = freeSurface(painter.device) else { return }
        let now = CACurrentMediaTime()
        let scene = Painter.Scene(
            size: SIMD2(Float(target.width), Float(target.height)), time: Float(time),
            change: Float(change.value(at: now)), brightness: Float(brightness.value(at: now))
        )
        // The picture shows this moment. Anything still on its way then needs another one.
        let isDone = change.share(at: now) == 1 && brightness.share(at: now) == 1
        await painter.paint(scene, from: old, and: new, into: target)
        layer.contents = surface
        // The first time takes longer, so the colors come in softly whenever they're ready.
        layer.set("opacity", to: Float(1), .ease(0.5))
        // Nothing else would finish the change.
        if !isDone, moving == nil {
            try? await Task.sleep(for: Self.shortPause)
            await draw()
        }
    }

    /// The screen may still be showing the last one, so there are a few of them.
    private func freeSurface(_ device: MTLDevice) -> (IOSurface, MTLTexture)? {
        if surfaces.isEmpty {
            let width = Int(size.width / Self.grain), height = Int(size.height / Self.grain)
            // 10 bits for each color, or the soft slopes would have steps.
            let look = MTLTextureDescriptor.texture2DDescriptor(
                pixelFormat: .bgr10a2Unorm, width: width, height: height, mipmapped: false
            )
            look.usage = .renderTarget
            for _ in 0..<3 {
                guard let surface = IOSurface(properties: [
                    .width: width, .height: height, .bytesPerElement: 4, .pixelFormat: 0x6C31_3072,  // l10r
                ]), let texture = device.makeTexture(descriptor: look, iosurface: surface, plane: 0) else { return nil }
                surface.setAttachment(CGColorSpace.sRGB, forKey: kIOSurfaceColorSpace as String)
                surfaces.append((surface, texture))
            }
        }
        return surfaces.first { !$0.0.isInUse } ?? surfaces.randomElement()
    }
}

/// Draws the colors on the graphics chip, which takes a fraction of a millisecond.
private final class Painter {
    struct Scene {
        var size: SIMD2<Float>
        var time: Float
        /// 0 for the old cover, 1 for the new one.
        var change: Float
        /// 0 for soft colors, 1 for bright ones.
        var brightness: Float
    }

    /// The one that needs the least energy.
    static let device = MTLCopyAllDevices().first(where: \.isLowPower) ?? MTLCreateSystemDefaultDevice()

    private static let making = Task { await make() }
    static var shared: Painter? { get async { await making.value } }

    let device: MTLDevice
    private let queue: MTLCommandQueue
    private let pipeline: MTLRenderPipelineState

    private init(_ device: MTLDevice, _ queue: MTLCommandQueue, _ pipeline: MTLRenderPipelineState) {
        self.device = device
        self.queue = queue
        self.pipeline = pipeline
    }

    private static func make() async -> Painter? {
        guard let device, let queue = device.makeCommandQueue(),
              let library = try? await device.makeLibrary(source: source, options: nil)
        else { return nil }
        let look = MTLRenderPipelineDescriptor()
        look.vertexFunction = library.makeFunction(name: "corner")
        look.fragmentFunction = library.makeFunction(name: "light")
        look.colorAttachments[0].pixelFormat = .bgr10a2Unorm
        guard let pipeline = try? await device.makeRenderPipelineState(descriptor: look) else { return nil }
        return Painter(device, queue, pipeline)
    }

    func paint(_ scene: Scene, from old: MTLTexture, and new: MTLTexture, into target: MTLTexture) async {
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = target
        pass.colorAttachments[0].loadAction = .dontCare
        pass.colorAttachments[0].storeAction = .store
        guard let commands = queue.makeCommandBuffer(), let encoder = commands.makeRenderCommandEncoder(descriptor: pass)
        else { return }
        encoder.setRenderPipelineState(pipeline)
        withUnsafeBytes(of: scene) { encoder.setFragmentBytes($0.baseAddress!, length: $0.count, index: 0) }
        encoder.setFragmentTexture(old, index: 0)
        encoder.setFragmentTexture(new, index: 1)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()
        await withCheckedContinuation { done in
            commands.addCompletedHandler { @Sendable _ in done.resume() }
            commands.commit()
        }
    }

    /// Compiled when it's needed first. A file of its own would need a part of Xcode that has to be downloaded.
    private static let source = """
    #include <metal_stdlib>
    using namespace metal;

    // Packed, so that it's as long as the one in Swift.
    struct Scene { packed_float2 size; float time; float change; float brightness; };

    vertex float4 corner(uint id [[vertex_id]]) {
        return float4(id == 1 ? 3 : -1, id == 2 ? 3 : -1, 0, 1);
    }

    static float2 turned(float2 p, float angle) {
        float s = sin(angle), c = cos(angle);
        return float2(c * p.x - s * p.y, s * p.x + c * p.y);
    }

    // Bends everything around a point, less and less the farther away it is.
    static float2 bent(float2 p, float2 center, float reach, float twist, float pinch) {
        float2 away = p - center;
        float near = exp(-dot(away, away) / (reach * reach));
        return center + turned(away, twist * near) * (1 + pinch * near);
    }

    static float4 copy(texture2d<float> cover, float2 p, float2 center, float size, float angle) {
        constexpr sampler soft(filter::linear, address::clamp_to_zero);
        return cover.sample(soft, turned(p - center, angle) / size + 0.5);
    }

    static float3 colors(texture2d<float> cover, float2 p, float time) {
        // One turn takes 120, 90 and 70 seconds.
        float4 back = copy(cover, p, float2(0, 0), 3.3, time * 0.0524);
        float4 left = copy(cover, p, float2(-0.62, 0.30), 1.75, 2.1 - time * 0.0698);
        float4 right = copy(cover, p, float2(0.66, -0.12), 1.6, 4.0 + time * 0.0898);
        float4 all = left + (1 - left.a) * back;
        all = right + (1 - right.a) * all;
        return all.rgb;
    }

    fragment float4 light(
        float4 at [[position]], constant Scene& scene [[buffer(0)]],
        texture2d<float> old [[texture(0)]], texture2d<float> next [[texture(1)]]
    ) {
        float2 size = scene.size;
        float2 p = (at.xy / size - 0.5) * float2(size.x / size.y, 1);
        float time = scene.time;
        p = bent(p, float2(-0.35 + 0.10 * sin(time * 0.061), 0.10 + 0.08 * cos(time * 0.053)), 0.62, 1.5, -0.45);
        p = bent(p, float2(0.42 + 0.09 * cos(time * 0.047), 0.22 + 0.10 * sin(time * 0.067)), 0.55, -1.3, 0.55);
        p = bent(p, float2(0.05 + 0.12 * sin(time * 0.041), -0.28), 0.50, 0.9, -0.30);

        float3 color = colors(next, p, time);
        if (scene.change < 1) color = mix(colors(old, p, time), color, scene.change);

        // Soft: dark colors keep half of their brightness, and light ones a third. Bright: dark ones keep nearly
        // all of it, and light ones 40 %. White words are easy to read in front of any cover then.
        float3 weights = float3(0.2126, 0.7152, 0.0722);
        float most = mix(0.4, 0.42, scene.brightness), softness = mix(0.72, 0.4, scene.brightness);
        float brightness = dot(color, weights);
        color = 0.055 + color * most * (1 - exp(-brightness / softness)) / max(brightness, 0.001);
        // Yellow turns into a muddy green when it's dark, so it becomes amber instead.
        float yellow = max(min(color.r, color.g) - color.b, 0.0);
        color += yellow * float3(0.12, -0.34, 0.06);
        color = mix(float3(dot(color, weights)), color, mix(1.0, 1.2, scene.brightness));
        return float4(color, 1);
    }
    """
}
