import BeerbotCore
import Foundation
import Observation

@MainActor @Observable final class QuickAddModel {
    var text = "" { didSet { if text.isEmpty { removedWords = nil } } }
    private(set) var failed = false

    @ObservationIgnored var onSaved: () -> Void = {}
    private let app: AppModel
    /// The date words the owner chose to keep as plain text.
    private var removedWords: String?

    /// The tab he was asked from. Decides when a task without a date of its own is for.
    var tab = ListState.Tab.today

    init(app: AppModel) { self.app = app }

    var parsed: QuickAdd {
        var found = parseQuickAdd(text, today: app.day, minute: app.minute, ignoringDate: false)
        if let words = found.matchedText, words == removedWords {
            found = parseQuickAdd(text, today: app.day, minute: app.minute, ignoringDate: true)
        }
        if found.matchedText == nil {
            switch tab {
            case .today: break
            case .week: found.day = Planner.start(inWeekOf: app.day)
            case .month: found.day = Planner.start(inMonthOf: app.day)
            }
        }
        return found
    }

    /// When the task is for, unless that is simply today, and whether it is personal.
    var chip: String? {
        let parts = [dateChip, parsed.isPersonal ? Copy.personal : nil].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private var dateChip: String? {
        if let typed = QuickAddText.chip(parsed, today: app.day) { return typed }
        return switch tab {
        case .today: nil
        case .week: Copy.thisWeek
        case .month: Copy.thisMonth
        }
    }

    func removeChip() {
        if let words = parsed.matchedText {
            removedWords = words
        } else if tab != .today {
            tab = .today
        } else {
            text = text.split(whereSeparator: \.isWhitespace).filter { !isPersonalTag($0) }.joined(separator: " ")
        }
    }

    /// False if there was nothing to save or it could not be saved. The text is kept then.
    func save() -> Bool {
        let task = parsed
        guard !task.title.isEmpty else { return false }
        do {
            try app.add(task, isQuiet: tab != .today && task.matchedText == nil)
            failed = false
            text = ""
            onSaved()
            return true
        } catch {
            NSLog("Beerbot could not add a task: \(error)")
            failed = true
            return false
        }
    }
}

enum QuickAddText {
    /// What was understood, for example "Fri, Dec 25 5:00 PM".
    static func chip(_ add: QuickAdd, today: Day, locale: Locale = .current) -> String? {
        guard add.matchedText != nil else { return nil }
        let parts = [repeats(add.repeats), add.day.map { date($0, locale) }, add.minute.map { time($0, locale) }]
        return parts.compactMap { $0 }.joined(separator: " ")
    }

    static func repeats(_ r: Repeat) -> String? {
        switch r {
        case .none: nil
        case .daily: Copy.daily
        case .weekdays: Copy.weekdays
        case .weekly: Copy.weekly
        case .monthly: Copy.monthly
        }
    }

    static func date(_ day: Day, _ locale: Locale = .current) -> String {
        format(day, 0, Date.FormatStyle(locale: locale, timeZone: .gmt).weekday(.abbreviated).month(.abbreviated).day())
    }

    static func time(_ minute: Int, _ locale: Locale = .current) -> String {
        format(Day(2026, 1, 1), minute, Date.FormatStyle(date: .omitted, time: .shortened, locale: locale, timeZone: .gmt))
    }

    private static func format(_ day: Day, _ minute: Int, _ style: Date.FormatStyle) -> String {
        moment(day, minute).formatted(style)
    }

    /// In UTC, like every style used with it.
    static func moment(_ day: Day, _ minute: Int = 720) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let parts = DateComponents(year: day.year, month: day.month, day: day.day, hour: minute / 60, minute: minute % 60)
        return calendar.date(from: parts)!
    }
}
