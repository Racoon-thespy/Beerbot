import Foundation

/// Every word the owner can see. He is the sarcastic one: buttons and labels stay plain.
enum Copy {
    static let avatarLabel = "Beerbot"

    // What he says. He takes turns through each group.
    static let onThirdDay = ["Three days. Sure, tomorrow then."]
    static let waiting = ["This one’s paying rent now.", "Still here. Unlike your motivation."]
    static let firstTicked = ["One down. Don’t get cocky."]
    static let ticked = ["Look at you, doing things.", "Finally. I was getting thirsty.", "Wow. An adult."]
    static let dayDone = [
        "Mug’s empty. Go home.", "All done? Who are you?", "Nothing left. I’m as shocked as you.", "Fine. I’m a little proud.",
    ]
    static let spilled = ["I’m fine. It was only your beer.", "Pour one out for your deadlines."]
    static let emptyList = ["No tasks. Suspicious.", "Nothing here. Bold strategy.", "Add something. I can’t drink alone."]

    /// Five hours after a task was added.
    static func nudge(_ name: String) -> [String] {
        let short = name.count > 32 ? name.prefix(31).trimmingCharacters(in: .whitespaces) + "…" : name
        return ["“\(short)” won’t do itself. I checked.", "Remember “\(short)”? It remembers you.", "“\(short)”. Any day now."]
    }
    static func nudge(_ count: Int) -> [String] {
        ["\(count) tasks still open. I counted twice.", "Remember those \(count) tasks? They remember you."]
    }

    // Quick add
    static let quickAddPrompt = "New task"
    static let thisWeek = "This week"
    static let thisMonth = "This month"
    static let personal = "Personal"
    static let removeDate = "Remove date"
    static let couldNotSave = "Could not save"
    static let daily = "Every day"
    static let weekdays = "Every weekday"
    static let weekly = "Every week"
    static let monthly = "Every month"
    static let shortcutNeedsModifier = "Use at least one of Control, Option or Command."
    static let shortcutTaken = "Another app is using this shortcut."

    // List
    static let today = "Today"
    static let week = "Week"
    static let month = "Month"
    static let doToday = "Do today"
    static let move = "Move"
    static let drop = "Drop"
    static let dropped = "Dropped"
    static let undo = "Undo"
    static let settings = "Settings"
    static let newTask = "New task"
    static let calendar = "Calendar"
    static let showCalendar = "Show calendar events"
    static let allDay = "All day"
    static let done = "Done"
    static let notDone = "Not done"
    static let makeTask = "Make this a task"
    static let mug = "Mug"
    static let barrel = "Barrel"
    static func left(_ count: Int) -> String { "\(count) left" }
    static func count(_ done: Int, _ total: Int) -> String { "\(done) of \(total)" }
    static func age(_ workdays: Int) -> String { workdays == 1 ? "1 day old" : "\(workdays) days old" }
    static func moved(_ times: Int) -> String { times == 1 ? "moved once" : "moved \(times) times" }

    // Report
    static func week(_ dates: String) -> String { "Week of \(dates)" }
    static let stillOpen = "Still open"

    // Settings
    static let quickAddShortcut = "Quick add shortcut"
    static let pressKeys = "Press the keys"
    static let space = "Space"
    static let openAtLogin = "Open at login"
    static let connect = "Connect"
    static let connected = "Connected"
    static let calendarRefused = "Allow Beerbot in System Settings, Privacy & Security, Calendars."
    static let tasks = "Tasks"
    static let export = "Export"
    static let exportFile = "Beerbot tasks.json"
    static let quit = "Quit Beerbot"
}
