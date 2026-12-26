import Foundation

/// When a task has been put off for too long, and what can be done about it.
public enum Decisions {
    static let limit = 3

    /// Workdays since a one-off task was due. Repeating tasks do not age.
    public static func age(of task: TaskItem, on day: Day) -> Int {
        task.repeats == .none ? task.startsOn.workdays(until: day) : 0
    }

    /// Workday copies missed in a row, up to the day before `day`.
    public static func misses(of task: TaskItem, _ done: [Completion], on day: Day) -> Int {
        guard task.repeats == .daily || task.repeats == .weekdays else { return 0 }
        let ticked = Set(done.lazy.filter { $0.key.taskID == task.id }.map(\.key.period))
        var first = task.startsOn
        if let pinnedOn = task.pinnedOn { first = max(first, pinnedOn.adding(days: 1)) }
        var count = 0
        var copy = day.adding(days: -1)
        while copy >= first, !ticked.contains(copy) {
            if copy.isWorkday { count += 1 }
            copy = copy.adding(days: -1)
        }
        return count
    }

    public static func isNeeded(_ task: TaskItem, _ done: [Completion], on day: Day) -> Bool {
        let key = Planner.key(for: task, on: day)
        guard task.droppedAt == nil, !isPinned(task, on: day), !done.contains(where: { $0.key == key }) else { return false }
        return age(of: task, on: day) >= limit || misses(of: task, done, on: day) >= limit
    }

    /// "Do today" holds until the next workday.
    static func isPinned(_ task: TaskItem, on day: Day) -> Bool {
        guard let pinnedOn = task.pinnedOn else { return false }
        return pinnedOn <= day && pinnedOn.workdays(until: day) == 0
    }

    public static func doToday(_ task: TaskItem, on day: Day) -> TaskItem {
        var task = task
        task.pinnedOn = day
        task.startsOn = min(task.startsOn, day)
        return task
    }

    public static func move(_ task: TaskItem, to day: Day) -> TaskItem {
        var task = task
        task.startsOn = day
        task.moveCount += 1
        // Weekly and monthly tasks have days of their own, so the chosen one has to be remembered.
        task.pinnedOn = Planner.hasLongPeriod(task) ? day : nil
        return task
    }

    public static func drop(_ task: TaskItem, at date: Date) -> TaskItem {
        var task = task
        task.droppedAt = date
        return task
    }

    public static func undoDrop(_ task: TaskItem) -> TaskItem {
        var task = task
        task.droppedAt = nil
        return task
    }
}
