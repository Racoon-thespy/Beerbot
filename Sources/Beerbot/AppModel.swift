import BeerbotCore
import BeerbotStore
import Foundation
import Observation

/// The one place that changes anything.
@MainActor @Observable
final class AppModel {
    private(set) var today: [ListedTask] = []
    private(set) var week: [ListedTask] = []
    private(set) var month: [ListedTask] = []
    /// Today's calendar events that are not tasks and have not ended.
    private(set) var events: [CalendarEvent] = []
    private(set) var hasCalendarAccess = false
    /// Access was asked for and not given.
    private(set) var calendarRefused = false
    /// What is left to drink today.
    private(set) var mugLevel = 1.0
    /// What he drank this week.
    private(set) var barrelLevel = 0.0
    private(set) var mood = Mood.slowSip
    /// Goes up by one each time he should take a drink.
    private(set) var drinks = 0
    private(set) var day: Day
    /// The last days of all reports, oldest first. The current week comes last.
    private(set) var reportDays: [Day] = []
    /// What he is saying, and why.
    private(set) var line: String?
    private(set) var moment: Moment?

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
    /// Tasks for some time this week or this month. He does not ask about them, even if that is already today.
    @ObservationIgnored private var quiet: Set<UUID> = []
    @ObservationIgnored private var voice = Voice()

    private struct Drop {
        var task: TaskItem
        /// Missing once something else has changed the beer.
        var beer: (mug: BeerLedger, barrel: BeerLedger, day: Day)?
        /// The repeating event it came from, if it was being remembered.
        var event: String?
    }

    private static let spilledKey = "spilledSinceLastTick"
    private static let quietKey = "notNudgedTasks"
    private static let reportedKey = "reportsSavedUpTo"
    private static let missedKey = "missedBeforeMove"
    private static let eventTimesKey = "eventTimes"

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

    /// When something on today's list changes by itself, in minutes after midnight.
    var wakeMinutes: [Int] {
        let ends = events.map(\.end).filter { Day($0, in: timeZone()) == day }
        return today.filter { !$0.isDone }.compactMap(\.task.dueMinute) + ends.map(minutes)
    }

    /// Open tasks he has not asked about yet, with the minute he should. `nudged` has the day he last asked.
    private func nudges(nudged: [UUID: Day]) -> [(task: TaskItem, minute: Int)] {
        today.compactMap { item in
            let task = item.task
            // Old tasks have reminders of their own, and events were not typed in.
            guard !item.isDone, !item.needsDecision, task.eventKey == nil, !quiet.contains(task.id),
                  task.repeats == .none ? nudged[task.id] == nil : nudged[task.id] != day,
                  let minute = nudgeMinute(
                    for: task, addedOn: Day(task.createdAt, in: timeZone()), at: minutes(of: task.createdAt), on: day)
            else { return nil }
            return (task, minute)
        }
    }

    func nudgesDue(nudged: [UUID: Day]) -> [TaskItem] {
        guard Nudge.hours.contains(minute) else { return [] }
        return nudges(nudged: nudged).filter { $0.minute <= minute }.map(\.task)
    }

