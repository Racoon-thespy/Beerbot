import Foundation

public enum Repeat: Codable, Hashable, Sendable {
    case none
    case daily
    case weekdays
    case weekly
    /// `day` is 1...31. Shorter months use their last day.
    case monthly(day: Int)
}

public struct TaskItem: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var title: String
    public var repeats: Repeat
    /// The day it belongs to, or the first day of a repeating task.
    public var startsOn: Day
    /// Minutes after midnight.
    public var dueMinute: Int?
    public var createdAt: Date
    /// Set by "Do today".
    public var pinnedOn: Day?
    public var moveCount: Int
    public var droppedAt: Date?
    /// The calendar event it came from.
    public var eventKey: String?
    /// Left out of what is copied for work.
    public var isPersonal: Bool

    public init(
        id: UUID = UUID(), title: String, repeats: Repeat = .none, startsOn: Day, dueMinute: Int? = nil,
        createdAt: Date, pinnedOn: Day? = nil, moveCount: Int = 0, droppedAt: Date? = nil, eventKey: String? = nil,
        isPersonal: Bool = false
    ) {
        self.id = id
        self.title = title
        self.repeats = repeats
        self.startsOn = startsOn
        self.dueMinute = dueMinute
        self.createdAt = createdAt
        self.pinnedOn = pinnedOn
        self.moveCount = moveCount
        self.droppedAt = droppedAt
        self.eventKey = eventKey
        self.isPersonal = isPersonal
    }
}

/// One copy of a task: the day for daily tasks, the Monday for weekly ones,
/// the 1st for monthly ones and `startsOn` for one-off tasks.
public struct OccurrenceKey: Codable, Hashable, Sendable {
    public var taskID: UUID
    public var period: Day

    public init(taskID: UUID, period: Day) {
        self.taskID = taskID
        self.period = period
    }
}

public struct Completion: Codable, Hashable, Sendable {
    public var key: OccurrenceKey
    /// The day it was ticked, where the owner was at the time.
    public var day: Day
    public var at: Date
    /// How often the task had been moved when it was ticked.
    public var moves: Int

    public init(key: OccurrenceKey, day: Day, at: Date, moves: Int = 0) {
        self.key = key
        self.day = day
        self.at = at
        self.moves = moves
    }
}

public struct ListedTask: Identifiable, Hashable, Sendable {
    public var task: TaskItem
    public var key: OccurrenceKey
    public var isDone: Bool
    public var needsDecision: Bool

    public var id: OccurrenceKey { key }

    public init(task: TaskItem, key: OccurrenceKey, isDone: Bool, needsDecision: Bool = false) {
        self.task = task
        self.key = key
        self.isDone = isDone
        self.needsDecision = needsDecision
    }
}
