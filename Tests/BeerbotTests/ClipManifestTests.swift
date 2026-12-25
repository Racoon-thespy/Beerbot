import BeerbotCore
import CoreGraphics
import CoreVideo
import Foundation
import Testing
@testable import Beerbot

@Suite struct ClipManifestTests {
    static let folder = URL(filePath: #filePath).deletingLastPathComponent()
        .appending(path: "../../Resources/Clips").standardizedFileURL

    @Test func surfaceMovesWithTheLevel() {
        let s = Surface(empty: CGPoint(x: 10, y: 100), full: CGPoint(x: 20, y: 40), slope: 0.1, unit: 60, isTipped: false)
        #expect(s.point(at: 0) == CGPoint(x: 10, y: 100))
        #expect(s.point(at: 0.5) == CGPoint(x: 15, y: 70))
        #expect(s.point(at: 1) == CGPoint(x: 20, y: 40))
    }

    @Test(arguments: Mood.allCases) @MainActor func everyFaceHasACompleteClip(mood: Mood) async throws {
        let clip = try await Clip(mood: mood, in: Self.folder)
        let film = clip.manifest
        #expect(film.surfaces.count > film.fps)
        #expect(film.surfaces.indices.contains(film.stillFrame))
        if let hold = film.hold { #expect(!hold.isEmpty && hold.upperBound <= film.surfaces.count) }
        var count = 0
        while let image = try clip.frame(count) {
            #expect(CVPixelBufferGetWidth(image) == film.size * 3 && CVPixelBufferGetHeight(image) == film.size)
            count += 1
        }
        #expect(count == film.surfaces.count)
    }

    @Test @MainActor func jumpingToAFrameShowsTheSamePictureAsPlayingToIt() async throws {
        let clip = try await Clip(mood: .trustMeBro, in: Self.folder)
        var played: Data?
        for index in 0...41 { played = try clip.frame(index).map(pixels) }
        _ = try clip.frame(3)
        let jumped = try clip.frame(41).map(pixels)
        #expect(played != nil && played == jumped)
    }

    private func pixels(_ image: CVPixelBuffer) -> Data {
        CVPixelBufferLockBaseAddress(image, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(image, .readOnly) }
        return Data(bytes: CVPixelBufferGetBaseAddress(image)!, count: CVPixelBufferGetDataSize(image))
    }
}
