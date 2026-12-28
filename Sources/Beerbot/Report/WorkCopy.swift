import BeerbotCore
import Foundation

/// The week as a plain list, ready to paste. `personal` has the tasks to leave out, as they are marked now.
func workCopy(_ report: WeekReport, personal: Set<UUID>, locale: Locale = .current) -> String {
    let finished = report.finished.filter { !personal.contains($0.taskID) }
    let open = report.open.filter { !personal.contains($0.taskID) }
    var parts = [Copy.week(ReportText.range(report, locale))]
    for (day, entries) in Dictionary(grouping: finished, by: \.day).sorted(by: { ($0.key ?? report.firstDay) < ($1.key ?? report.firstDay) }) {
        parts.append(list(day.map { QuickAddText.date($0, locale) } ?? "", entries))
    }
    if !open.isEmpty { parts.append(list(Copy.stillOpen, open)) }
    return parts.joined(separator: "\n\n")
}

private func list(_ heading: String, _ entries: [WeekReport.Entry]) -> String {
    ([heading] + entries.map { "• \($0.title)" }).joined(separator: "\n")
}

enum ReportText {
    struct Row: Identifiable {
        var name: String, value: String
        var id: String { name }
    }

    /// Leaves out what there is nothing to say about.
    static func rows(_ report: WeekReport, _ locale: Locale = .current) -> [Row] {
        [
            report.bestDay.map { Row(name: Copy.bestDay, value: "\(QuickAddText.date($0.day, locale)) · \($0.count)") },
            report.openCount > 0 ? Row(name: Copy.stillOpen, value: "\(report.openCount)") : nil,
            report.dropped > 0 ? Row(name: Copy.dropped, value: "\(report.dropped)") : nil,
            report.spills > 0 ? Row(name: Copy.spilledBeer, value: Copy.times(report.spills)) : nil,
        ].compactMap { $0 }
    }

    /// For example "1–7 Jan".
    static func range(_ report: WeekReport, _ locale: Locale = .current) -> String {
        let formatter = DateIntervalFormatter()
        formatter.locale = locale
        formatter.timeZone = .gmt
        formatter.dateTemplate = "dMMM"
        // Thin spaces around the dash look odd in other apps. Two bare numbers need none.
        let isOneMonth = report.firstDay.month == report.lastDay.month
        return formatter.string(from: QuickAddText.moment(report.firstDay), to: QuickAddText.moment(report.lastDay))
            .replacing("\u{2009}", with: isOneMonth ? "" : " ")
    }
}
