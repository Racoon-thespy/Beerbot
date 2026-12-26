import AppKit
import BeerbotCore

/// Plays his faces, with the barrel beside him while the list is open. Two layers take turns, so that one face can fade into the next.
@MainActor final class AvatarView: NSView {
    private static let fade = 0.25

    private let clips: [Film: Clip]
    private let renderer: BeerRenderer
    private let layers = [CAMetalLayer(), CAMetalLayer()]
    private var front = 0
    private var performance: Performance
    private var mug = LevelRise(1)
    private var barrel = LevelRise(0)
    private var drinks = 0
    private var timer: Timer?
    private var isOut = false
    private var hasBarrel = false
    /// What each layer was last used for. They keep their place while they fade.
    private var films: [ClipManifest]
    /// What is on the front layer now.
    private var shown: (film: Film, frame: Int)?

    static func load(from folder: URL) async throws -> AvatarView {
        var clips: [Film: Clip] = [:]
        for film in Film.all { clips[film] = try await Clip(film, in: folder) }
        return try AvatarView(clips: clips)
    }

    private init(clips: [Film: Clip]) throws {
        self.clips = clips
        renderer = try BeerRenderer()
        // Both films of a face are equally long.
        let lengths = clips.mapValues(\.manifest.length)
        performance = Performance(resting: .slowSip) { lengths[Film(mood: $0, hasBarrel: true)]! }
        let first = clips[Film(mood: .slowSip, hasBarrel: false)]!.manifest
        films = [first, first]
        super.init(frame: NSRect(origin: .zero, size: AvatarController.size))
        wantsLayer = true
        for item in layers {
            item.device = renderer.device
            item.pixelFormat = .bgra8Unorm
            item.isOpaque = false
            item.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
            item.opacity = 0
            layer?.addSublayer(item)
        }
    }

    required init?(coder: NSCoder) { nil }

    override func layout() {
        super.layout()
        withoutAnimation { layers.indices.forEach(place) }
    }

    private func place(_ index: Int) {
        layers[index].frame = CornerGeometry.filmFrame(width: films[index].width, height: films[index].height, in: bounds)
    }

    /// The same face goes on at the same frame, and only the barrel and the pipe fade in or out.
    func setBarrel(_ hasBarrel: Bool) {
        self.hasBarrel = hasBarrel
        performance.setAtBarrel(hasBarrel)
        guard isOut else { return }
        show()
        startTimer()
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

    private var film: Film { Film(mood: performance.mood, hasBarrel: hasBarrel) }
    private var clip: Clip { clips[film]! }
    private var fps: Double { Double(clip.manifest.fps) }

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
        let film = film, clip = clip, manifest = clip.manifest
        pour(with: manifest)
        // With Reduce Motion he only changes faces.
        let isStill = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let frame = isStill ? manifest.stillFrame : performance.frame
        // He starts again from the first frame, pulls another face, or the barrel comes or goes.
        let isNew = shown == nil || shown!.film != film || (!isStill && frame == 0 && shown!.frame != 0)
        if shown?.film != film || shown?.frame != frame {
            do {
                if let image = try clip.frame(frame) { renderer.load(image) }
            } catch {
                NSLog("Beerbot could not read a frame: \(error)")
            }
        } else if drawn == [mug.shown, barrel.shown] {
            return
        }
        if isNew { swapLayers(to: manifest, fade: shown != nil) }
        renderer.draw(
            BeerRenderer.Scene(
                mug: manifest.mug[frame], barrel: manifest.barrel?[frame], split: manifest.split,
                mugLevel: mug.shown, barrelLevel: barrel.shown),
            on: layers[front])
        drawn = [mug.shown, barrel.shown]
        shown = (film, frame)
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

    private func swapLayers(to film: ClipManifest, fade: Bool) {
        let old = layers[front]
        front = 1 - front
        films[front] = film
        withoutAnimation {
            layers[front].drawableSize = CGSize(width: film.width, height: film.height)
            place(front)
        }
        // When only the barrel comes or goes he stays solid: the film with the barrel fades on top of the one without.
        let isBarrelChange = fade && films[front].hasBarrel != films[1 - front].hasBarrel
        withoutAnimation {
            for index in layers.indices { layers[index].zPosition = films[index].hasBarrel ? 1 : 0 }
            if isBarrelChange, !film.hasBarrel { layers[front].opacity = 1 }
        }
        CATransaction.begin()
        CATransaction.setAnimationDuration(Self.fade)
        CATransaction.setDisableActions(!fade)
        layers[front].opacity = 1
        old.opacity = 0
        if isBarrelChange, film.hasBarrel {
            let wait = CAKeyframeAnimation(keyPath: "opacity")
            wait.values = [1, 0]
            wait.keyTimes = [0, 1, 1]
            wait.calculationMode = .discrete
            old.add(wait, forKey: "opacity")
        }
        CATransaction.commit()
    }

    private func withoutAnimation(_ change: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        change()
        CATransaction.commit()
    }
}
