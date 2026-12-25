import AppKit
import BeerbotCore

/// Plays his faces. Two layers take turns, so that one face can fade into the next.
@MainActor final class AvatarView: NSView {
    private let clips: [Mood: Clip]
    private let renderer: BeerRenderer
    private let layers = [CAMetalLayer(), CAMetalLayer()]
    private var front = 0
    private var performance: Performance
    private var level = LevelRise(0)
    private var lastReaction: Int?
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
        let size = clips.values.map(\.manifest.size).max()!
        for item in layers {
            item.device = renderer.device
            item.pixelFormat = .bgra8Unorm
            item.isOpaque = false
            item.drawableSize = CGSize(width: size, height: size)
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

    func update(resting: Mood, reaction: Reaction?, level: Double) {
        if let reaction, reaction.id != lastReaction {
            lastReaction = reaction.id
            performance.react(reaction)
        }
        performance.setResting(resting)
        self.level.target = level
        guard isOut else { return }
        show()
        startTimer()
    }

    /// Everything stops while he is hidden.
    func setOut(_ out: Bool) {
        guard out != isOut else { return }
        isOut = out
        if out {
            level = LevelRise(level.target)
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
        guard performance.isPlaying || level.isMoving else { return }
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
        level.advance(by: timer?.timeInterval ?? 0)
        performance.advance()
        show()
        if performance.isPlaying || level.isMoving { startTimer() } else { stopTimer() }
    }

    private func show() {
        let mood = performance.mood, clip = clips[mood]!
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
        } else if drawnLevel == level.shown {
            return
        }
        if isNewFace { swapLayers(fade: shown != nil) }
        renderer.draw(clip.manifest.surfaces[frame], level: level.shown, on: layers[front])
        drawnLevel = level.shown
        shown = (mood, frame)
    }

    private var drawnLevel = -1.0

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
