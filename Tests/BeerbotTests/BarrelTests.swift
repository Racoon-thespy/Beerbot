import Foundation
import Metal
import Testing
@testable import Beerbot

@MainActor @Suite struct BarrelTests {
    @Test func barrelShowsMoreBeerAtEveryLevel() async throws {
        let art = try await Clip(named: "barrel", in: ClipManifestTests.folder)
        #expect(art.manifest.surfaces.count == 1)
        let renderer = try BeerRenderer()
        renderer.load(try #require(try art.frame(0)))
        let beer = try [0, 0.25, 0.5, 0.75, 1].map { try amberPixels(renderer, art.manifest, level: $0) }
        #expect(beer[0] < beer[4] / 20)
        for (less, more) in zip(beer, beer.dropFirst()) { #expect(more - less > beer[4] / 8) }
    }

    /// Counts beer-coloured pixels inside the window.
    private func amberPixels(_ renderer: BeerRenderer, _ art: ClipManifest, level: Double) throws -> Int {
        let size = art.size
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: size, height: size, mipmapped: false)
        descriptor.usage = .renderTarget
        descriptor.storageMode = .shared
        let target = try #require(renderer.device.makeTexture(descriptor: descriptor))
        let commands = try #require(renderer.encode(art.surfaces[0], level: level, to: target))
        commands.commit()
        commands.waitUntilCompleted()
        var pixels = [UInt8](repeating: 0, count: size * size * 4)
        target.getBytes(&pixels, bytesPerRow: size * 4, from: MTLRegionMake2D(0, 0, size, size), mipmapLevel: 0)
        var count = 0
        for y in size / 5..<size * 4 / 5 {
            for x in size * 3 / 10..<size * 13 / 20 {
                let at = (y * size + x) * 4
                if pixels[at + 2] > 180 && pixels[at + 1] > 110 && pixels[at] < 110 { count += 1 }
            }
        }
        return count
    }
}
