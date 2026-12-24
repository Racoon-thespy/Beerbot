import AppKit
import BeerbotStore

@main
enum BeerbotApp {
    @MainActor static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }
}

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate {
    private var model: AppModel!
    private var avatar: AvatarController!
    private var corner: CornerWatcher!
    private var clock: Clock!
    private var quickAdd: QuickAddPanel!
    private var list: ListPanel!
    private let hotKey = HotKey()
    private let settings = SettingsWindow()
    private var store: Store!

    func applicationDidFinishLaunching(_ notification: Notification) {
        do {
            store = try Store(path: Self.dataPath())
            model = try AppModel(store: store, now: Date.init, timeZone: { .current }, calendar: MacCalendar())
            clock = Clock(model: model, store: store)
        } catch {
            NSAlert(error: error).runModal()
            NSApp.terminate(nil)
            return
        }
        avatar = AvatarController(content: Self.placeholder())
        corner = CornerWatcher(
            onHit: { [weak self] in self?.avatar.comeOut(on: $0, for: .corner) },
            onLeave: { [weak self] in self?.avatar.cursorLeftCorner() })
        corner.start()
        clock.onReminder = { [weak self] _ in
            guard let screen = NSScreen.main else { return }
            self?.avatar.comeOut(on: screen, for: .reminder)
        }
        clock.start()
        quickAdd = QuickAddPanel(app: model)
        // A new task can have a time of its own to wake up for.
        quickAdd.model.onSaved = { [weak self] in self?.clock.run() }
        list = ListPanel(app: model)
        list.onNewTask = { [weak self] in self?.quickAdd.toggle() }
        list.onSettings = { [weak self] in self?.showSettings() }
        list.onVisibilityChange = { [weak self] in self?.avatar.isHeld = $0 }
        list.state.onChange = { [weak self] in self?.clock.run() }
        avatar.onClick = { [weak self] in
            guard let self else { return }
            list.toggle(below: avatar.frame)
        }
        do {
            try useShortcut(Shortcut.saved(in: store))
        } catch {
            NSLog("Beerbot could not use its shortcut: \(error)")
        }
        LoginItem.turnOnFirstTime(store: store)
    }

    private func useShortcut(_ shortcut: Shortcut) throws {
        try hotKey.register(shortcut) { [weak self] in self?.quickAdd.toggle() }
    }

    private func showSettings() {
        list.close()
        settings.show(SettingsView(
            app: model, store: store, shortcut: (try? Shortcut.saved(in: store)) ?? .standard,
            onShortcut: { [weak self] new in
                guard let self else { return }
                try useShortcut(new)
                try new.save(in: store)
            }))
    }

    /// BEERBOT_DATA points test runs away from the real tasks.
    private static func dataPath() throws -> String {
        let folder = ProcessInfo.processInfo.environment["BEERBOT_DATA"].map { URL(filePath: $0) }
            ?? URL.applicationSupportDirectory.appending(path: "Beerbot")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appending(path: "beerbot.sqlite").path
    }

    private static func placeholder() -> NSView {
        let image = NSImage(systemSymbolName: "mug.fill", accessibilityDescription: Copy.avatarLabel)!
        let view = NSImageView(image: image)
        view.symbolConfiguration = .init(pointSize: 72, weight: .regular)
        view.contentTintColor = .systemOrange
        return view
    }
}
