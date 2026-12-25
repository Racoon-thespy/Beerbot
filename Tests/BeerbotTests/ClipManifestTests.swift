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
        #expect(film.mug.count > film.fps && film.barrel.count == film.mug.count)
        #expect(film.mug.indices.contains(film.stillFrame))
        #expect(film.width == film.height * 2 && (1..<film.width).contains(film.split))
        if let hold = film.hold { #expect(!hold.isEmpty && hold.upperBound <= film.mug.count) }
        var count = 0
        while let image = try clip.frame(count) {
            #expect(CVPixelBufferGetWidth(image) == film.width * 3 && CVPixelBufferGetHeight(image) == film.height)
            count += 1
        }
        #expect(count == film.mug.count)
    }

    @Test @MainActor func theDrinkFilmSaysHowFarTheBeerIs() async throws {
        let film = try await Clip(mood: .drink, in: Self.folder).manifest
        for part in [film.drunk, film.poured] {
            let part = try #require(part)
            #expect(part.count == film.mug.count && part.first == 0 && part.last == 1)
        }
        // He drinks before it arrives.
        let half = { (part: [Double]?) in part!.firstIndex { $0 >= 0.5 }! }
        #expect(half(film.drunk) < half(film.poured))
    }

    @Test @MainActor func jumpingToAFrameShowsTheSamePictureAsPlayingToIt() async throws {
        let clip = try await Clip(mood: .drink, in: Self.folder)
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
