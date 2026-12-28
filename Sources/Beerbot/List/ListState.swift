import BeerbotCore
import Foundation
import Observation

/// One line of the list. In Week, all copies of a daily task share a line.
struct ListRow: Identifiable, Equatable {
    var item: ListedTask
    var done: Int
    var total: Int
    /// A weekday task has nothing to tick at the weekend.
    var canTick: Bool

    var id: UUID { item.task.id }
}

@MainActor @Observable final class ListState {
    enum Tab: CaseIterable {
        case today, week, month

        /// The tab at a point along the bar.
        static func at(_ x: Double, width: Double) -> Tab {
            allCases[min(max(Int(x / width * Double(allCases.count)), 0), allCases.count - 1)]
        }

        var index: Int { Self.allCases.firstIndex(of: self)! }
    }

    var tab = Tab.today {
        didSet {
            guard tab != oldValue else { return }
            selectedID = nil
            sinkDelay = 0
            movedForward = tab.index > oldValue.index
        }
    }
    /// Which way the list slides when the tab changes.
    private(set) var movedForward = true
    /// A ticked task stays where it is until its beer is poured.
    private(set) var sinkDelay = 0.0
    /// The panel grows out of him when this turns on, and back into him when it turns off.
    var isOpen = false
    /// Shown when there are no tasks. Picked once each time the list opens.
    var emptyLine = ""
    private(set) var canUndo = false
    private(set) var failed = false
    private var selectedID: UUID?

    let app: AppModel
    @ObservationIgnored var onChange: () -> Void = {}
    @ObservationIgnored private var undoTimer: Timer?

    init(app: AppModel) { self.app = app }

    private var items: [ListedTask] {
        switch tab {
        case .today: app.today
        case .week: app.week
        case .month: app.month
        }
    }

    var rows: [ListRow] {
        let groups = Dictionary(grouping: items, by: \.task.id)
        var seen: Set<UUID> = []
        let rows = items.compactMap { item -> ListRow? in
            guard seen.insert(item.task.id).inserted, let copies = groups[item.task.id] else { return nil }
            let isDaily = item.task.repeats == .daily || item.task.repeats == .weekdays
            let current = isDaily ? copies.first { $0.key.period == app.day } : item
            return ListRow(
                item: current ?? item, done: copies.count(where: \.isDone), total: copies.count, canTick: current != nil)
        }
        // A group belongs where today's copy is, not where a missed one is.
        return rows.filter { !$0.item.isDone } + rows.filter(\.item.isDone)
    }

    var doneCount: Int { items.count(where: \.isDone) }
    var totalCount: Int { items.count }
    var level: Double { tab == .today ? app.mugLevel : app.barrelLevel }
    var selected: ListRow? { rows.first { $0.id == selectedID } }

    func stepTab(_ step: Int) {
        tab = Tab.allCases[min(max(tab.index + step, 0), Tab.allCases.count - 1)]
    }

    func select(_ row: ListRow) { selectedID = row.id }

    func selectNext(_ step: Int) {
        let rows = rows
        guard !rows.isEmpty else { return }
        let next = rows.firstIndex { $0.id == selectedID }.map { $0 + step } ?? 0
        selectedID = rows[min(max(next, 0), rows.count - 1)].id
    }

    func toggle(_ row: ListRow) {
        guard row.canTick else { return }
        perform { try app.toggle(row.item) }
        sinkDelay = row.item.isDone ? 0 : BeerFill.duration
    }

    func doToday(_ row: ListRow) { perform { try app.doToday(row.id) } }
    func setPersonal(_ row: ListRow, _ on: Bool) { perform { try app.setPersonal(row.id, on) } }
    func move(_ row: ListRow, to day: Day) { perform { try app.move(row.id, to: day) } }
    func accept(_ event: CalendarEvent) { perform { try app.accept(event) } }

    func drop(_ row: ListRow) {
        perform {
            try app.drop(row.id)
            canUndo = true
        }
        undoTimer?.invalidate()
        undoTimer = .scheduledTimer(withTimeInterval: 10, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.undoExpired() }
        }
    }

    func undo() {
        guard canUndo else { return }
        undoExpired()
        perform { try app.undoDrop() }
    }

    func undoExpired() {
        undoTimer?.invalidate()
        undoTimer = nil
        canUndo = false
    }

    private func perform(_ change: () throws -> Void) {
        sinkDelay = 0
        do {
            try change()
            failed = false
        } catch {
            NSLog("Beerbot could not save a change: \(error)")
            failed = true
        }
        onChange()
    }
}

enum ListText {
    /// The small print under a title.
    static func details(_ item: ListedTask, on day: Day) -> [String] {
        let age = Decisions.age(of: item.task, on: day)
        return [
            item.task.startsOn > day ? QuickAddText.date(item.task.startsOn) : nil,
            item.task.dueMinute.map { QuickAddText.time($0) },
            QuickAddText.repeats(item.task.repeats),
            age > 0 && !item.isDone ? Copy.age(age) : nil,
            item.task.moveCount > 0 ? Copy.moved(item.task.moveCount) : nil,
            item.task.isPersonal ? Copy.personal : nil,
        ].compactMap { $0 }
    }
}
