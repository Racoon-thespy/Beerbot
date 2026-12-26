import CoreGraphics
import CoreVideo
import Metal
import Testing
@testable import Beerbot

/// A made-up scene: a barrel on the left and a mug on the right, both 20 pixels wide and 40 tall, black when empty and white when full.
@MainActor @Suite struct BeerRendererTests {
    private let width = 100, height = 50

    @Test func mugAndBarrelHaveTheirOwnLevels() throws {
        let picture = try draw(mug: 0.25, barrel: 0.75)
        #expect(abs(filled(picture, x: 25) - 0.75) < 0.06)
        #expect(abs(filled(picture, x: 75) - 0.25) < 0.06)
    }

    @Test func emptyAndFullAreExact() throws {
        let picture = try draw(mug: 0, barrel: 1)
        #expect(filled(picture, x: 25) == 1)
        #expect(filled(picture, x: 75) == 0)
    }

    @Test func nothingIsLeftInAnEmptyMugNotEvenFoam() throws {
        let some = try draw(mug: 0.5, barrel: 0, unit: 40)
        #expect(filled(some, x: 75) > 0.42) // beer to 0.31, and foam on top
        #expect(filled(some, x: 25) == 0)
        #expect(filled(try draw(mug: 0, barrel: 0.5, unit: 40), x: 75) == 0)
    }

    @Test func withoutABarrelOnlyTheMugCounts() throws {
        let picture = try draw(mug: 0.25, barrel: nil)
        #expect(abs(filled(picture, x: 75) - 0.25) < 0.06)
        #expect(abs(filled(picture, x: 25) - 0.25) < 0.06)
    }

    private func draw(mug: Double, barrel: Double?, unit: Double = 0.01) throws -> [UInt8] {
        let renderer = try BeerRenderer()
        renderer.load(try film())
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: width, height: height, mipmapped: false)
        descriptor.usage = .renderTarget
        descriptor.storageMode = .shared
        let target = try #require(renderer.device.makeTexture(descriptor: descriptor))
        func surface(_ x: Double) -> Surface {
            // With a tiny unit there is no foam. Otherwise it needs room above a full mug.
            Surface(empty: CGPoint(x: x, y: 45), full: CGPoint(x: x, y: unit > 1 ? 20 : 5), slope: 0, unit: unit, isTipped: false)
        }
        let scene = BeerRenderer.Scene(mug: surface(75), barrel: barrel.map { _ in surface(25) }, split: barrel == nil ? 0 : 50, mugLevel: mug, barrelLevel: barrel ?? 1)
        let commands = try #require(renderer.encode(scene, to: target))
        commands.commit()
        commands.waitUntilCompleted()
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        target.getBytes(&pixels, bytesPerRow: width * 4, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        return pixels
    }

    /// The part of a column inside the glass that is white.
    private func filled(_ pixels: [UInt8], x: Int) -> Double {
        Double((5..<45).count { pixels[($0 * width + x) * 4] > 127 }) / 40
    }

    private func film() throws -> CVPixelBuffer {
        var made: CVPixelBuffer?
        CVPixelBufferCreate(nil, width * 3, height, kCVPixelFormatType_32BGRA, nil, &made)
        let buffer = try #require(made)
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        let row = CVPixelBufferGetBytesPerRow(buffer)
        let base = CVPixelBufferGetBaseAddress(buffer)!.assumingMemoryBound(to: UInt8.self)
        for y in 0..<height {
            for x in 0..<width * 3 {
                let at = x % width, isGlass = (5..<45).contains(y) && ((15..<35).contains(at) || (65..<85).contains(at))
                let value: UInt8 = x >= width && isGlass ? 255 : 0
                for k in 0..<4 { base[y * row + x * 4 + k] = k == 3 ? 255 : value }
            }
        }
        return buffer
    }
}
