/// When he comes out by himself. The raw value is minutes after midnight.
public enum ReminderSlot: Int, CaseIterable, Codable, Sendable {
    case morning = 660
    case afternoon = 840
    case spill = 1020

    /// A reminder missed by more than this, for example during sleep, is skipped.
    static let grace = 5
}

public func reminder(day: Day, minute: Int, decisionsWaiting: Int, alreadyFired: Set<ReminderSlot>) -> ReminderSlot? {
    guard day.isWorkday, decisionsWaiting > 0 else { return nil }
    return ReminderSlot.allCases.first {
        ($0.rawValue...$0.rawValue + ReminderSlot.grace).contains(minute) && !alreadyFired.contains($0)
    }
}

/// Five hours after a task was added, he asks about it. Never at night.
public enum Nudge {
    static let delay = 300
    /// From nine in the morning until ten at night.
    public static let hours = 540..<1320
    /// The latest a daily task is asked about on the days after the first.
    static let latest = 1260
}

/// When to ask about a task on `day`, in minutes after midnight. `minute` is when it was added.
/// Only for tasks meant for the day they were added, and for daily ones.
public func nudgeMinute(for task: TaskItem, addedOn added: Day, at minute: Int, on day: Day) -> Int? {
    let due = max(minute + Nudge.delay, Nudge.hours.lowerBound)
    let isFirstDay = day == added
    switch task.repeats {
    case .none:
        guard task.startsOn == added else { return nil }
        // Too late in the evening, or the Mac was off: the next morning.
        if !isFirstDay { return Nudge.hours.lowerBound }
    case .daily, .weekdays:
        if !isFirstDay { return min(due, Nudge.latest) }
    case .weekly, .monthly:
        return nil
    }
    return Nudge.hours.contains(due) ? due : nil
}

/// Thursday evening, when the report of the week is ready.
public let reportMinute = 1260

/// The last day of the report to bring out now. One that nobody could see waits for the next days,
/// but not until the next Thursday.
public func reportDue(day: Day, minute: Int, lastShown: Day?) -> Day? {
    guard Nudge.hours.contains(minute) else { return nil }
    let isThursday = day.reportEnd == day
    if isThursday && minute < reportMinute { return nil }
    let lastDay = isThursday ? day : day.reportEnd.adding(days: -7)
    if let lastShown, lastShown >= lastDay { return nil }
    return lastDay
}
