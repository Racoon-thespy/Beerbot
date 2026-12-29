import BeerbotCore
import EventKit

struct CalendarEvent: Identifiable, Equatable {
    var id: String
    var title: String
    var start: Date
    var end: Date
    var isAllDay: Bool
    var isRepeating: Bool

    /// One key per day for a repeating event, and one for ever for a single event.
    func key(on day: Day) -> String { isRepeating ? "\(id)@\(day.iso)" : id }
}

/// Reads a calendar. There is deliberately no way to change one.
@MainActor protocol CalendarSource: AnyObject {
    var hasAccess: Bool { get }
    func requestAccess() async -> Bool
    /// Asks for changes made elsewhere, such as an event moved in Google Calendar.
    func fetchNews()
    func events(on day: Day, in tz: TimeZone) -> [CalendarEvent]
}

/// The calendars already set up on this Mac, Google ones included.
@MainActor final class MacCalendar: CalendarSource {
    private let store = EKEventStore()

    var hasAccess: Bool { EKEventStore.authorizationStatus(for: .event) == .fullAccess }

    func requestAccess() async -> Bool {
        (try? await store.requestFullAccessToEvents()) ?? false
    }

    /// The Mac only looks at Google every now and then by itself.
    func fetchNews() { store.refreshSourcesIfNecessary() }

    func events(on day: Day, in tz: TimeZone) -> [CalendarEvent] {
        guard hasAccess else { return [] }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = tz
        guard let start = calendar.date(from: DateComponents(year: day.year, month: day.month, day: day.day)),
              let end = calendar.date(byAdding: .day, value: 1, to: start) else { return [] }
        return store.events(matching: store.predicateForEvents(withStart: start, end: end, calendars: nil))
            .filter { $0.calendar.type != .birthday && $0.status != .canceled && !isDeclined($0) }
            .sorted { $0.startDate < $1.startDate }
            .compactMap {
                guard let id = $0.calendarItemExternalIdentifier else { return nil }
                return CalendarEvent(
                    id: id, title: $0.title ?? "", start: $0.startDate, end: $0.endDate,
                    isAllDay: $0.isAllDay, isRepeating: $0.hasRecurrenceRules || $0.isDetached)
            }
    }

    private func isDeclined(_ event: EKEvent) -> Bool {
        event.attendees?.first { $0.isCurrentUser }?.participantStatus == .declined
    }
}
