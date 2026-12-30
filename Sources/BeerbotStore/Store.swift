import BeerbotCore
import Foundation
import GRDB

/// Everything Beerbot remembers, in one SQLite file on this Mac.
public final class Store: Sendable {
    private let db: DatabaseQueue

    /// Use ":memory:" for a store that is thrown away.
    public init(path: String) throws {
        db = try DatabaseQueue(path: path)
        try Self.migrator.migrate(db)
    }

    private static var migrator: DatabaseMigrator {
        var migrator = DatabaseMigrator()
        migrator.registerMigration("v1") { db in
            try db.execute(sql: """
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
                """)
        }
        migrator.registerMigration("v2") { db in
            try db.execute(sql: """
                ALTER TABLE task ADD COLUMN isPersonal INTEGER NOT NULL DEFAULT 0;
                CREATE TABLE report (lastDay TEXT PRIMARY KEY, json TEXT NOT NULL);
                """)
        }
        // A moved occurrence of a repeating event was "series/RID=planned time@day found". Now it is "series@day planned".
        migrator.registerMigration("v3") { db in
            for key in try String.fetchAll(db, sql: "SELECT DISTINCT eventKey FROM task WHERE eventKey LIKE '%/RID=%'") {
                guard let old = key.wholeMatch(of: /(.+)\/RID=(\d+)@\d{4}-\d{2}-\d{2}/), let planned = Double(old.2) else { continue }
                let day = Day(Date(timeIntervalSinceReferenceDate: planned), in: .current)
                try db.execute(sql: "UPDATE task SET eventKey = ? WHERE eventKey = ?", arguments: ["\(old.1)@\(day.iso)", key])
            }
            for key in try String.fetchAll(db, sql: "SELECT key FROM rememberedEvent WHERE key LIKE '%/RID=%'") {
                try db.execute(sql: "INSERT OR IGNORE INTO rememberedEvent VALUES (?)", arguments: [key.replacing(/\/RID=\d+$/, with: "")])
                try db.execute(sql: "DELETE FROM rememberedEvent WHERE key = ?", arguments: [key])
            }
        }
        return migrator
    }

    // MARK: Tasks

    public func tasks() throws -> [TaskItem] {
        try db.read { try Row.fetchAll($0, sql: "SELECT * FROM task").map(Self.task) }
    }

    /// Leaves out dropped tasks and one-off tasks finished before `day`.
    /// Use the same day for `completions(since:)`, or old finished tasks would look open.
    public func activeTasks(since day: Day) throws -> [TaskItem] {
        try db.read {
            try Row.fetchAll($0, sql: """
                SELECT * FROM task WHERE droppedAt IS NULL AND NOT (repeats = 'none' AND EXISTS (
                    SELECT 1 FROM completion WHERE taskID = task.id AND day < ?))
                """, arguments: [day.iso]).map(Self.task)
        }
    }

    public func save(_ task: TaskItem) throws {
        try db.write { try Self.write(task, $0) }
    }

    /// A drop, a move or an undo, together with what it does to the beer.
    public func save(_ task: TaskItem, mug: BeerLedger, barrel: BeerLedger, day: Day) throws {
        try db.write {
            try Self.write(task, $0)
            try Self.write(mug, barrel, day, $0)
        }
    }

    // MARK: Ticks

    public func completions(since day: Day) throws -> [Completion] {
        try db.read {
            try Row.fetchAll($0, sql: "SELECT * FROM completion WHERE day >= ?", arguments: [day.iso]).map(Self.completion)
        }
    }

    public func complete(_ c: Completion, task: TaskItem, mug: BeerLedger, barrel: BeerLedger, day: Day) throws {
        try db.write {
            try Self.write(task, $0)
            try Self.write(mug, barrel, day, $0)
            try $0.execute(
                sql: "INSERT INTO completion (taskID, period, day, at, moves) VALUES (?, ?, ?, ?, ?)",
                arguments: [c.key.taskID.uuidString, c.key.period.iso, c.day.iso, c.at.timeIntervalSinceReferenceDate, c.moves])
        }
    }

    public func uncomplete(_ key: OccurrenceKey, task: TaskItem, mug: BeerLedger, barrel: BeerLedger, day: Day) throws {
        try db.write {
            try Self.write(task, $0)
            try Self.write(mug, barrel, day, $0)
            try $0.execute(
                sql: "DELETE FROM completion WHERE taskID = ? AND period = ?",
                arguments: [key.taskID.uuidString, key.period.iso])
        }
    }

    // MARK: Beer

    /// Empty if nothing was saved for that day.
    public func mug(on day: Day) throws -> BeerLedger {
        try db.read { try Self.ledger("mug", day, $0) }
    }

