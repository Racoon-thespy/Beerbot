/// Every word the owner can see. Plain placeholders for now: the final wording is written with the owner.
enum Copy {
    static let avatarLabel = "Beerbot"

    // Quick add
    static let quickAddPrompt = "New task"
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
    static let nothingHere = "Nothing here"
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
