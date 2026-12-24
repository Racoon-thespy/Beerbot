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
