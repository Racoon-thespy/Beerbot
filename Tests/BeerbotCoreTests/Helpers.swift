import Foundation
@testable import BeerbotCore

func dec(_ day: Int) -> Day { Day(2026, 12, day) }

func make(_ title: String = "task", repeats: Repeat = .none, startsOn: Day, createdAt: Double = 0) -> TaskItem {
    TaskItem(title: title, repeats: repeats, startsOn: startsOn, createdAt: Date(timeIntervalSince1970: createdAt))
}

/// A tick of the copy of `task` that belongs to `day`, made on that same day.
func ticked(_ task: TaskItem, on day: Day) -> Completion {
    Completion(key: Planner.key(for: task, on: day), day: day, at: Date(timeIntervalSince1970: 0))
}
