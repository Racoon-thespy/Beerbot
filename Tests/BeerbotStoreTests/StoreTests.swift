import BeerbotCore
import Foundation
import SQLite3
import Testing
@testable import BeerbotStore

private func dec(_ day: Int) -> Day { Day(2026, 12, day) }
private let now = Date(timeIntervalSinceReferenceDate: 820_000_000.123456)

@Suite struct StoreTests {
    private func full(_ repeats: Repeat = .none) -> TaskItem {
        TaskItem(title: "it's \"quoted\" 🍺", repeats: repeats, startsOn: dec(25), dueMinute: 1020, createdAt: now,
                 pinnedOn: dec(26), moveCount: 2, droppedAt: now, eventKey: "event-1", isPersonal: true)
    }

    private func tick(_ task: TaskItem, on day: Day, moves: Int = 0) -> Completion {
        Completion(key: Planner.key(for: task, on: day), day: day, at: now, moves: moves)
    }

    private func beer(_ key: OccurrenceKey) -> BeerLedger {
        var beer = BeerLedger()
        beer.tick(key, open: 2, moves: 0)
        return beer
    }

    @Test func everyFieldSurvivesReopen() throws {
        let path = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).sqlite").path
        defer { try? FileManager.default.removeItem(atPath: path) }
        let tasks = [Repeat.none, .daily, .weekdays, .weekly, .monthly(day: 31)].map(full)
        do {
            let store = try Store(path: path)
            try tasks.forEach(store.save)
        }
        #expect(Set(try Store(path: path).tasks()) == Set(tasks))
    }

    @Test func savingAgainReplaces() throws {
        let store = try Store(path: ":memory:")
        var task = full()
        try store.save(task)
        task.title = "new"
        task.droppedAt = nil
        try store.save(task)
        #expect(try store.tasks() == [task])
    }

    @Test func mugIsFreshEachDayAndBarrelEachMonday() throws {
        let store = try Store(path: ":memory:")
        let beer = beer(OccurrenceKey(taskID: UUID(), period: dec(27)))
        try store.saveMug(beer, on: dec(27))
        try store.saveBarrel(beer, weekOf: dec(27))
        #expect(try store.mug(on: dec(28)) == BeerLedger())
        #expect(try store.barrel(weekOf: dec(28)) == BeerLedger())
        #expect(try store.mug(on: dec(27)) == beer)
        #expect(try store.barrel(weekOf: dec(21)) == beer)
    }

    @Test func completeSavesEverythingTogether() throws {
        let store = try Store(path: ":memory:")
        var task = full(.daily)
        try store.save(task)
        let c = tick(task, on: dec(25), moves: 2)
        task.moveCount = 0
        try store.complete(c, task: task, mug: beer(c.key), barrel: beer(c.key), day: dec(25))
        #expect(try store.completions(since: dec(25)) == [c])
        #expect(try store.tasks() == [task])
        #expect(try store.mug(on: dec(25)).level == 0.5)
        task.moveCount = 2
        try store.uncomplete(c.key, task: task, mug: BeerLedger(), barrel: BeerLedger(), day: dec(25))
        #expect(try store.completions(since: dec(1)).isEmpty)
        #expect(try store.tasks() == [task])
        #expect(try store.barrel(weekOf: dec(25)).level == 0)
    }

    @Test func failedCompleteChangesNothing() throws {
        let store = try Store(path: ":memory:")
        let task = full()
        try store.save(task)
        let c = tick(task, on: dec(25))
        try store.complete(c, task: task, mug: beer(c.key), barrel: beer(c.key), day: dec(25))
        var changed = task
        changed.title = "changed"
        #expect(throws: (any Error).self) {
            try store.complete(c, task: changed, mug: BeerLedger(), barrel: BeerLedger(), day: dec(25))
        }
        #expect(try store.completions(since: dec(1)) == [c])
        #expect(try store.tasks() == [task])
        #expect(try store.mug(on: dec(25)).level == 0.5)
        #expect(try store.barrel(weekOf: dec(25)).level == 0.5)
    }

    @Test func oldFinishedTasksStayAwayInsteadOfReopening() throws {
        let store = try Store(path: ":memory:")
        let old = TaskItem(title: "old", startsOn: dec(1), createdAt: now)
        let recent = TaskItem(title: "recent", startsOn: dec(1), createdAt: now)
        let open = TaskItem(title: "open", startsOn: dec(1), createdAt: now)
        let daily = TaskItem(title: "daily", repeats: .daily, startsOn: dec(1), createdAt: now)
        for task in [old, recent, open, daily, full()] { try store.save(task) }
        for (task, day) in [(old, dec(2)), (recent, dec(20)), (daily, dec(2))] {
            try store.complete(tick(task, on: day), task: task, mug: BeerLedger(), barrel: BeerLedger(), day: day)
        }
        #expect(Set(try store.activeTasks(since: dec(10)).map(\.title)) == ["recent", "open", "daily"])
        #expect(try store.completions(since: dec(10)).count == 1)
    }

    @Test func remembersEventsAndState() throws {
        let store = try Store(path: ":memory:")
        try store.rememberEvent("a")
        try store.rememberEvent("a")
        #expect(try store.rememberedEvents() == ["a"])
        #expect(try store.state("spilled") == nil)
        try store.setState("spilled", "yes")
        #expect(try store.state("spilled") == "yes")
        try store.setState("spilled", nil)
        #expect(try store.state("spilled") == nil)
    }

    @Test func exportHasEverything() throws {
        let store = try Store(path: ":memory:")
        let dropped = full(), done = TaskItem(title: "done", startsOn: dec(25), createdAt: now)
        try store.save(dropped)
        try store.save(done)
        let c = tick(done, on: dec(25))
        try store.complete(c, task: done, mug: beer(c.key), barrel: beer(c.key), day: dec(25))
        try store.rememberEvent("standup")
        let report = weekReport(lastDay: dec(31), asOf: dec(31), tasks: [done], done: [c], spills: 0) { _ in nil }
        try store.save(report)
        let export = try JSONDecoder().decode(Export.self, from: store.exportJSON())
        #expect(Set(export.tasks) == [dropped, done])
        #expect(export.completions == [c])
        #expect(export.mugs == ["2026-12-25": beer(c.key)])
        #expect(export.barrels == ["2026-12-21": beer(c.key)])
        #expect(export.rememberedEvents == ["standup"])
        #expect(export.reports == [report])
    }

    /// A file as Version 1 left it.
    private func versionOneFile(_ task: UUID) throws -> String {
        let path = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).sqlite").path
        var db: OpaquePointer?
        defer { sqlite3_close(db) }
        #expect(sqlite3_open(path, &db) == SQLITE_OK)
        let status = sqlite3_exec(db, """
            CREATE TABLE grdb_migrations (identifier TEXT NOT NULL PRIMARY KEY);
            INSERT INTO grdb_migrations VALUES ('v1');
            CREATE TABLE task (
                id TEXT PRIMARY KEY, title TEXT NOT NULL, repeats TEXT NOT NULL, startsOn TEXT NOT NULL,
                dueMinute INTEGER, createdAt REAL NOT NULL, pinnedOn TEXT, moveCount INTEGER NOT NULL,
                droppedAt REAL, eventKey TEXT);
            CREATE TABLE completion (
                taskID TEXT NOT NULL REFERENCES task(id), period TEXT NOT NULL, day TEXT NOT NULL,
                at REAL NOT NULL, moves INTEGER NOT NULL, PRIMARY KEY (taskID, period));
            CREATE INDEX completionDay ON completion(day);
            CREATE TABLE ledger (kind TEXT NOT NULL, day TEXT NOT NULL, json TEXT NOT NULL, PRIMARY KEY (kind, day));
            CREATE TABLE rememberedEvent (key TEXT PRIMARY KEY);
            CREATE TABLE state (key TEXT PRIMARY KEY, value TEXT NOT NULL);
            INSERT INTO task VALUES ('\(task.uuidString)', 'old', 'daily', '2026-12-25', NULL, 0, NULL, 1, NULL, NULL);
            INSERT INTO completion VALUES ('\(task.uuidString)', '2026-12-25', '2026-12-25', 0, 0);
            """, nil, nil, nil)
        #expect(status == SQLITE_OK)
        return path
    }

    @Test func aListFromVersionOneOpensUnchanged() throws {
        let id = UUID()
        let path = try versionOneFile(id)
        defer { try? FileManager.default.removeItem(atPath: path) }
        var task = TaskItem(
            id: id, title: "old", repeats: .daily, startsOn: dec(25), createdAt: Date(timeIntervalSinceReferenceDate: 0), moveCount: 1)
        do {
            let store = try Store(path: path)
            #expect(try store.tasks() == [task])
            #expect(try store.tasks().map(\.isPersonal) == [false])
            #expect(try store.completions(since: dec(1)).count == 1)
            task.isPersonal = true
            try store.save(task)
        }
        #expect(try Store(path: path).tasks() == [task])
    }

    @Test func reportsAreKeptByTheirLastDay() throws {
        let store = try Store(path: ":memory:")
        func report(_ day: Day, spills: Int) -> WeekReport {
            weekReport(lastDay: day, asOf: day, tasks: [], done: [], spills: spills) { _ in nil }
        }
        for (day, spills) in [(dec(31), 1), (dec(24), 2), (dec(31), 3)] { try store.save(report(day, spills: spills)) }
        #expect(try store.reportDays() == [dec(24), dec(31)])
        #expect(try store.report(lastDay: dec(31)) == report(dec(31), spills: 3))
        #expect(try store.report(lastDay: dec(17)) == nil)
    }

    @Test func spillsAreCountedAcrossDays() throws {
        let store = try Store(path: ":memory:")
        for day in [dec(24), dec(25), dec(31)] {
            var mug = BeerLedger()
            for _ in 0..<2 { mug.spill(OccurrenceKey(taskID: UUID(), period: day)) }
            try store.saveMug(mug, on: day)
            try store.saveBarrel(mug, weekOf: day)
        }
        #expect(try store.spills(from: dec(25), to: dec(31)) == 4)
    }

    /// Before version 3, a moved occurrence was saved with its planned time in the id and the day it was found.
    @Test func movedOccurrencesGetTheNameOfTheirSeries() throws {
        let path = FileManager.default.temporaryDirectory.appending(path: "\(UUID()).sqlite").path
        defer { try? FileManager.default.removeItem(atPath: path) }
        // Noon, so it is the 24th nearly everywhere.
        let planned = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 24, hour: 12))!
        let rid = Int(planned.timeIntervalSinceReferenceDate)
        var moved = TaskItem(title: "moved", startsOn: Day(iso: "2026-12-30")!, createdAt: planned)
        moved.eventKey = "abc/RID=\(rid)@2026-12-30"
        var plain = TaskItem(title: "plain", startsOn: Day(iso: "2026-12-30")!, createdAt: planned)
        plain.eventKey = "xyz@2026-12-30"
        try {
            let store = try Store(path: path)
            try store.save(moved); try store.save(plain)
            try store.rememberEvent("abc/RID=\(rid)"); try store.rememberEvent("abc")
            try store.rememberEvent("xyz")
        }()
        var db: OpaquePointer?
        #expect(sqlite3_open(path, &db) == SQLITE_OK)
        #expect(sqlite3_exec(db, "DELETE FROM grdb_migrations WHERE identifier = 'v3'", nil, nil, nil) == SQLITE_OK)
        sqlite3_close(db)
        let store = try Store(path: path)
        #expect(try store.eventKeys() == ["abc@2026-12-24", "xyz@2026-12-30"])
        #expect(try store.rememberedEvents() == ["abc", "xyz"])
        #expect(try store.tasks().allSatisfy { $0.startsOn == Day(iso: "2026-12-30")! })
    }
}
