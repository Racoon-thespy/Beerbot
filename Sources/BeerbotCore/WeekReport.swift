import Foundation

/// How a week went, from Friday to Thursday.
public struct WeekReport: Codable, Equatable, Sendable {
    public struct Entry: Codable, Equatable, Sendable {
        public var taskID: UUID
        public var title: String
        /// The day it was ticked. Missing if it was not.
        public var day: Day?
        public var moves: Int
    }

    /// The Thursday.
    public var lastDay: Day
    /// By day, then by the time they were ticked.
    public var finished: [Entry]
    /// Each task once, even if several of its daily copies were missed.
    public var open: [Entry]
    /// Every missed daily copy counts.
    public var openCount: Int
    public var dropped: Int
    public var spills: Int
    /// Up to three, the most moved first.
    public var oftenMoved: [Entry]

    public var firstDay: Day { lastDay.adding(days: -6) }
    public var total: Int { finished.count + openCount }
    public var isEmpty: Bool { total == 0 && dropped == 0 && spills == 0 }

    /// The earliest one on a tie.
    public var bestDay: (day: Day, count: Int)? {
        let counts = Dictionary(grouping: finished.compactMap(\.day), by: \.self).mapValues(\.count)
        return counts.min { ($1.value, $0.key) < ($0.value, $1.key) }.map { ($0.key, $0.value) }
    }
}

extension Day {
    /// The Thursday on or after this day.
    public var reportEnd: Day { adding(days: (4 - weekday + 7) % 7) }
}

/// `day` is today. Days still to come are left out while the week is running.
/// `tasks` and `done` have to be complete, dropped tasks and old ticks included.
/// Moving a daily task forgets which day it started, so what it had missed by then comes in `missedBeforeMove`.
public func weekReport(
    lastDay: Day, asOf day: Day, tasks: [TaskItem], done: [Completion], spills: Int,
    missedBeforeMove: Set<OccurrenceKey> = [], droppedOn: (TaskItem) -> Day?
) -> WeekReport {
    let first = lastDay.adding(days: -6), last = min(lastDay, day)
    // Everything as it was at the end of `last`.
    let done = done.filter { $0.day <= last }
    var dropped = 0
    var kept: [TaskItem] = []
    for var task in tasks {
        if let droppedOn = droppedOn(task), droppedOn <= last {
            if droppedOn >= first { dropped += 1 }
        } else {
            task.droppedAt = nil
            kept.append(task)
        }
    }

    let titles = Dictionary(tasks.map { ($0.id, $0.title) }, uniquingKeysWith: { first, _ in first })
    let finished = done.filter { $0.day >= first }.sorted { ($0.day, $0.at) < ($1.day, $1.at) }.compactMap { tick in
        titles[tick.key.taskID].map { WeekReport.Entry(taskID: tick.key.taskID, title: $0, day: tick.day, moves: tick.moves) }
    }

    let over = Set(done.lazy.map(\.key.taskID))
    let unfinished = kept.filter { $0.repeats != .none || !over.contains($0.id) }

    // A one-off or weekly task is open once. Each day of a daily one stands for itself.
    let ticked = Set(done.lazy.map(\.key))
    let today = Planner.open(unfinished, ticked: ticked, on: last)
    var copies = Set(unfinished.flatMap { Planner.missed($0, ticked: ticked, from: first, before: last) })
    copies.formUnion(missedBeforeMove.filter { first <= $0.period && $0.period < last && !ticked.contains($0) })
    let daily = unfinished.flatMap { task in Array(repeating: task, count: copies.count { $0.taskID == task.id }) }
    let missed = today + daily
    var seen: Set<UUID> = []
    let open = missed.filter { seen.insert($0.id).inserted }.map(WeekReport.Entry.init)

    // The task moved most often is usually planned for later, so it is neither finished nor open.
    var moved: [UUID: WeekReport.Entry] = [:]
    for entry in finished + unfinished.map(WeekReport.Entry.init) where entry.moves >= 2 && entry.moves > moved[entry.taskID]?.moves ?? 0 {
        moved[entry.taskID] = entry
    }
    let oftenMoved = moved.values.sorted { ($1.moves, $0.title, $0.taskID.uuidString) < ($0.moves, $1.title, $1.taskID.uuidString) }

    return WeekReport(
        lastDay: lastDay, finished: finished, open: open, openCount: missed.count, dropped: dropped, spills: spills,
        oftenMoved: Array(oftenMoved.prefix(3)))
}

private extension WeekReport.Entry {
    init(_ task: TaskItem) { self.init(taskID: task.id, title: task.title, day: nil, moves: task.moveCount) }
}