    /// Empty if nothing was saved for that week.
    public func barrel(weekOf day: Day) throws -> BeerLedger {
        try db.read { try Self.ledger("barrel", day.weekStart, $0) }
    }

    public func saveMug(_ ledger: BeerLedger, on day: Day) throws {
        try db.write { try Self.write(ledger, "mug", day, $0) }
    }

    public func saveBarrel(_ ledger: BeerLedger, weekOf day: Day) throws {
        try db.write { try Self.write(ledger, "barrel", day.weekStart, $0) }
    }

    /// How many tasks spilled beer, day by day.
    public func spills(from first: Day, to last: Day) throws -> Int {
        try db.read {
            try String.fetchAll(
                $0, sql: "SELECT json FROM ledger WHERE kind = 'mug' AND day BETWEEN ? AND ?", arguments: [first.iso, last.iso]
            ).reduce(0) { try $0 + Self.decodeLedger($1).spillCount }
        }
    }

    // MARK: Reports

    public func report(lastDay: Day) throws -> WeekReport? {
        try db.read { try String.fetchOne($0, sql: "SELECT json FROM report WHERE lastDay = ?", arguments: [lastDay.iso]) }
            .map(Self.decodeReport)
    }

    public func save(_ report: WeekReport) throws {
        let json = String(decoding: try JSONEncoder().encode(report), as: UTF8.self)
        try db.write { try $0.execute(sql: "INSERT OR REPLACE INTO report VALUES (?, ?)", arguments: [report.lastDay.iso, json]) }
    }

    /// Oldest first.
    public func reportDays() throws -> [Day] {
        try db.read { try String.fetchAll($0, sql: "SELECT lastDay FROM report ORDER BY lastDay") }.map(Self.day)
    }

    private static func decodeReport(_ json: String) throws -> WeekReport {
        try JSONDecoder().decode(WeekReport.self, from: Data(json.utf8))
    }

    // MARK: Small things

    public func rememberedEvents() throws -> Set<String> {
        try db.read { try String.fetchSet($0, sql: "SELECT key FROM rememberedEvent") }
    }

    public func rememberEvent(_ key: String) throws {
        try db.write { try $0.execute(sql: "INSERT OR IGNORE INTO rememberedEvent VALUES (?)", arguments: [key]) }
    }

    public func forgetEvent(_ key: String) throws {
        try db.write { try $0.execute(sql: "DELETE FROM rememberedEvent WHERE key = ?", arguments: [key]) }
    }

    /// Events that already became a task, dropped ones included.
    public func eventKeys() throws -> Set<String> {
        try db.read { try String.fetchSet($0, sql: "SELECT eventKey FROM task WHERE eventKey IS NOT NULL") }
    }

    /// The newest task made from a repeating event.
    public func lastTask(ofEvent id: String) throws -> TaskItem? {
        try db.read {
            try Row.fetchOne($0, sql: """
                SELECT * FROM task WHERE length(eventKey) = length(?1) + 11 AND substr(eventKey, 1, length(?1) + 1) = ?1 || '@'
                ORDER BY substr(eventKey, -10) DESC LIMIT 1
                """, arguments: [id]).map(Self.task)
        }
    }

    public func state(_ key: String) throws -> String? {
        try db.read { try String.fetchOne($0, sql: "SELECT value FROM state WHERE key = ?", arguments: [key]) }
    }

    public func setState(_ key: String, _ value: String?) throws {
        try db.write {
            if let value {
                try $0.execute(sql: "INSERT OR REPLACE INTO state VALUES (?, ?)", arguments: [key, value])
            } else {
                try $0.execute(sql: "DELETE FROM state WHERE key = ?", arguments: [key])
            }
        }
    }

