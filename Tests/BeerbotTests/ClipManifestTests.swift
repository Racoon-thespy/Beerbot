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

    @Test func onlyTheDrinkNeedsTheBarrel() {
        #expect(Film.all.count == 2 * Mood.allCases.count - 1)
        #expect(!Film.all.contains(Film(mood: .drink, hasBarrel: false)))
    }

    @Test(arguments: Film.all) @MainActor func everyFaceHasACompleteClip(which: Film) async throws {
        let clip = try await Clip(which, in: Self.folder)
        let film = clip.manifest
        #expect(film.mug.count > film.fps && film.barrel?.count == (which.hasBarrel ? film.mug.count : nil))
        #expect(film.mug.indices.contains(film.stillFrame))
        if which.hasBarrel {
            #expect(film.width == film.height * 2 && (1..<film.width).contains(film.split))
        } else {
            #expect(film.width < film.height * 2 && film.split == 0)
        }
        if let hold = film.hold { #expect(!hold.isEmpty && hold.upperBound <= film.mug.count) }
        var count = 0
        while let image = try clip.frame(count) {
            #expect(CVPixelBufferGetWidth(image) == film.width * 3 && CVPixelBufferGetHeight(image) == film.height)
            count += 1
        }
        #expect(count == film.mug.count)
    }

    /// Both films are lined up on the right, so he must stand equally far from that edge in every frame.
    @Test(arguments: Mood.allCases.filter { $0 != .drink }) @MainActor func heDoesNotJumpWhenTheBarrelAppears(mood: Mood) async throws {
        let wide = try await Clip(Film(mood: mood, hasBarrel: true), in: Self.folder).manifest
        let alone = try await Clip(Film(mood: mood, hasBarrel: false), in: Self.folder).manifest
        #expect(alone.height == wide.height && alone.fps == wide.fps && alone.hold == wide.hold && alone.stillFrame == wide.stillFrame)
        #expect(alone.mug.count == wide.mug.count)
        for (a, b) in zip(alone.mug, wide.mug) {
            #expect(abs((Double(alone.width) - a.full.x) - (Double(wide.width) - b.full.x)) < 0.5)
            #expect(abs(a.full.y - b.full.y) < 0.5)
        }
    }

    @Test @MainActor func theDrinkFilmSaysHowFarTheBeerIs() async throws {
        let film = try await Clip(Film(mood: .drink, hasBarrel: true), in: Self.folder).manifest
        for part in [film.drunk, film.poured] {
            let part = try #require(part)
            #expect(part.count == film.mug.count && part.first == 0 && part.last == 1)
        }
        // He drinks before it arrives.
        let half = { (part: [Double]?) in part!.firstIndex { $0 >= 0.5 }! }
        #expect(half(film.drunk) < half(film.poured))
    }

    @Test @MainActor func jumpingToAFrameShowsTheSamePictureAsPlayingToIt() async throws {
        let clip = try await Clip(Film(mood: .drink, hasBarrel: true), in: Self.folder)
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
