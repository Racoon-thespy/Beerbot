import BeerbotCore
import Foundation

struct ClipLength {
    var frames: Int
    /// The part that repeats while he keeps a face.
    var hold: Range<Int>?
}

/// Decides which frame of which clip is on. Knows nothing about drawing.
struct Performance {
    private(set) var mood: Mood
    private(set) var frame = 0
    /// False once he is still, so that the timer can stop.
    private(set) var isPlaying = false

    private var resting: Mood
    private var isOut = false
    /// The pipe and the barrel are only there while the list is open.
    private var isAtBarrel = false
    private var isDrinking = false
    /// Quick ticks do not line up: however many there are, only one more drink follows.
    private var isThirsty = false
    private var roundsLeft = 0
    private let lengths: (Mood) -> ClipLength

    /// How often a held face repeats before he goes still.
    private static let holdRounds = 3

    init(resting: Mood, lengths: @escaping (Mood) -> ClipLength) {
        self.resting = resting
        self.lengths = lengths
        mood = resting
    }

    mutating func start() {
        isOut = true
        rest()
    }

    mutating func stop() {
        isOut = false
        isPlaying = false
        isDrinking = false
        isThirsty = false
    }

    mutating func setResting(_ new: Mood) {
        guard new != resting else { return }
        resting = new
        if isOut && !isDrinking { rest() }
    }

    /// Without the barrel a drink ends at once.
    mutating func setAtBarrel(_ new: Bool) {
        isAtBarrel = new
        guard !new, isDrinking else { return }
        isDrinking = false
        isThirsty = false
        rest()
    }

    mutating func drink() {
        guard isOut, isAtBarrel else { return }
        if isDrinking { return isThirsty = true }
        isDrinking = true
        play(.drink)
    }

    mutating func advance() {
        guard isPlaying else { return }
        let length = lengths(mood)
        if frame + 1 < length.frames { return frame += 1 }
        if isDrinking {
            isDrinking = isThirsty
            isThirsty = false
            return play(isDrinking ? .drink : resting)
        }
        guard let hold = length.hold, roundsLeft > 0 else { return isPlaying = false }
        roundsLeft -= 1
        frame = hold.lowerBound
    }

    private mutating func rest() { play(resting) }

    private mutating func play(_ mood: Mood) {
        self.mood = mood
        frame = 0
        roundsLeft = Self.holdRounds
        isPlaying = true
    }
}

/// The beer moves to a new level in half a second, or in step with the film while he drinks.
struct LevelRise {
    private(set) var shown: Double
    var target: Double {
        didSet {
            guard target != oldValue, !isPouring else { return }
            restart()
        }
    }
    private var from: Double
    /// Where the drink that is playing ends. A tick during it is for the next one.
    private var goal: Double
    private var elapsed = 0.0
    private var isPouring = false
    private static let duration = 0.5

    var isMoving: Bool { !isPouring && shown != target }

    init(_ level: Double) {
        shown = level
        target = level
        from = level
        goal = level
    }

    mutating func advance(by seconds: Double) {
        guard isMoving else { return }
        elapsed += seconds
        let part = min(elapsed / Self.duration, 1)
        shown = part == 1 ? target : from + (target - from) * (1 - (1 - part) * (1 - part))
    }

    /// A drink starts. From here the film says how far the beer is.
    mutating func pour() {
        isPouring = true
        from = shown
        goal = target
    }

    /// `part` can go a little over 1, when the beer sloshes.
    mutating func follow(_ part: Double) {
        guard isPouring else { return }
        shown = min(max(from + (goal - from) * part, 0), 1)
    }

    mutating func endPour() {
        guard isPouring else { return }
        isPouring = false
        if abs(shown - target) < 0.0001 { shown = target }
        restart()
    }

    private mutating func restart() {
        from = shown
        elapsed = 0
    }
}