    public func exportJSON() throws -> Data {
        let export = try db.read { db in
            func ledgers(_ kind: String) throws -> [String: BeerLedger] {
                let rows = try Row.fetchAll(db, sql: "SELECT day, json FROM ledger WHERE kind = ?", arguments: [kind])
                return try Dictionary(uniqueKeysWithValues: rows.map { ($0["day"], try Self.decodeLedger($0["json"])) })
            }
            return Export(
                tasks: try Row.fetchAll(db, sql: "SELECT * FROM task ORDER BY createdAt").map(Self.task),
                completions: try Row.fetchAll(db, sql: "SELECT * FROM completion ORDER BY at").map(Self.completion),
                mugs: try ledgers("mug"),
                barrels: try ledgers("barrel"),
                rememberedEvents: try String.fetchAll(db, sql: "SELECT key FROM rememberedEvent ORDER BY key"),
                reports: try String.fetchAll(db, sql: "SELECT json FROM report ORDER BY lastDay").map(Self.decodeReport))
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(export)
    }

    // MARK: Rows

    private static func write(_ task: TaskItem, _ db: Database) throws {
        // An upsert, because replacing the row would break the link from its ticks.
        try db.execute(sql: """
            INSERT INTO task (id, title, repeats, startsOn, dueMinute, createdAt, pinnedOn, moveCount, droppedAt, eventKey, isPersonal)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(id) DO UPDATE SET title = excluded.title, repeats = excluded.repeats, startsOn = excluded.startsOn,
                dueMinute = excluded.dueMinute, createdAt = excluded.createdAt, pinnedOn = excluded.pinnedOn,
                moveCount = excluded.moveCount, droppedAt = excluded.droppedAt, eventKey = excluded.eventKey,
                isPersonal = excluded.isPersonal
            """, arguments: [
                task.id.uuidString, task.title, text(task.repeats), task.startsOn.iso, task.dueMinute,
                task.createdAt.timeIntervalSinceReferenceDate, task.pinnedOn?.iso, task.moveCount,
                task.droppedAt?.timeIntervalSinceReferenceDate, task.eventKey, task.isPersonal,
            ])
    }

    private static func write(_ mug: BeerLedger, _ barrel: BeerLedger, _ day: Day, _ db: Database) throws {
        try write(mug, "mug", day, db)
        try write(barrel, "barrel", day.weekStart, db)
    }

    private static func write(_ ledger: BeerLedger, _ kind: String, _ day: Day, _ db: Database) throws {
        let json = String(decoding: try JSONEncoder().encode(ledger), as: UTF8.self)
        try db.execute(sql: "INSERT OR REPLACE INTO ledger VALUES (?, ?, ?)", arguments: [kind, day.iso, json])
    }

    private static func ledger(_ kind: String, _ day: Day, _ db: Database) throws -> BeerLedger {
        let json = try String.fetchOne(db, sql: "SELECT json FROM ledger WHERE kind = ? AND day = ?", arguments: [kind, day.iso])
        return try json.map(decodeLedger) ?? BeerLedger()
    }

    private static func decodeLedger(_ json: String) throws -> BeerLedger {
        try JSONDecoder().decode(BeerLedger.self, from: Data(json.utf8))
    }

    private static func task(_ row: Row) throws -> TaskItem {
        TaskItem(
            id: try id(row["id"]), title: row["title"], repeats: try repeats(row["repeats"]), startsOn: try day(row["startsOn"]),
            dueMinute: row["dueMinute"], createdAt: Date(timeIntervalSinceReferenceDate: row["createdAt"]),
            pinnedOn: try (row["pinnedOn"] as String?).map(day), moveCount: row["moveCount"],
            droppedAt: (row["droppedAt"] as Double?).map(Date.init(timeIntervalSinceReferenceDate:)), eventKey: row["eventKey"],
            isPersonal: row["isPersonal"])
    }

    private static func completion(_ row: Row) throws -> Completion {
        Completion(
            key: OccurrenceKey(taskID: try id(row["taskID"]), period: try day(row["period"])),
            day: try day(row["day"]), at: Date(timeIntervalSinceReferenceDate: row["at"]), moves: row["moves"])
    }

    private static func id(_ text: String) throws -> UUID {
        guard let id = UUID(uuidString: text) else { throw StoreError.unreadable(text) }
        return id
    }

    private static func day(_ text: String) throws -> Day {
        guard let day = Day(iso: text) else { throw StoreError.unreadable(text) }
        return day
    }

    private static func text(_ repeats: Repeat) -> String {
        switch repeats {
        case .none: "none"
        case .daily: "daily"
        case .weekdays: "weekdays"
        case .weekly: "weekly"
        case .monthly(let day): "monthly:\(day)"
        }
    }

    private static func repeats(_ text: String) throws -> Repeat {
        switch text {
        case "none": return .none
        case "daily": return .daily
        case "weekdays": return .weekdays
        case "weekly": return .weekly
        default:
            guard text.hasPrefix("monthly:"), let day = Int(text.dropFirst(8)) else { throw StoreError.unreadable(text) }
            return .monthly(day: day)
        }
    }
}

public enum StoreError: Error, Equatable {
    case unreadable(String)
}

/// The shape of the exported file. Beer levels are listed by day, or by the Monday of the week.
struct Export: Codable {
    var tasks: [TaskItem]
    var completions: [Completion]
    var mugs: [String: BeerLedger]
    var barrels: [String: BeerLedger]
    var rememberedEvents: [String]
    var reports: [WeekReport]
}
