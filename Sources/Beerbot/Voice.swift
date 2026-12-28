import BeerbotCore

/// Something he has an opinion about.
enum Moment: Hashable {
    /// The oldest task that needs a decision, in workdays.
    case waiting(days: Int)
    case ticked(isFirst: Bool)
    case dayDone
    case spilled
    case emptyList
    /// Names of tasks still open five hours after they were added.
    case nudge([String])

    var lines: [String] {
        switch self {
        case .waiting(let days): (days == 3 ? Copy.onThirdDay : []) + Copy.waiting
        case .ticked(let isFirst): (isFirst ? Copy.firstTicked : []) + Copy.ticked
        case .dayDone: Copy.dayDone
        case .spilled: Copy.spilled
        case .emptyList: Copy.emptyList
        case .nudge(let names): names.count == 1 ? Copy.nudge(names[0]) : Copy.nudge(names.count)
        }
    }
}

/// Takes turns, so that a joke only comes back after all the others.
struct Voice {
    private var turn = 0
    private var lastSaid: [String: Int] = [:]

    mutating func line(for moment: Moment) -> String {
        turn += 1
        let line = moment.lines.shuffled().min { lastSaid[$0, default: 0] < lastSaid[$1, default: 0] }!
        lastSaid[line] = turn
        return line
    }
}
