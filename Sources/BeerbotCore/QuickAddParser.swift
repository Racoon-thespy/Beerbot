import Foundation

public struct QuickAdd: Equatable, Sendable {
    public var title: String
    public var day: Day?
    /// Minutes after midnight.
    public var minute: Int?
    public var repeats: Repeat
    /// The words the date chip stands for.
    public var matchedText: String?
    /// Marked with `#me`.
    public var isPersonal: Bool

    public init(
        title: String, day: Day? = nil, minute: Int? = nil, repeats: Repeat = .none, matchedText: String? = nil, isPersonal: Bool = false
    ) {
        self.title = title
        self.day = day
        self.minute = minute
        self.repeats = repeats
        self.matchedText = matchedText
        self.isPersonal = isPersonal
    }
}

/// Anywhere in the text, but only as a word of its own.
public func isPersonalTag(_ word: some StringProtocol) -> Bool { word.lowercased() == "#me" }

/// Reads dates, times and repeats from the end of the text. Words in the middle are never touched.
public func parseQuickAdd(_ text: String, today: Day, minute: Int, ignoringDate: Bool) -> QuickAdd {
    let typed = text.split(whereSeparator: \.isWhitespace).map(String.init)
    let words = typed.filter { !isPersonalTag($0) }
    let isPersonal = words.count < typed.count
    let plain = QuickAdd(title: words.joined(separator: " "), isPersonal: isPersonal)
    guard !ignoringDate else { return plain }

    var reader = EndReader(words: words, today: today)
    reader.read()
    guard reader.count > 0, reader.count < words.count else { return plain }

    let split = words.count - reader.count
    let day = reader.resolvedDay(minuteNow: minute)
    var repeats = reader.repeats ?? .none
    // "monthly" alone means the end of the month. With a date, it means that day.
    if case .monthly = repeats, let day { repeats = .monthly(day: day.day) }
    return QuickAdd(
        title: words[..<split].joined(separator: " "),
        day: day,
        minute: reader.minute,
        repeats: repeats,
        matchedText: words[split...].joined(separator: " "),
        isPersonal: isPersonal
    )
}

/// Takes words off the end for as long as they mean something.
private struct EndReader {
    private enum When {
        case on(Day)
        /// Monday = 1. Means the next one, today included.
        case weekday(Int)
    }

    let words: [String]
    let today: Day
    private(set) var count = 0
    private(set) var minute: Int?
    private(set) var repeats: Repeat?
    private var when: When?

    init(words: [String], today: Day) {
        self.words = words
        self.today = today
    }

    mutating func read() {
        while readTime() || readRepeat() || readDay() || readLongDate() {}
    }

    func resolvedDay(minuteNow: Int) -> Day? {
        let hasPassed = minute.map { $0 <= minuteNow } ?? false
        switch when {
        case .on(let day):
            return day
        case .weekday(let weekday):
            let ahead = (weekday - today.weekday + 7) % 7
            return today.adding(days: ahead == 0 && hasPassed ? 7 : ahead)
        case nil:
            return hasPassed && repeats == nil ? today.adding(days: 1) : nil
        }
    }

    /// The word `back` places before the ones already taken.
    private func word(_ back: Int = 0) -> String? {
        let i = words.count - count - 1 - back
        return i >= 0 ? words[i].lowercased() : nil
    }

    private mutating func take(_ n: Int, linking: Set<String>) {
        count += n
        if let previous = word(), linking.contains(previous) { count += 1 }
    }

    private mutating func readTime() -> Bool {
        guard minute == nil, let last = word() else { return false }
        if let time = clockTime(last) {
            minute = time
            take(1, linking: ["at", "by"])
            return true
        }
        if last == "am" || last == "pm", let number = word(1), let time = clockTime(number + last) {
            minute = time
            take(2, linking: ["at", "by"])
            return true
        }
        return false
    }

    private mutating func readRepeat() -> Bool {
        guard repeats == nil, let last = word() else { return false }
        let single: [String: Repeat] = ["daily": .daily, "weekdays": .weekdays, "weekly": .weekly, "monthly": .monthly(day: 31)]
        if let found = single[last] {
            repeats = found
            take(1, linking: [])
            return true
        }
        guard word(1) == "every" else { return false }
        let every: [String: Repeat] = ["day": .daily, "weekday": .weekdays, "week": .weekly, "month": .monthly(day: 31)]
        guard let found = every[last] ?? (weekdayNumber(last) != nil ? .weekly : nil) else { return false }
        repeats = found
        take(2, linking: [])
        return true
    }

    private mutating func readDay() -> Bool {
        guard when == nil, let last = word() else { return false }
        if ["today", "tod"].contains(last) {
            when = .on(today)
        } else if ["tomorrow", "tmr"].contains(last) {
            when = .on(today.adding(days: 1))
        } else if let weekday = weekdayNumber(last) {
            if word(1) == "next" {
                when = .on(today.weekStart.adding(days: 6 + weekday))
                take(2, linking: ["on", "by"])
                return true
            }
            when = .weekday(weekday)
        } else if let previous = word(1), let day = dayAndMonth(previous, last) ?? dayAndMonth(last, previous) {
            when = .on(day)
            take(2, linking: ["on", "by"])
            return true
        } else {
            return false
        }
        take(1, linking: ["on", "by"])
        return true
    }

    /// Longer dates, such as "24 January 2028", are left to macOS.
    private mutating func readLongDate() -> Bool {
        let left = words.dropLast(count)
        // A bare month or number is too likely to be part of the title.
        guard when == nil, let last = left.last, last.contains(where: \.isNumber),
              let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue) else { return false }
        let text = left.joined(separator: " ") as NSString
        guard let match = detector.matches(in: text as String, range: NSRange(location: 0, length: text.length)).last,
              match.range.upperBound == text.length, let date = match.date else { return false }
        let taken = text.substring(with: match.range).split(separator: " ").count
        guard taken >= 3 || last.contains("/") || last.contains("-") else { return false }
        when = .on(Day(date, in: match.timeZone ?? .current))
        take(taken, linking: ["on", "by"])
        return true
    }

    /// "5pm", "5:30pm" or "17:30"
    private func clockTime(_ text: String) -> Int? {
        guard let m = text.wholeMatch(of: /(\d{1,2})(?::(\d{2}))?(am|pm)?/) else { return nil }
        guard m.2 != nil || m.3 != nil, let hour = Int(m.1), let minutes = Int(m.2 ?? "0"), minutes < 60 else { return nil }
        guard let half = m.3 else { return hour < 24 ? hour * 60 + minutes : nil }
        guard (1...12).contains(hour) else { return nil }
        return (hour % 12 + (half == "pm" ? 12 : 0)) * 60 + minutes
    }

    private func weekdayNumber(_ text: String) -> Int? {
        let names = ["monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday"]
        return names.firstIndex { $0 == text || $0.prefix(3) == text }.map { $0 + 1 }
    }

    /// The next time this date comes round.
    private func dayAndMonth(_ day: String, _ month: String) -> Day? {
        let names = ["january", "february", "march", "april", "may", "june", "july", "august", "september", "october", "november", "december"]
        guard let index = names.firstIndex(where: { $0 == month || $0.prefix(3) == month }),
              let m = day.wholeMatch(of: /(\d{1,2})(?:st|nd|rd|th)?/), let number = Int(m.1), number > 0 else { return nil }
        // Eight years always include a 29 February.
        return (0...8).lazy
            .map { Day(today.year + $0, index + 1, number) }
            .first { $0 >= today && $0.day <= Day($0.year, $0.month, 1).lastOfMonth.day }
    }
}
