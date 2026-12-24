import BeerbotCore
import BeerbotStore
import Foundation
import Observation

/// A face he pulls once, before going back to his resting mood.
struct Reaction: Equatable {
    let mood: Mood
    let id: Int
}

/// The one place that changes anything.
@MainActor @Observable
final class AppModel {
    private(set) var today: [ListedTask] = []
    private(set) var week: [ListedTask] = []
    private(set) var month: [ListedTask] = []
    /// Today's calendar events that are not tasks and have not ended.
    private(set) var events: [CalendarEvent] = []
    private(set) var hasCalendarAccess = false
    private(set) var mugLevel = 0.0
    private(set) var barrelLevel = 0.0
    private(set) var mood = Mood.slowSip
    private(set) var reaction: Reaction?
    private(set) var day: Day

    var decisionsWaiting: Int { today.count(where: \.needsDecision) }

    @ObservationIgnored private let store: Store
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let timeZone: () -> TimeZone
    @ObservationIgnored private let calendar: (any CalendarSource)?
    @ObservationIgnored private var tasks: [TaskItem] = []
    @ObservationIgnored private var done: [Completion] = []
    @ObservationIgnored private var mug = BeerLedger()
    @ObservationIgnored private var barrel = BeerLedger()
    @ObservationIgnored private var lastDrop: Drop?

    private struct Drop {
        var task: TaskItem
        /// Missing once something else has changed the beer.
        var beer: (mug: BeerLedger, barrel: BeerLedger, day: Day)?
        /// The repeating event it came from, if it was being remembered.
        var event: String?
    }

    private static let spilledKey = "spilledSinceLastTick"

    init(
        store: Store, now: @escaping () -> Date, timeZone: @escaping () -> TimeZone, calendar: (any CalendarSource)? = nil
    ) throws {
        self.store = store
        self.calendar = calendar
        self.now = now
        self.timeZone = timeZone
        day = Day(now(), in: timeZone())
        try refresh()
    }

    /// Minutes after midnight.
    var minute: Int { minutes(of: now()) }

