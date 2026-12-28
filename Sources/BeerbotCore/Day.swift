import Foundation

/// A calendar day with no time and no time zone.
public struct Day: Hashable, Comparable, Codable, Sendable {
    public let year: Int
    public let month: Int
    public let day: Int

    public init(_ year: Int, _ month: Int, _ day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    /// The day it is at `date` for someone in `timeZone`.
    public init(_ date: Date, in timeZone: TimeZone) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        self.init(calendar.dateComponents([.year, .month, .day], from: date))
    }

    public init?(iso: String) {
        let parts = iso.split(separator: "-", omittingEmptySubsequences: false).map { Int($0) }
        guard parts.count == 3, let year = parts[0], let month = parts[1], let day = parts[2] else { return nil }
        self.init(year, month, day)
        // An impossible date such as 30 February comes back as a different day.
        guard adding(days: 0) == self else { return nil }
    }

    private init(_ parts: DateComponents) {
        self.init(parts.year!, parts.month!, parts.day!)
    }

    public var iso: String { String(format: "%04d-%02d-%02d", year, month, day) }

    /// Monday = 1 ... Sunday = 7
    public var weekday: Int {
        (Self.utc.component(.weekday, from: noon) + 5) % 7 + 1
    }

    public var isWorkday: Bool { weekday <= 5 }

    public var weekStart: Day { adding(days: 1 - weekday) }

    public var firstOfMonth: Day { Day(year, month, 1) }

    public var lastOfMonth: Day {
        Day(year, month, Self.utc.range(of: .day, in: .month, for: noon)!.count)
    }

    public func adding(days: Int) -> Day {
        let date = Self.utc.date(byAdding: .day, value: days, to: noon)!
        return Day(Self.utc.dateComponents([.year, .month, .day], from: date))
    }

    /// Workdays after this day, up to and including `end`. Zero if `end` is earlier.
    public func workdays(until end: Day) -> Int {
        var count = 0
        var day = adding(days: 1)
        while day <= end {
            if day.isWorkday { count += 1 }
            day = day.adding(days: 1)
        }
        return count
    }

    public static func < (a: Day, b: Day) -> Bool {
        (a.year, a.month, a.day) < (b.year, b.month, b.day)
    }

    /// Fixed to UTC so that daylight saving can never move a day.
    private static let utc: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    private var noon: Date {
        Self.utc.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }
}
