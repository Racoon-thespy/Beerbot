/// Drinking, and the five faces he rests in.
public enum Mood: String, CaseIterable, Codable, Sendable {
    case slowSip
    case drink
    case proudOfYou
    case sureYouWill
    case deadInside
    case imFine
}

public struct MoodInput: Sendable {
    public var today: [ListedTask]
    public var day: Day
    /// Minutes after midnight.
    public var minute: Int
    public var spilledSinceLastTick: Bool

    public init(today: [ListedTask], day: Day, minute: Int, spilledSinceLastTick: Bool) {
        self.today = today
        self.day = day
        self.minute = minute
        self.spilledSinceLastTick = spilledSinceLastTick
    }
}

/// The face he goes back to between drinks. The first match wins.
public func restingMood(_ input: MoodInput) -> Mood {
    let open = input.today.filter { !$0.isDone }
    if input.spilledSinceLastTick { return .imFine }
    if open.contains(where: { $0.needsDecision || ($0.task.dueMinute ?? .max) <= input.minute }) { return .deadInside }
    if open.isEmpty && !input.today.isEmpty { return .proudOfYou }
    if open.contains(where: { Decisions.age(of: $0.task, on: input.day) >= 2 }) { return .sureYouWill }
    return .slowSip
}
