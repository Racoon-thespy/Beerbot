import BeerbotCore
import EventKit

struct CalendarEvent: Identifiable, Hashable {
    var id: String
    var title: String
    var start: Date
    var end: Date
    var isAllDay: Bool
    var isRepeating: Bool
    /// Set when this one time of a repeating event was moved.
    var originalStart: Date?

    /// One key per day for a repeating event, and one for ever for a single event. A moved one keeps the day it was planned for.
    func key(on day: Day, in tz: TimeZone) -> String {
        isRepeating ? "\(id)@\((originalStart.map { Day($0, in: tz) } ?? day).iso)" : id
    }

    /// The Mac can add the planned time to the id of a moved one.
    static func seriesID(_ id: String) -> String { id.replacing(/\/RID=\d+$/, with: "") }
    static func plannedStart(_ id: String) -> Date? {
        guard let planned = id.firstMatch(of: /\/RID=(\d+)$/) else { return nil }
        return Double(planned.1).map(Date.init(timeIntervalSinceReferenceDate:))
    }
}

/// Reads a calendar. There is deliberately no way to change one.
@MainActor protocol CalendarSource: AnyObject {
    var hasAccess: Bool { get }
    func requestAccess() async -> Bool
    /// Asks for changes made elsewhere, such as an event moved in Google Calendar.
    func fetchNews()
    func events(from first: Day, to last: Day, in tz: TimeZone) -> [CalendarEvent]
}

extension CalendarSource {
    func events(on day: Day, in tz: TimeZone) -> [CalendarEvent] { events(from: day, to: day, in: tz) }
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

    func events(from first: Day, to last: Day, in tz: TimeZone) -> [CalendarEvent] {
        guard hasAccess else { return [] }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = tz
        guard let start = calendar.date(from: DateComponents(year: first.year, month: first.month, day: first.day)),
              let lastStart = calendar.date(from: DateComponents(year: last.year, month: last.month, day: last.day)),
              let end = calendar.date(byAdding: .day, value: 1, to: lastStart) else { return [] }
        return store.events(matching: store.predicateForEvents(withStart: start, end: end, calendars: nil))
            .filter { $0.calendar.type != .birthday && $0.status != .canceled && !isDeclined($0) }
            .sorted { $0.startDate < $1.startDate }
            .compactMap {
                guard let id = $0.calendarItemExternalIdentifier else { return nil }
                return CalendarEvent(
                    id: CalendarEvent.seriesID(id), title: $0.title ?? "", start: $0.startDate, end: $0.endDate,
                    isAllDay: $0.isAllDay, isRepeating: $0.hasRecurrenceRules || $0.isDetached,
                    originalStart: CalendarEvent.plannedStart(id) ?? ($0.isDetached ? $0.occurrenceDate : nil))
            }
    }

    private func isDeclined(_ event: EKEvent) -> Bool {
        event.attendees?.first { $0.isCurrentUser }?.participantStatus == .declined
    }
}
