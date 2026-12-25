// Packs rendered pictures into one film for the app.
// swift scripts/pack-clip.swift FOLDER OUT      FOLDER/clip.json lists the frames; writes OUT.mov and OUT.json
import AVFoundation
import AppKit

struct Frame: Codable { var img: String, slope: Double, e: [Double], f: [Double], unit: Double, tipped: Bool? }
struct Source: Codable { var fps: Int, size: Int, hold: [Int]?, still: Int, frames: [Frame] }
struct Surface: Codable { var empty: CGPoint, full: CGPoint, slope: Double, unit: Double, isTipped: Bool }
struct Manifest: Codable { var fps: Int, size: Int, hold: [Int]?, stillFrame: Int, surfaces: [Surface] }

let folder = URL(filePath: CommandLine.arguments[1]), out = URL(filePath: CommandLine.arguments[2])
let source = try JSONDecoder().decode(Source.self, from: Data(contentsOf: folder.appending(path: "clip.json")))
let size = source.size

func pixels(_ name: String) -> [UInt8] {
    let file = CGImageSourceCreateWithURL(folder.appending(path: name) as CFURL, nil)!
    let image = CGImageSourceCreateImageAtIndex(file, 0, nil)!
    var data = [UInt8](repeating: 0, count: size * size * 4)
    let context = CGContext(
        data: &data, width: size, height: size, bitsPerComponent: 8, bytesPerRow: size * 4, space: image.colorSpace!,
        bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
    context.draw(image, in: CGRect(x: 0, y: 0, width: size, height: size))
    return data
}

let film = out.appendingPathExtension("mov")
try? FileManager.default.removeItem(at: film)
let writer = try AVAssetWriter(url: film, fileType: .mov)
let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
    AVVideoCodecKey: AVVideoCodecType.hevcWithAlpha, AVVideoWidthKey: size * 3, AVVideoHeightKey: size,
    AVVideoCompressionPropertiesKey: [AVVideoQualityKey: 0.85, "TargetQualityForAlpha": 0.95],
])
let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
    kCVPixelBufferWidthKey as String: size * 3, kCVPixelBufferHeightKey as String: size,
])
writer.add(input)
writer.startWriting()
writer.startSession(atSourceTime: .zero)
for (index, frame) in source.frames.enumerated() {
    while !input.isReadyForMoreMediaData { usleep(1000) }
    var made: CVPixelBuffer?
    CVPixelBufferPoolCreatePixelBuffer(nil, adaptor.pixelBufferPool!, &made)
    let buffer = made!
    CVPixelBufferLockBaseAddress(buffer, [])
    let row = CVPixelBufferGetBytesPerRow(buffer)
    let base = CVPixelBufferGetBaseAddress(buffer)!.assumingMemoryBound(to: UInt8.self)
    let empty = pixels("\(frame.img)-E.png"), full = pixels("\(frame.img)-F.png"), mask = pixels("\(frame.img)-M.png")
    for y in 0..<size {
        for x in 0..<size {
            let from = (y * size + x) * 4, to = y * row + x * 4
            for k in 0..<4 {
                base[to + k] = empty[from + k]
                base[to + size * 4 + k] = full[from + k]
                base[to + size * 8 + k] = k == 3 ? 255 : mask[from + 3]
            }
        }
    }
    CVPixelBufferUnlockBaseAddress(buffer, [])
    adaptor.append(buffer, withPresentationTime: CMTime(value: CMTimeValue(index), timescale: CMTimeScale(source.fps)))
}
input.markAsFinished()
await writer.finishWriting()
guard writer.status == .completed else { fatalError("\(writer.error as Any)") }
let round = { (value: Double) in (value * 100).rounded() / 100 }
let manifest = Manifest(
    fps: source.fps, size: size, hold: source.hold, stillFrame: source.still,
    surfaces: source.frames.map {
        Surface(
            empty: CGPoint(x: round($0.e[0]), y: round($0.e[1])), full: CGPoint(x: round($0.f[0]), y: round($0.f[1])),
            slope: ($0.slope * 10000).rounded() / 10000, unit: round($0.unit), isTipped: $0.tipped ?? false)
    })
try JSONEncoder().encode(manifest).write(to: out.appendingPathExtension("json"))
print("\(source.frames.count) frames, \(try film.resourceValues(forKeys: [.fileSizeKey]).fileSize! / 1024) KB")
