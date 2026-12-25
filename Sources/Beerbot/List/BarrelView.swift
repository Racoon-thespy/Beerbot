import AppKit
import SwiftUI

/// The week, as a barrel with a window in it.
struct BarrelView: View {
    let art: Clip
    var level: Double

    var body: some View {
        Picture(art: art, level: level)
            .frame(width: 130, height: 130)
            .accessibilityHidden(true)
    }

    private struct Picture: NSViewRepresentable {
        let art: Clip
        let level: Double

        func makeNSView(context: Context) -> BarrelPicture { BarrelPicture(art: art, level: level) }
        func updateNSView(_ view: BarrelPicture, context: Context) { view.show(level) }
        static func dismantleNSView(_ view: BarrelPicture, coordinator: ()) { view.stop() }
    }
}

@MainActor private final class BarrelPicture: NSView {
    private let surface: Surface
    private let picture = CAMetalLayer()
    private var renderer: BeerRenderer?
    private var level: LevelRise
    private var timer: Timer?

    init(art: Clip, level: Double) {
        surface = art.manifest.surfaces[0]
        self.level = LevelRise(level)
        super.init(frame: .zero)
        wantsLayer = true
        do {
            let renderer = try BeerRenderer()
            if let image = try art.frame(0) { renderer.load(image) }
            art.close()
            self.renderer = renderer
        } catch {
            NSLog("Beerbot could not draw the barrel: \(error)")
        }
        picture.device = renderer?.device
        picture.pixelFormat = .bgra8Unorm
        picture.isOpaque = false
        picture.drawableSize = CGSize(width: art.manifest.size, height: art.manifest.size)
        picture.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
        layer?.addSublayer(picture)
        draw()
    }

    required init?(coder: NSCoder) { nil }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        picture.frame = bounds
        CATransaction.commit()
    }

    func show(_ new: Double) {
        level.target = new
        guard level.isMoving, timer == nil else { return }
        let timer = Timer(timeInterval: 1 / 30, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.step() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    private func step() {
        level.advance(by: 1 / 30)
        draw()
        if !level.isMoving { stop() }
    }

    private func draw() { renderer?.draw(surface, level: level.shown, on: picture) }
}
