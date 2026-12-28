import Foundation

/// Decides which copies of which tasks belong in each list.
public enum Planner {
    public static func key(for task: TaskItem, on day: Day) -> OccurrenceKey {
        let period = switch task.repeats {
        case .none: task.startsOn
        case .daily, .weekdays: day
        case .weekly: day.weekStart
        case .monthly: day.firstOfMonth
        }
        return OccurrenceKey(taskID: task.id, period: period)
    }

    public static func today(_ tasks: [TaskItem], _ done: [Completion], on day: Day) -> [ListedTask] {
        list(tasks, done, on: day) { task, tickedOn in
            guard task.startsOn <= day, isDue(task, on: day) else { return [] }
            let key = key(for: task, on: day)
            return isCurrent(tickedOn(key), from: day, to: day) ? [key] : []
        }
    }

    /// What `today` shows as not done, oldest first, without working out what needs a decision.
    static func open(_ tasks: [TaskItem], ticked: Set<OccurrenceKey>, on day: Day) -> [TaskItem] {
        tasks.filter { $0.startsOn <= day && isDue($0, on: day) && !ticked.contains(key(for: $0, on: day)) }
            .sorted { ($0.startsOn, $0.createdAt) < ($1.startsOn, $1.createdAt) }
    }

    /// Copies of a daily task that were not ticked, from `first` until the day before `day`.
    public static func missed(_ task: TaskItem, ticked: Set<OccurrenceKey>, from first: Day, before day: Day) -> [OccurrenceKey] {
        guard task.repeats == .daily || task.repeats == .weekdays else { return [] }
        var keys: [OccurrenceKey] = []
        var copy = max(first, task.startsOn)
        while copy < day {
            if isDue(task, on: copy) { keys.append(key(for: task, on: copy)) }
            copy = copy.adding(days: 1)
        }
        return keys.filter { !ticked.contains($0) }
    }

    public static func week(_ tasks: [TaskItem], _ done: [Completion], on day: Day) -> [ListedTask] {
        let monday = day.weekStart
        let days = (0..<7).map { monday.adding(days: $0) }
        return list(tasks, done, on: day) { task, tickedOn in
            switch task.repeats {
            case .daily, .weekdays:
                return days.filter { $0 >= task.startsOn && isDue(task, on: $0) }.map { key(for: task, on: $0) }
            case .none, .weekly:
                let key = key(for: task, on: day)
                guard task.startsOn <= days[6] || tickedOn(key) != nil else { return [] }
                return isCurrent(tickedOn(key), from: monday, to: days[6]) ? [key] : []
            case .monthly:
                let key = key(for: task, on: day)
                let ticked = tickedOn(key)
                let hasJoined = ticked != nil || (task.startsOn <= day && isDue(task, on: day))
                return hasJoined && isCurrent(ticked, from: monday, to: days[6]) ? [key] : []
            }
        }
    }

    public static func month(_ tasks: [TaskItem], _ done: [Completion], on day: Day) -> [ListedTask] {
        list(tasks, done, on: day) { task, tickedOn in
            let key = key(for: task, on: day)
            switch task.repeats {
            case .daily, .weekdays, .weekly:
                return []
            case .monthly(let dueDay):
                return due(dueDay, inMonthOf: day) >= task.startsOn || isPulledIn(task, thisPeriodOf: day) ? [key] : []
            case .none:
                guard task.startsOn <= day.lastOfMonth else { return [] }
                return isCurrent(tickedOn(key), from: day.firstOfMonth, to: day.lastOfMonth) ? [key] : []
            }
        }
    }

    private static func list(
        _ tasks: [TaskItem], _ done: [Completion], on day: Day,
        keys: (TaskItem, (OccurrenceKey) -> Day?) -> [OccurrenceKey]
    ) -> [ListedTask] {
        let tickedOn = Dictionary(done.map { ($0.key, $0.day) }, uniquingKeysWith: { first, _ in first })
        return tasks.filter { $0.droppedAt == nil }.flatMap { task in
            let waiting = Decisions.isNeeded(task, done, on: day) ? key(for: task, on: day) : nil
            return keys(task) { tickedOn[$0] }.map {
                ListedTask(task: task, key: $0, isDone: tickedOn[$0] != nil, needsDecision: $0 == waiting)
            }
        }
        .sorted { isBefore($0, $1, on: day) }
    }

    /// Decisions, pinned, oldest first, then done.
    private static func isBefore(_ a: ListedTask, _ b: ListedTask, on day: Day) -> Bool {
        func rank(_ item: ListedTask) -> Int {
            if item.isDone { return 3 }
            if item.needsDecision { return 0 }
            return Decisions.isPinned(item.task, on: day) ? 1 : 2
        }
        let (x, y) = (rank(a), rank(b))
        if x != y { return x < y }
        if a.key.period != b.key.period { return a.key.period < b.key.period }
        if a.task.createdAt != b.task.createdAt { return a.task.createdAt < b.task.createdAt }
        return a.task.id.uuidString < b.task.id.uuidString
    }

    /// Open, or ticked within the period being shown.
    private static func isCurrent(_ tickedOn: Day?, from start: Day, to end: Day) -> Bool {
        guard let tickedOn else { return true }
        return start <= tickedOn && tickedOn <= end
    }

    /// Whether a started task belongs in Today on `day`.
    private static func isDue(_ task: TaskItem, on day: Day) -> Bool {
        switch task.repeats {
        case .none, .daily: true
        case .weekdays: day.isWorkday
        case .weekly:
            day.weekday >= 4 || hasBeenPulledIn(task, by: day)
        case .monthly(let dueDay):
            due(dueDay, inMonthOf: day) >= task.startsOn && due(dueDay, inMonthOf: day).adding(days: -4) <= day
                || hasBeenPulledIn(task, by: day)
        }
    }

    static func hasLongPeriod(_ task: TaskItem) -> Bool {
        switch task.repeats {
        case .none, .daily, .weekdays: false
        case .weekly, .monthly: true
        }
    }

    /// "Do today" and Move choose a day for this week's or this month's copy.
    private static func isPulledIn(_ task: TaskItem, thisPeriodOf day: Day) -> Bool {
        guard let pinnedOn = task.pinnedOn else { return false }
        return key(for: task, on: pinnedOn) == key(for: task, on: day)
    }

    /// It then stays until it is done or its period ends.
    private static func hasBeenPulledIn(_ task: TaskItem, by day: Day) -> Bool {
        isPulledIn(task, thisPeriodOf: day) && task.pinnedOn! <= day
    }

    /// The day a one-off task for this week reaches Today.
    public static func start(inWeekOf day: Day) -> Day { max(day, day.weekStart.adding(days: 3)) }

    /// The same for a task for this month.
    public static func start(inMonthOf day: Day) -> Day { max(day, day.lastOfMonth.adding(days: -4)) }

    private static func due(_ dueDay: Int, inMonthOf day: Day) -> Day {
        let last = day.lastOfMonth
        return Day(last.year, last.month, min(dueDay, last.day))
    }
}
