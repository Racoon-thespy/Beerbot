import CoreVideo
import Metal
import QuartzCore

/// Draws one frame with any amount of beer in his mug and in the barrel, from a picture with both empty and one with both full.
@MainActor final class BeerRenderer {
    let device: any MTLDevice
    private let queue: any MTLCommandQueue
    private let pipeline: any MTLRenderPipelineState
    private var texture: (any MTLTexture)?

    enum Problem: Error {
        case noGraphics
    }

    struct Scene {
        var mug: Surface
        var barrel: Surface?
        var split: Int
        var mugLevel: Double
        var barrelLevel: Double
    }

    private struct Uniforms {
        var barrel: Beer
        var mug: Beer
        var size: SIMD2<Float>
        var split: Float
        /// Metal rounds the size up to a multiple of 8 and reads these bytes too.
        var padding: Float = 0
    }

    private struct Beer {
        var surface: SIMD2<Float>
        /// From the surface when full to this one. The foam is taken from there.
        var shift: SIMD2<Float>
        var slope: Float
        var unit: Float
        var level: Float
        var isTipped: Float

        init(_ surface: Surface, level: Double) {
            let point = surface.point(at: level)
            self.surface = [Float(point.x), Float(point.y)]
            shift = [Float(surface.full.x - point.x) * 1.02, Float(surface.full.y - point.y) * 1.02]
            slope = Float(surface.slope)
            unit = Float(surface.unit)
            self.level = Float(level)
            isTipped = surface.isTipped ? 1 : 0
        }
    }

    init() throws {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else { throw Problem.noGraphics }
        self.device = device
        self.queue = queue
        let library = try device.makeLibrary(source: Self.shader, options: nil)
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = library.makeFunction(name: "cover")
        descriptor.fragmentFunction = library.makeFunction(name: "beer")
        descriptor.colorAttachments[0].pixelFormat = .bgra8Unorm
        pipeline = try device.makeRenderPipelineState(descriptor: descriptor)
    }

    /// Keeps a copy, so that the level can change while the film stands still.
    func load(_ image: CVPixelBuffer) {
        let width = CVPixelBufferGetWidth(image), height = CVPixelBufferGetHeight(image)
        if texture?.width != width || texture?.height != height {
            let descriptor = MTLTextureDescriptor.texture2DDescriptor(
                pixelFormat: .bgra8Unorm, width: width, height: height, mipmapped: false)
            texture = device.makeTexture(descriptor: descriptor)
        }
        CVPixelBufferLockBaseAddress(image, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(image, .readOnly) }
        guard let pixels = CVPixelBufferGetBaseAddress(image) else { return }
        texture?.replace(
            region: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0, withBytes: pixels,
            bytesPerRow: CVPixelBufferGetBytesPerRow(image))
    }

    func draw(_ scene: Scene, on layer: CAMetalLayer) {
        guard let drawable = layer.nextDrawable(), let commands = encode(scene, to: drawable.texture) else { return }
        commands.present(drawable)
        commands.commit()
    }

    func encode(_ scene: Scene, to target: any MTLTexture) -> (any MTLCommandBuffer)? {
        guard let texture else { return nil }
        var uniforms = Uniforms(
            barrel: scene.barrel.map { Beer($0, level: scene.barrelLevel) } ?? Beer(scene.mug, level: scene.mugLevel),
            mug: Beer(scene.mug, level: scene.mugLevel),
            size: [Float(texture.width / 3), Float(texture.height)], split: Float(scene.split))
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = target
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        guard let commands = queue.makeCommandBuffer(),
              let encoder = commands.makeRenderCommandEncoder(descriptor: pass) else { return nil }
        encoder.setRenderPipelineState(pipeline)
        encoder.setFragmentBytes(&uniforms, length: MemoryLayout<Uniforms>.stride, index: 0)
        encoder.setFragmentTexture(texture, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()
        return commands
    }

    /// Compiled when the app starts, because SwiftPM does not build Metal files for an app.
    private static let shader = """
    #include <metal_stdlib>
    using namespace metal;
    struct Position { float4 at [[position]]; };
    struct Beer { float2 surface, shift; float slope, unit, level, isTipped; };
    struct Uniforms { Beer barrel, mug; float2 size; float split; };

    vertex Position cover(uint i [[vertex_id]]) {
      float2 q = float2((i << 1) & 2, i & 2);
      return { float4(q * 2 - 1, 0, 1) };
    }

    fragment float4 beer(Position in [[stage_in]], constant Uniforms& u [[buffer(0)]], texture2d<float> film [[texture(0)]]) {
      constexpr sampler s(coord::pixel, filter::linear, address::clamp_to_edge);
      float2 toFull = float2(u.size.x, 0), toMask = float2(2 * u.size.x, 0), p = in.at.xy;
      constant Beer& b = p.x < u.split ? u.barrel : u.mug;
      float4 empty = film.sample(s, p), full = film.sample(s, p + toFull);
      float glass = film.sample(s, p + toMask).r;
      if (b.isTipped > 0 && glass > 0) return mix(empty, full, b.level);

      // Outside the mug and the barrel only the light through the beer changes.
      float nearMug = smoothstep(u.split - .05 * u.size.x, u.split + .05 * u.size.x, p.x);
      float4 color = mix(empty, full, pow(mix(u.barrel.level, u.mug.level, nearMug), .4));
      if (glass <= 0) return color;

      // Inside, everything below the surface comes from the full picture.
      float2 at = p - .5;
      float line = b.surface.y + .05 * b.unit + b.slope * (at.x - b.surface.x);
      float soft = 1.2 * u.size.y / 384;
      float4 inside = mix(empty, full, smoothstep(-soft, soft, at.y - line));

      // The foam is lifted off the full picture and put down on the new surface.
      float height = (line - at.y) / b.unit;
      if (height > -.05 && height < .29) {
        float2 q = clamp(p + b.shift, float2(.5), u.size - .5);
        float4 foam = film.sample(s, q + toFull), bare = film.sample(s, q);
        float4 change = abs(foam - bare);
        float amount = max(max(change.x, change.y), max(change.z, change.w)) * 255;
        inside = mix(inside, foam, smoothstep(6., 34., amount) * smoothstep(-.03, .02, height)
          * (1 - smoothstep(.22, .27, height)) * film.sample(s, q + toMask).r);
      }
      // The last of the foam goes with the last of the beer.
      return mix(color, mix(empty, inside, smoothstep(0., .04, b.level)), glass);
    }
    """
}
