import AppKit
import BeerbotCore
import BeerbotStore
import EventKit

/// Wakes up when something can happen: a reminder, Thursday's report, five hours after a task was added, a task's own time, the end of an event, or a new day.
@MainActor final class Clock {
    var onReminder: ((ReminderSlot) -> Void)?

    /// Gets the names of tasks still open five hours after they were added.
    var onNudge: (([String]) -> Void)?

    /// Gets the last day of a report that is ready.
    var onReport: ((Day) -> Void)?

    /// He only comes once, so not while the screen is locked or off.
    var canBeSeen: () -> Bool = { true }

    /// Others would see him too, so everything waits until the sharing stops.
    var isScreenShared: () -> Bool = { false }

    private let model: AppModel
    private let store: Store
    private var timer: Timer?
    /// The newest reminder that came due while the screen was shared.
    private var heldBack: (slot: ReminderSlot, day: Day)?
    private var observers: [(NotificationCenter, any NSObjectProtocol)] = []

    private static let firedKey = "firedReminders"
    private static let nudgedKey = "nudgedTasks"
    private static let shownKey = "lastReportShown"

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
        let due = reminder(
            day: model.day, minute: model.minute, decisionsWaiting: model.decisionsWaiting, alreadyFired: fired.slots)
        if let due { heldBack = (due, model.day) }
        if heldBack?.day != model.day || model.decisionsWaiting == 0 { heldBack = nil }
        guard !isScreenShared() else { return }
        guard let slot = heldBack?.slot else {
            if try !bringReport() { try nudge() }
            return
        }
        heldBack = nil
        // Saved first, so that a crash cannot spill twice.
        fired.slots.insert(slot)
        try store.setState(Self.firedKey, String(decoding: JSONEncoder().encode(fired), as: UTF8.self))
        if slot == .spill { try model.spillIgnored() }
        onReminder?(slot)
    }

    /// False if there is nothing to bring.
    private func bringReport() throws -> Bool {
        guard canBeSeen(), let lastDay = try waitingReport() else { return false }
        try store.setState(Self.shownKey, lastDay.iso)
        onReport?(lastDay)
        return true
    }

    /// The report he should come out with now, unless that week was empty.
    private func waitingReport() throws -> Day? {
        guard let lastDay = reportDue(day: model.day, minute: model.minute, lastShown: try lastShown()),
              let report = try model.report(endingOn: lastDay), !report.isEmpty else { return nil }
        return lastDay
    }

    private func lastShown() throws -> Day? { try store.state(Self.shownKey).flatMap(Day.init(iso:)) }

    /// When a report can be due later today. One that had to wait gets the next minute.
    private func reportMinutes() throws -> [Int] {
        let shown = try lastShown()
        // Thursday's own report, or one that waited overnight.
        let minute = model.day.reportEnd == model.day ? reportMinute : Nudge.hours.lowerBound
        let later = reportDue(day: model.day, minute: minute, lastShown: shown) == nil ? [] : [minute]
        return try later + (waitingReport() == nil ? [] : [model.minute + 1])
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
        let due = canBeSeen()
            ? model.wakeMinutes(nudged: (try? savedNudges()) ?? [:]) + ((try? reportMinutes()) ?? [])
            : model.wakeMinutes
        // Nothing tells him when the sharing stops, so he looks every minute.
        return Self.nextCheck(after: model.minute, dueMinutes: due + (heldBack == nil ? [] : [model.minute + 1]))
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

    /// Asks macOS whether anything is watching the screen, whichever app it is. There is no official way to ask,
    /// so without an answer he behaves as if nobody is.
    nonisolated static func screenIsShared() -> Bool { isWatched?() ?? false }

    private nonisolated static let isWatched: (@convention(c) () -> Bool)? = {
        guard let library = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_NOW),
              let function = dlsym(library, "CGSIsScreenWatcherPresent") else { return nil }
        return unsafeBitCast(function, to: (@convention(c) () -> Bool).self)
    }()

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
