import AppKit
import BeerbotCore
import BeerbotStore
import EventKit

/// Wakes up when something can happen: a reminder, five hours after a task was added, a task's own time, the end of an event, or a new day.
@MainActor final class Clock {
    var onReminder: ((ReminderSlot) -> Void)?

    /// Gets the names of tasks still open five hours after they were added.
    var onNudge: (([String]) -> Void)?

    /// He only asks once, so not while the screen is locked or off.
    var canBeSeen: () -> Bool = { true }

    private let model: AppModel
    private let store: Store
    private var timer: Timer?
    private var observers: [(NotificationCenter, any NSObjectProtocol)] = []

    private static let firedKey = "firedReminders"
    private static let nudgedKey = "nudgedTasks"

    private struct Fired: Codable {
        var day: Day
        var slots: Set<ReminderSlot>
    }

    init(model: AppModel, store: Store) {
        self.model = model
        self.store = store
    }

    func check() throws {
        try model.refresh()
        var fired = try savedSlots()
        guard let slot = reminder(
            day: model.day, minute: model.minute, decisionsWaiting: model.decisionsWaiting, alreadyFired: fired.slots
        ) else { return try nudge() }
        // Saved first, so that a crash cannot spill twice.
        fired.slots.insert(slot)
        try store.setState(Self.firedKey, String(decoding: JSONEncoder().encode(fired), as: UTF8.self))
        if slot == .spill { try model.spillIgnored() }
        onReminder?(slot)
    }

    /// Asks once about each task, or once a day about a daily one.
    private func nudge() throws {
        guard canBeSeen() else { return }
        var nudged = try savedNudges()
        let due = model.nudgesDue(nudged: nudged)
        guard !due.isEmpty else { return }
        let listed = Set(model.today.map(\.task.id))
        nudged = nudged.filter { $0.value == model.day || listed.contains($0.key) }
        for task in due { nudged[task.id] = model.day }
        try store.setState(Self.nudgedKey, String(decoding: JSONEncoder().encode(nudged), as: UTF8.self))
        onNudge?(due.map(\.title))
    }

    private func savedNudges() throws -> [UUID: Day] {
        guard let text = try store.state(Self.nudgedKey) else { return [:] }
        return (try? JSONDecoder().decode([UUID: Day].self, from: Data(text.utf8))) ?? [:]
    }

    private func savedSlots() throws -> Fired {
        if let text = try store.state(Self.firedKey),
           let fired = try? JSONDecoder().decode(Fired.self, from: Data(text.utf8)), fired.day == model.day {
            return fired
        }
        return Fired(day: model.day, slots: [])
    }

    /// Minutes after midnight. 1440 is the start of the next day.
    nonisolated static func nextCheck(after minute: Int, dueMinutes: [Int]) -> Int {
        (ReminderSlot.allCases.map(\.rawValue) + dueMinutes).filter { $0 > minute }.min() ?? 1440
    }

    // MARK: Running

    func start() {
        // A timer does not run during sleep, and the clock itself can change.
        observe(NSWorkspace.shared.notificationCenter, NSWorkspace.didWakeNotification)
        observe(NSWorkspace.shared.notificationCenter, NSWorkspace.screensDidWakeNotification)
        observe(NSWorkspace.shared.notificationCenter, NSWorkspace.sessionDidBecomeActiveNotification)
        observe(DistributedNotificationCenter.default(), Notification.Name("com.apple.screenIsUnlocked"))
        observe(.default, .NSSystemClockDidChange)
        observe(.default, .NSSystemTimeZoneDidChange)
        observe(.default, .NSCalendarDayChanged)
        observe(.default, .EKEventStoreChanged)
        // Back from System Settings, where calendar access may have changed.
        observe(.default, NSApplication.didBecomeActiveNotification)
        run()
    }

    var nextMinute: Int {
        // Unlocking or lighting the screen is a check of its own.
        let due = canBeSeen() ? model.wakeMinutes(nudged: (try? savedNudges()) ?? [:]) : model.wakeMinutes
        return Self.nextCheck(after: model.minute, dueMinutes: due)
    }

    /// Checks now and sets the timer for the next moment. Call it after tasks change too.
    func run() {
        do { try check() } catch { NSLog("Beerbot could not check the time: \(error)") }
        timer?.invalidate()
        let next = nextMinute
        let calendar = Calendar.current
        let midnight = calendar.startOfDay(for: Date())
        let date = next == 1440
            ? calendar.date(byAdding: .day, value: 1, to: midnight)
            : calendar.date(bySettingHour: next / 60, minute: next % 60, second: 0, of: midnight)
        // One second late, never early.
        let fireDate = (date ?? Date(timeIntervalSinceNow: 3600)).addingTimeInterval(1)
        let timer = Timer(fire: max(fireDate, Date(timeIntervalSinceNow: 1)), interval: 0, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.run() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    /// Whether the owner is looking at a desktop and not at a locked or dark screen.
    nonisolated static func screenIsInUse() -> Bool {
        let session = CGSessionCopyCurrentDictionary() as? [String: Any]
        return session?["CGSSessionScreenIsLocked"] as? Bool != true
            && session?[kCGSessionOnConsoleKey] as? Bool != false
            && CGDisplayIsAsleep(CGMainDisplayID()) == 0
    }

    private func observe(_ center: NotificationCenter, _ name: Notification.Name) {
        let observer = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                NSTimeZone.resetSystemTimeZone()
                self?.run()
            }
        }
        observers.append((center, observer))
    }
}