    private func minutes(of date: Date) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone()
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return parts.hour! * 60 + parts.minute!
    }

    /// Reads everything again. On a new day this brings a fresh mug, and on Monday a fresh barrel.
    func refresh() throws {
        day = Day(now(), in: timeZone())
        try readCalendar()
        // Far enough back for the month list and for misses in a row.
        let since = day.adding(days: -45)
        tasks = try store.activeTasks(since: since)
        done = try store.completions(since: since)
        mug = try store.mug(on: day)
        barrel = try store.barrel(weekOf: day)
        today = Planner.today(tasks, done, on: day)
        week = Planner.week(tasks, done, on: day)
        month = Planner.month(tasks, done, on: day)
        mugLevel = mug.level
        barrelLevel = barrel.level
        mood = restingMood(MoodInput(
            today: today, day: day, minute: minute, spilledSinceLastTick: try store.state(Self.spilledKey) != nil))
    }

    func add(_ q: QuickAdd) throws {
        let title = q.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        try refresh()
        try store.save(TaskItem(
            title: title, repeats: q.repeats, startsOn: q.day ?? day, dueMinute: q.minute, createdAt: now()))
        try refresh()
    }

    /// Remembered events become tasks by themselves. The rest are only shown.
    private func readCalendar() throws {
        hasCalendarAccess = calendar?.hasAccess ?? false
        guard let calendar, hasCalendarAccess else { return events = [] }
        let found = calendar.events(on: day, in: timeZone())
        let remembered = try store.rememberedEvents()
        var used = try store.eventKeys()
        for event in found where remembered.contains(event.id) && used.insert(event.key(on: day)).inserted {
            try store.save(task(from: event))
        }
        events = found.filter { !used.contains($0.key(on: day)) && $0.end > now() }
    }

    private func task(from event: CalendarEvent) -> TaskItem {
        TaskItem(
            title: event.title, startsOn: day, dueMinute: event.isAllDay ? nil : minutes(of: event.start),
            createdAt: now(), eventKey: event.key(on: day))
    }

    func connectCalendar() async throws {
        _ = await calendar?.requestAccess()
        try refresh()
    }

    /// Turns an event into a task that is still to do.
    func accept(_ event: CalendarEvent) throws {
        try refresh()
        guard events.contains(where: { $0.id == event.id }) else { return }
        try store.save(task(from: event))
        if event.isRepeating { try store.rememberEvent(event.id) }
        try refresh()
    }

    func toggle(_ item: ListedTask) throws {
        try refresh()
        lastDrop?.beer = nil
        if let tick = done.first(where: { $0.key == item.key }) {
            try untick(tick)
        } else {
            try tick(item.key)
        }
    }

    private func tick(_ key: OccurrenceKey) throws {
        guard var task = tasks.first(where: { $0.id == key.taskID }) else { return }
        let moves = task.moveCount
        // A repeating task pays for its moves once.
        if task.repeats != .none { task.moveCount = 0 }

        let isInToday = today.contains { $0.key == key }
        if isInToday { mug.tick(key, open: Self.open(today), moves: moves) }
        let isInWeek = week.contains { $0.key == key }
        barrel.tick(key, open: Self.open(week) + (isInWeek ? 0 : 1), moves: moves)

        let completion = Completion(key: key, day: day, at: now(), moves: moves)
        try store.complete(completion, task: task, mug: mug, barrel: barrel, day: day)
        try store.setState(Self.spilledKey, nil)
        try refresh()
        let isAllDone = isInToday && Self.open(today) == 0
        reaction = Reaction(mood: isAllDone ? .proudOfYou : .trustMeBro, id: (reaction?.id ?? 0) + 1)
    }

    private func untick(_ tick: Completion) throws {
        guard var task = tasks.first(where: { $0.id == tick.key.taskID }) else { return }
        if task.repeats != .none { task.moveCount = tick.moves }
        mug.untick(tick.key)
        barrel.untick(tick.key)
        try store.uncomplete(tick.key, task: task, mug: mug, barrel: barrel, day: day)
        try refresh()
    }

    func doToday(_ id: UUID) throws {
        try refresh()
        guard let task = tasks.first(where: { $0.id == id }) else { return }
        try store.save(Decisions.doToday(task, on: day))
        try refresh()
    }

    func move(_ id: UUID, to target: Day) throws {
        try refresh()
        guard let task = tasks.first(where: { $0.id == id }) else { return }
        lastDrop?.beer = nil
        try saveAndSettle(Decisions.move(task, to: target))
    }

    func drop(_ id: UUID) throws {
        try refresh()
        guard let task = tasks.first(where: { $0.id == id }) else { return }
        // Otherwise a repeating event would bring it back tomorrow.
        let event = task.eventKey?.replacing(/@\d{4}-\d{2}-\d{2}$/, with: "")
        let remembered = try event.flatMap { try store.rememberedEvents().contains($0) ? $0 : nil }
        if let remembered { try store.forgetEvent(remembered) }
        lastDrop = Drop(task: task, beer: (mug, barrel, day), event: remembered)
        try saveAndSettle(Decisions.drop(task, at: now()))
    }

    func undoDrop() throws {
        guard let drop = lastDrop else { return }
        lastDrop = nil
        if let event = drop.event { try store.rememberEvent(event) }
        try refresh()
        if let beer = drop.beer, beer.day == day {
            try store.save(drop.task, mug: beer.mug, barrel: beer.barrel, day: day)
        } else {
            try store.save(drop.task)
        }
        try refresh()
    }

    /// Saves a task that is leaving a list. If nothing is left to do there, what was done fills the glass.
    private func saveAndSettle(_ task: TaskItem) throws {
        let changed = tasks.map { $0.id == task.id ? task : $0 }
        mug.settle(open: Self.open(Planner.today(changed, done, on: day)))
        barrel.settle(open: Self.open(Planner.week(changed, done, on: day)))
        try store.save(task, mug: mug, barrel: barrel, day: day)
        try refresh()
    }

    /// Spills once a day for each task still waiting for a decision.
    func spillIgnored() throws {
        try refresh()
        let ignored = today.filter(\.needsDecision)
        guard !ignored.isEmpty else { return }
        lastDrop?.beer = nil
        for item in ignored { mug.spill(item.key) }
        try store.saveMug(mug, on: day)
        try store.setState(Self.spilledKey, day.iso)
        try refresh()
    }

    private static func open(_ list: [ListedTask]) -> Int { list.count { !$0.isDone } }
}