    /// `wakeMinutes` and the nudges still to come. One that had to wait gets the next minute.
    func wakeMinutes(nudged: [UUID: Day]) -> [Int] {
        let next = nudges(nudged: nudged).map { max($0.minute, minute + 1) }
        return wakeMinutes + next.filter(Nudge.hours.contains)
    }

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
        quiet = try savedQuiet()
        mug = try store.mug(on: day)
        barrel = try store.barrel(weekOf: day)
        today = Planner.today(tasks, done, on: day)
        week = Planner.week(tasks, done, on: day)
        month = Planner.month(tasks, done, on: day)
        // This saves and comes back here.
        if try followMeetings() { return }
        mugLevel = mug.left
        barrelLevel = barrel.level
        mood = restingMood(MoodInput(
            today: today, day: day, minute: minute, spilledSinceLastTick: try store.state(Self.spilledKey) != nil))
        if let moment, !isTrue(moment) { say(situation) }
        // The list matters more than its history.
        do { try saveReports() } catch { NSLog("Beerbot could not save a report: \(error)") }
        reportDays = ((try? store.reportDays()) ?? []).filter { $0 < day } + [day.reportEnd]
    }

    // MARK: Reports

    /// The current week is worked out now. Earlier ones were saved when they ended.
    func report(endingOn lastDay: Day) throws -> WeekReport? {
        guard lastDay >= day else { return try store.report(lastDay: lastDay) }
        guard lastDay == day.reportEnd else { return nil }
        return try workOutReport(endingOn: lastDay, try store.tasks(), try store.completions(since: Self.longAgo))
    }

    func personalTasks() throws -> Set<UUID> { Set(try store.tasks().lazy.filter(\.isPersonal).map(\.id)) }

    private func workOutReport(endingOn lastDay: Day, _ tasks: [TaskItem], _ done: [Completion]) throws -> WeekReport {
        weekReport(
            lastDay: lastDay, asOf: day, tasks: tasks, done: done,
            spills: try store.spills(from: lastDay.adding(days: -6), to: lastDay), missedBeforeMove: try missedBeforeMove()
        ) { $0.droppedAt.map { Day($0, in: self.timeZone()) } }
    }

    private func missedBeforeMove() throws -> Set<OccurrenceKey> {
        guard let text = try store.state(Self.missedKey) else { return [] }
        return (try? JSONDecoder().decode(Set<OccurrenceKey>.self, from: Data(text.utf8))) ?? []
    }

    /// Only the current week matters, because the ones before are saved.
    private func rememberMisses(of task: TaskItem) throws {
        let first = day.reportEnd.adding(days: -6)
        let new = Planner.missed(task, ticked: Set(done.map(\.key)), from: first, before: day)
        guard !new.isEmpty else { return }
        let known = try missedBeforeMove().filter { $0.period >= first }.union(new)
        try store.setState(Self.missedKey, String(decoding: JSONEncoder().encode(known), as: UTF8.self))
    }

    /// Saves every finished week that has something in it, once.
    private func saveReports() throws {
        let newest = day.reportEnd.adding(days: -7)
        let saved = try store.state(Self.reportedKey).flatMap(Day.init(iso:))
        guard saved != newest else { return }
        // After flying west a saved week can go on. It is saved again when it is over.
        if saved.map({ $0 < newest }) ?? true {
            // The quick lists leave out dropped tasks and old ticks.
            let tasks = try store.tasks(), done = try store.completions(since: Self.longAgo)
            let firstDay = (done.map(\.day) + tasks.map { Day($0.createdAt, in: timeZone()) }).min()
            var lastDay = saved?.adding(days: 7) ?? (firstDay ?? day).reportEnd
            while lastDay <= newest {
                let report = try workOutReport(endingOn: lastDay, tasks, done)
                if !report.isEmpty { try store.save(report) }
                lastDay = lastDay.adding(days: 7)
            }
        }
        try store.setState(Self.reportedKey, newest.iso)
    }

    private static let longAgo = Day(2000, 1, 1)

    // MARK: Talking

    /// Says something about how things stand, or nothing if there is nothing to say.
    func speak() { say(situation) }

    func speak(at slot: ReminderSlot) {
        say(slot == .spill ? .spilled : waitingDays.map { .waiting(days: $0) } ?? situation)
    }

    /// Tasks that were added five hours ago and are still open.
    func speak(about names: [String]) { say(.nudge(names)) }

    func speakAboutReport() { say(.reportReady) }

    func emptyLine() -> String { voice.line(for: .emptyList) }
    func verdict(on report: WeekReport) -> String { voice.line(for: .report(finished: report.finished.count, total: report.total)) }

    /// Matches the face he makes.
    private var situation: Moment? {
        if mood == .imFine { return .spilled }
        if let waitingDays { return .waiting(days: waitingDays) }
        return mood == .proudOfYou ? .dayDone : nil
    }

    private var waitingDays: Int? {
        today.filter(\.needsDecision).map { max(Decisions.age(of: $0.task, on: day), Decisions.misses(of: $0.task, done, on: day)) }.max()
    }

    private func isTrue(_ moment: Moment) -> Bool {
        switch moment {
        case .waiting(let days): waitingDays == days
        case .spilled: mood == .imFine
        case .dayDone: mood == .proudOfYou
        case .ticked, .emptyList, .report, .reportReady: true
        case .nudge(let names): names.allSatisfy { name in today.contains { !$0.isDone && $0.task.title == name } }
        }
    }

    private func say(_ moment: Moment?) {
        self.moment = moment
        line = moment.map { voice.line(for: $0) }
    }

    private func savedQuiet() throws -> Set<UUID> {
        guard let text = try store.state(Self.quietKey) else { return [] }
        return (try? JSONDecoder().decode(Set<UUID>.self, from: Data(text.utf8))) ?? []
    }

    /// `isQuiet` is for a task meant for some time this week or this month.
    func add(_ q: QuickAdd, isQuiet: Bool = false) throws {
        let title = q.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        try refresh()
        let task = TaskItem(
            title: title, repeats: q.repeats, startsOn: q.day ?? day, dueMinute: q.minute, createdAt: now(),
            isPersonal: q.isPersonal)
        if isQuiet {
            let known = quiet.intersection(tasks.map(\.id)).union([task.id])
            try store.setState(Self.quietKey, String(decoding: JSONEncoder().encode(known), as: UTF8.self))
        }
        try store.save(task)
        try refresh()
    }

    /// Remembered events become tasks by themselves. The rest are only shown.
    private func readCalendar() throws {
        hasCalendarAccess = calendar?.hasAccess ?? false
        if hasCalendarAccess { calendarRefused = false }
        guard let calendar, hasCalendarAccess else { return events = [] }
        let found = calendar.events(on: day, in: timeZone())
        let remembered = try store.rememberedEvents()
        var used = try store.eventKeys()
        for event in found where remembered.contains(event.id) && used.insert(event.key(on: day, in: timeZone())).inserted {
            var task = task(from: event)
            // Marked once, it stays marked.
            task.isPersonal = try store.lastTask(ofEvent: event.id)?.isPersonal ?? false
            try store.save(task)
        }
        events = found.filter { !used.contains($0.key(on: day, in: timeZone())) && $0.end > now() }
    }

    private func task(from event: CalendarEvent) -> TaskItem {
        TaskItem(
            title: event.title, startsOn: day, dueMinute: event.isAllDay ? nil : minutes(of: event.start),
            createdAt: now(), eventKey: event.key(on: day, in: timeZone()))
    }

    /// When a meeting was, the last time he looked.
    private struct EventTime: Codable, Equatable {
        var day: Day
        var minute: Int?
    }

    /// Takes a task along when its meeting moves. Only a change of the meeting counts,
    /// so a task moved by hand stays there. True if a task changed.
    private func followMeetings() throws -> Bool {
        guard let calendar, hasCalendarAccess else { return false }
        let finished = Set(done.map(\.key.taskID))
        let open = tasks.filter { $0.eventKey != nil && !finished.contains($0.id) }
        guard !open.isEmpty else { return false }
        let tz = timeZone()
        var now: [String: EventTime] = [:]
        for event in calendar.events(from: day, to: day.adding(days: 60), in: tz) {
            let start = Day(event.start, in: tz)
            now[event.key(on: start, in: tz)] = EventTime(day: start, minute: event.isAllDay ? nil : minutes(of: event.start))
        }
        let saved = try store.state(Self.eventTimesKey)
        let before = saved.flatMap { try? JSONDecoder().decode([String: EventTime].self, from: Data($0.utf8)) } ?? [:]
        var known = before.filter { $0.value.day >= day.adding(days: -60) }
        var moved: TaskItem?
        for task in open {
            guard let key = task.eventKey, let new = now[key] else { continue }
            // A task from before this was remembered still has the first time of its meeting.
            let old = known[key] ?? (task.moveCount == 0 ? EventTime(day: task.startsOn, minute: task.dueMinute) : new)
            // One at a time. The next refresh finds the others.
            if new != old, moved != nil { known[key] = old; continue }
            known[key] = new
            guard new != old else { continue }
            var changed = task
            changed.dueMinute = new.minute
            if new.day != old.day, new.day >= day {
                changed.startsOn = new.day
                changed.pinnedOn = nil
            }
            if changed != task { moved = changed }
        }
        if known != before {
            try store.setState(Self.eventTimesKey, String(decoding: JSONEncoder().encode(known), as: UTF8.self))
        }
        guard let moved else { return false }
        lastDrop?.beer = nil
        try saveAndSettle(moved)
        return true
    }

    /// The answer comes later, as a change of the calendar.
    func fetchCalendarNews() {
        if let calendar, calendar.hasAccess { calendar.fetchNews() }
    }

    func connectCalendar() async throws {
        calendarRefused = await calendar?.requestAccess() == false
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
        drinks += 1
        say(isInToday && mood == .proudOfYou ? .dayDone : .ticked(isFirst: isInToday && today.count(where: \.isDone) == 1))
    }

    private func untick(_ tick: Completion) throws {
        guard var task = tasks.first(where: { $0.id == tick.key.taskID }) else { return }
        if task.repeats != .none { task.moveCount = tick.moves }
        mug.untick(tick.key)
        barrel.untick(tick.key)
        try store.uncomplete(tick.key, task: task, mug: mug, barrel: barrel, day: day)
        try refresh()
        speak()
    }

    func setPersonal(_ id: UUID, _ on: Bool) throws {
        try refresh()
        guard var task = tasks.first(where: { $0.id == id }) else { return }
        task.isPersonal = on
        try store.save(task)
        try refresh()
    }

    func doToday(_ id: UUID) throws {
        try refresh()
        guard let task = tasks.first(where: { $0.id == id }),
              !done.contains(where: { $0.key == Planner.key(for: task, on: day) }) else { return }
        try store.save(Decisions.doToday(task, on: day))
        try refresh()
    }

    func move(_ id: UUID, to target: Day) throws {
        try refresh()
        guard let task = tasks.first(where: { $0.id == id }) else { return }
        lastDrop?.beer = nil
        try rememberMisses(of: task)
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

    /// Saves a task that is leaving a list. If nothing is left to do there, what was done stands for all the beer.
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
        say(.spilled)
    }

    private static func open(_ list: [ListedTask]) -> Int { list.count { !$0.isDone } }
}
