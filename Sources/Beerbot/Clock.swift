import AppKit
import BeerbotCore
import BeerbotStore
import EventKit

/// Wakes up when something can happen: a reminder, a task's own time, the end of an event, or a new day.
@MainActor final class Clock {
    var onReminder: ((ReminderSlot) -> Void)?

    private let model: AppModel
    private let store: Store
    private var timer: Timer?
    private var observers: [(NotificationCenter, any NSObjectProtocol)] = []

    private static let firedKey = "firedReminders"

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
        ) else { return }
        // Saved first, so that a crash cannot spill twice.
        fired.slots.insert(slot)
        try store.setState(Self.firedKey, String(decoding: JSONEncoder().encode(fired), as: UTF8.self))
        if slot == .spill { try model.spillIgnored() }
        onReminder?(slot)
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
        observe(.default, .NSSystemClockDidChange)
        observe(.default, .NSSystemTimeZoneDidChange)
        observe(.default, .NSCalendarDayChanged)
        observe(.default, .EKEventStoreChanged)
        // Back from System Settings, where calendar access may have changed.
        observe(.default, NSApplication.didBecomeActiveNotification)
        run()
    }

    /// Checks now and sets the timer for the next moment. Call it after tasks change too.
    func run() {
        do { try check() } catch { NSLog("Beerbot could not check the time: \(error)") }
        timer?.invalidate()
        let next = Self.nextCheck(after: model.minute, dueMinutes: model.wakeMinutes)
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
