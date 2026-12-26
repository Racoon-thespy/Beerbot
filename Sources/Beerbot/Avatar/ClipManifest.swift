import AVFoundation
import BeerbotCore
import CoreGraphics
import Foundation

/// Where the beer's surface is in one frame, in pixels from the top left.
struct Surface: Codable {
    var empty: CGPoint
    var full: CGPoint
    var slope: Double
    /// Pixels for one unit of the 3D scene.
    var unit: Double
    /// Tipped so far that one straight line cannot show the level.
    var isTipped: Bool

    func point(at level: Double) -> CGPoint {
        CGPoint(x: empty.x + (full.x - empty.x) * level, y: empty.y + (full.y - empty.y) * level)
    }
}

/// Every face is filmed twice from the same spot: with the barrel and the pipe, and with only him and his mug.
struct Film: Hashable {
    var mood: Mood
    var hasBarrel: Bool

    var name: String { hasBarrel ? mood.rawValue : mood.rawValue + "-alone" }

    static let all = Mood.allCases.flatMap { mood in
        [true, false].map { Film(mood: mood, hasBarrel: $0) }
    }.filter { $0.hasBarrel || $0.mood != .drink }
}

struct ClipManifest: Codable {
    var fps: Int
    /// The size of one frame. The film is three frames wide: all empty, all full, and a mask of the insides.
    var width: Int
    var height: Int
    /// The barrel is left of this, and his mug right of it. 0 without a barrel.
    var split: Int
    var hold: Range<Int>?
    /// Shown instead of the film when Reduce Motion is on.
    var stillFrame: Int
    var mug: [Surface]
    var barrel: [Surface]?
    /// How much of a drink has left the mug, and how much has reached the barrel, in each frame. Only for the drink.
    var drunk: [Double]?
    var poured: [Double]?

    var hasBarrel: Bool { barrel != nil }
    var length: ClipLength { ClipLength(frames: mug.count, hold: hold) }
}

/// One film, read from its files.
@MainActor final class Clip {
    let manifest: ClipManifest
    private let asset: AVURLAsset
    private let track: AVAssetTrack
    private var reader: FilmReader?
    private var nextFrame = 0

    enum Problem: Error {
        case noFilm(String)
    }

    init(_ film: Film, in folder: URL) async throws {
        let file = folder.appending(path: film.name)
        manifest = try JSONDecoder().decode(
            ClipManifest.self, from: Data(contentsOf: file.appendingPathExtension("json")))
        asset = AVURLAsset(url: file.appendingPathExtension("mov"))
        guard let track = try await asset.loadTracks(withMediaType: .video).first else { throw Problem.noFilm(film.name) }
        self.track = track
    }

    /// Cheap for the frame after the last one. Any other frame starts the film again from there.
    func frame(_ index: Int) throws -> CVPixelBuffer? {
        if reader == nil || index != nextFrame {
            reader = try FilmReader(asset: asset, track: track, from: CMTime(value: CMTimeValue(index), timescale: CMTimeScale(manifest.fps)))
        }
        nextFrame = index + 1
        return reader?.next()
    }

    /// Lets go of the film.
    func close() { reader = nil }
}

private final class FilmReader {
    private let reader: AVAssetReader
    private let output: AVAssetReaderTrackOutput

    init(asset: AVAsset, track: AVAssetTrack, from start: CMTime) throws {
        reader = try AVAssetReader(asset: asset)
        output = AVAssetReaderTrackOutput(
            track: track, outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
        output.alwaysCopiesSampleData = false
        reader.add(output)
        reader.timeRange = CMTimeRange(start: start, duration: .positiveInfinity)
        guard reader.startReading() else { throw reader.error ?? CocoaError(.fileReadCorruptFile) }
    }

    deinit { reader.cancelReading() }

    func next() -> CVPixelBuffer? {
        while let sample = output.copyNextSampleBuffer() {
            if let image = CMSampleBufferGetImageBuffer(sample) { return image }
        }
        return nil
    }
}
