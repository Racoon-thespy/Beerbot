// Packs rendered pictures into one film for the app.
// swift scripts/pack-clip.swift FOLDER OUT      FOLDER/clip.json lists the frames; writes OUT.mov and OUT.json
import AVFoundation
import AppKit

struct Beer: Codable { var slope: Double, e: [Double], f: [Double], unit: Double, tipped: Bool? }
struct Frame: Codable { var img: String, mug: Beer, barrel: Beer?, drunk: Double?, poured: Double? }
struct Source: Codable { var fps: Int, width: Int, height: Int, split: Int, hold: [Int]?, still: Int, frames: [Frame] }
struct Surface: Codable { var empty: CGPoint, full: CGPoint, slope: Double, unit: Double, isTipped: Bool }
struct Manifest: Codable {
    var fps: Int, width: Int, height: Int, split: Int, hold: [Int]?, stillFrame: Int, mug: [Surface], barrel: [Surface]?
    var drunk: [Double]?, poured: [Double]?
}

let folder = URL(filePath: CommandLine.arguments[1]), out = URL(filePath: CommandLine.arguments[2])
let source = try JSONDecoder().decode(Source.self, from: Data(contentsOf: folder.appending(path: "clip.json")))
let width = source.width, height = source.height

func pixels(_ name: String) -> [UInt8] {
    let file = CGImageSourceCreateWithURL(folder.appending(path: name) as CFURL, nil)!
    let image = CGImageSourceCreateImageAtIndex(file, 0, nil)!
    var data = [UInt8](repeating: 0, count: width * height * 4)
    let context = CGContext(
        data: &data, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: image.colorSpace!,
        bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
    context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    return data
}

let film = out.appendingPathExtension("mov")
try? FileManager.default.removeItem(at: film)
let writer = try AVAssetWriter(url: film, fileType: .mov)
let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
    AVVideoCodecKey: AVVideoCodecType.hevcWithAlpha, AVVideoWidthKey: width * 3, AVVideoHeightKey: height,
    AVVideoCompressionPropertiesKey: [AVVideoQualityKey: 0.85, "TargetQualityForAlpha": 0.95],
])
let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
    kCVPixelBufferWidthKey as String: width * 3, kCVPixelBufferHeightKey as String: height,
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
    for y in 0..<height {
        for x in 0..<width {
            let from = (y * width + x) * 4, to = y * row + x * 4
            for k in 0..<4 {
                base[to + k] = empty[from + k]
                base[to + width * 4 + k] = full[from + k]
                base[to + width * 8 + k] = k == 3 ? 255 : mask[from + 3]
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
func surface(_ beer: Beer) -> Surface {
    Surface(
        empty: CGPoint(x: round(beer.e[0]), y: round(beer.e[1])), full: CGPoint(x: round(beer.f[0]), y: round(beer.f[1])),
        slope: (beer.slope * 10000).rounded() / 10000, unit: round(beer.unit), isTipped: beer.tipped ?? false)
}
let isDrink = source.frames[0].drunk != nil
let manifest = Manifest(
    fps: source.fps, width: width, height: height, split: source.split, hold: source.hold, stillFrame: source.still,
    mug: source.frames.map { surface($0.mug) }, barrel: source.frames[0].barrel == nil ? nil : source.frames.map { surface($0.barrel!) },
    drunk: isDrink ? source.frames.map { ($0.drunk! * 1000).rounded() / 1000 } : nil,
    poured: isDrink ? source.frames.map { ($0.poured! * 1000).rounded() / 1000 } : nil)
try JSONEncoder().encode(manifest).write(to: out.appendingPathExtension("json"))
print("\(source.frames.count) frames, \(try film.resourceValues(forKeys: [.fileSizeKey]).fileSize! / 1024) KB")
