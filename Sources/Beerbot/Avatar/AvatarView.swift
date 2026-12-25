import AppKit
import BeerbotCore

/// Plays his faces, with the barrel beside him. Two layers take turns, so that one face can fade into the next.
@MainActor final class AvatarView: NSView {
    private let clips: [Mood: Clip]
    private let renderer: BeerRenderer
    private let layers = [CAMetalLayer(), CAMetalLayer()]
    private var front = 0
    private var performance: Performance
    private var mug = LevelRise(1)
    private var barrel = LevelRise(0)
    private var drinks = 0
    private var timer: Timer?
    private var isOut = false
    /// What is on the front layer now.
    private var shown: (mood: Mood, frame: Int)?

    static func load(from folder: URL) async throws -> AvatarView {
        var clips: [Mood: Clip] = [:]
        for mood in Mood.allCases { clips[mood] = try await Clip(mood: mood, in: folder) }
        return try AvatarView(clips: clips)
    }

    private init(clips: [Mood: Clip]) throws {
        self.clips = clips
        renderer = try BeerRenderer()
        let lengths = clips.mapValues(\.manifest.length)
        performance = Performance(resting: .slowSip) { lengths[$0]! }
        super.init(frame: NSRect(origin: .zero, size: AvatarController.size))
        wantsLayer = true
        let film = clips[.slowSip]!.manifest
        for item in layers {
            item.device = renderer.device
            item.pixelFormat = .bgra8Unorm
            item.isOpaque = false
            item.drawableSize = CGSize(width: film.width, height: film.height)
            item.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
            item.opacity = 0
            layer?.addSublayer(item)
        }
    }

    required init?(coder: NSCoder) { nil }

    override func layout() {
        super.layout()
        withoutAnimation { layers.forEach { $0.frame = bounds } }
    }

    func update(resting: Mood, drinks: Int, mug: Double, barrel: Double) {
        if drinks != self.drinks {
            self.drinks = drinks
            performance.drink()
        }
        performance.setResting(resting)
        self.mug.target = mug
        self.barrel.target = barrel
        guard isOut else { return }
        show()
        startTimer()
    }

    /// Everything stops while he is hidden.
    func setOut(_ out: Bool) {
        guard out != isOut else { return }
        isOut = out
        if out {
            mug = LevelRise(mug.target)
            barrel = LevelRise(barrel.target)
            performance.start()
            show()
            startTimer()
        } else {
            performance.stop()
            stopTimer()
            clips.values.forEach { $0.close() }
            withoutAnimation { layers.forEach { $0.opacity = 0 } }
            shown = nil
        }
    }

    private var fps: Double { Double(clips[performance.mood]!.manifest.fps) }

    private func startTimer() {
        guard performance.isPlaying || mug.isMoving || barrel.isMoving else { return }
        let interval = 1 / fps
        if let timer, timer.timeInterval == interval { return }
        timer?.invalidate()
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.step() }
        }
        timer.tolerance = interval / 10
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    private func step() {
        mug.advance(by: timer?.timeInterval ?? 0)
        barrel.advance(by: timer?.timeInterval ?? 0)
        performance.advance()
        show()
        if performance.isPlaying || mug.isMoving || barrel.isMoving { startTimer() } else { stopTimer() }
    }

    private func show() {
        let mood = performance.mood, clip = clips[mood]!
        pour(with: clip.manifest)
        // With Reduce Motion he only changes faces.
        let isStill = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let frame = isStill ? clip.manifest.stillFrame : performance.frame
        // He starts again from the first frame, or pulls another face.
        let isNewFace = shown == nil || shown!.mood != mood || (!isStill && frame == 0 && shown!.frame != 0)
        if shown?.mood != mood || shown?.frame != frame {
            do {
                if let image = try clip.frame(frame) { renderer.load(image) }
            } catch {
                NSLog("Beerbot could not read a frame: \(error)")
            }
        } else if drawn == [mug.shown, barrel.shown] {
            return
        }
        if isNewFace { swapLayers(fade: shown != nil) }
        let film = clip.manifest
        renderer.draw(
            BeerRenderer.Scene(
                mug: film.mug[frame], barrel: film.barrel[frame], split: film.split,
                mugLevel: mug.shown, barrelLevel: barrel.shown),
            on: layers[front])
        drawn = [mug.shown, barrel.shown]
        shown = (mood, frame)
    }

    private var drawn: [Double] = []

    /// While he drinks, the beer moves in step with the film: out of the mug, through the pipe, into the barrel.
    private func pour(with film: ClipManifest) {
        guard let drunk = film.drunk, let poured = film.poured else {
            mug.endPour()
            barrel.endPour()
            return
        }
        if performance.frame == 0 {
            mug.pour()
            barrel.pour()
        }
        mug.follow(drunk[performance.frame])
        barrel.follow(poured[performance.frame])
    }

    private func swapLayers(fade: Bool) {
        let old = layers[front]
        front = 1 - front
        CATransaction.begin()
        CATransaction.setAnimationDuration(0.25)
        CATransaction.setDisableActions(!fade)
        layers[front].opacity = 1
        old.opacity = 0
        CATransaction.commit()
    }

    private func withoutAnimation(_ change: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        change()
        CATransaction.commit()
    }
}
