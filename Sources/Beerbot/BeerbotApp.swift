import AppKit
import BeerbotCore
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
    private let bubble = SpeechBubble()
    private let hotKey = HotKey()
    private let settings = SettingsWindow()
    private var store: Store!
    /// The report he came out with. A click opens it for as long as he is out.
    private var broughtReport: Day?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = MainMenu.make()
        do {
            store = try Store(path: Self.dataPath())
            model = try AppModel(store: store, now: Date.init, timeZone: { .current }, calendar: MacCalendar())
            clock = Clock(model: model, store: store)
            clock.canBeSeen = Clock.screenIsInUse
            clock.isScreenShared = Clock.screenIsShared
        } catch {
            return giveUp(error)
        }
        Task {
            do {
                let clips = Bundle.main.resourceURL!.appending(path: "Clips")
                try await start(AvatarView.load(from: clips))
            } catch {
                giveUp(error)
            }
        }
    }

    /// Opening Beerbot again, for example from Spotlight, shows the list.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        showList()
        return false
    }

    /// The same as pushing into the corner and clicking him.
    private func showList() {
        guard let list, !list.isOpen else { return }
        let mouse = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? .main else { return }
        avatar.comeOut(on: screen, for: .corner)
        broughtReport = nil
        avatar.onClick()
    }

    private func giveUp(_ error: any Error) {
        NSAlert(error: error).runModal()
        NSApp.terminate(nil)
    }

    private func start(_ face: AvatarView) {
        avatar = AvatarController(content: face)
        avatar.onVisibilityChange = { [weak self] isOut in
            face.setOut(isOut)
            // Before a click opens the list, if possible.
            if isOut { self?.model.fetchCalendarNews() }
        }
        followModel(with: face)
        corner = CornerWatcher(
            onHit: { [weak self] in self?.avatar.comeOut(on: $0, for: .corner) },
            onLeave: { [weak self] in self?.avatar.cursorLeftCorner() })
        corner.start()
        clock.onReminder = { [weak self] slot in
            guard let self else { return }
            broughtReport = nil
            model.speak(at: slot)
            comeOutAndTalk(for: .reminder)
        }
        clock.onReport = { [weak self] lastDay in
            guard let self else { return }
            model.speakAboutReport()
            comeOutAndTalk(for: .report)
            broughtReport = lastDay
        }
        clock.onNudge = { [weak self] names in
            guard let self else { return }
            broughtReport = nil
            model.speak(about: names)
            comeOutAndTalk(for: .nudge)
        }
        avatar.onLeave = { [weak self] in
            self?.bubble.hide()
            self?.broughtReport = nil
        }
        quickAdd = QuickAddPanel(app: model)
        quickAdd.onShowList = { [weak self] in self?.showList() }
        // A new task can have a time of its own to wake up for.
        quickAdd.model.onSaved = { [weak self] in self?.clock.run() }
        list = ListPanel(app: model)
        list.onNewTask = { [weak self] in self?.toggleQuickAdd() }
        list.onSettings = { [weak self] in self?.showSettings() }
        list.onVisibilityChange = { [weak self] in
            face.setBarrel($0)
            self?.avatar.setLarge($0)
            self?.avatar.isHeld = $0
        }
        list.state.onChange = { [weak self] in self?.clock.run() }
        avatar.onClick = { [weak self] in
            guard let self else { return }
            // Events and permissions may have changed without a word.
            if !list.isOpen { clock.run() }
            // What he just said moves from the bubble to the bill.
            if !list.isOpen, !bubble.isShowing { model.speak() }
            bubble.hide()
            list.toggle(under: avatar.largeFrame, report: broughtReport)
            broughtReport = nil
        }
        bubble.onClick = avatar.onClick
        // Last, because it can bring him out at once.
        clock.start()
        do {
            try useShortcut(Shortcut.saved(in: store))
        } catch {
            NSLog("Beerbot could not use its shortcut: \(error)")
        }
        LoginItem.turnOnFirstTime(store: store)
    }

    private func comeOutAndTalk(for reason: ComeOutReason) {
        guard let screen = NSScreen.main else { return }
        avatar.comeOut(on: screen, for: reason)
        // With the list open, the line is on the bill.
        if !list.isOpen, let line = model.line { bubble.show(line, beside: avatar.smallFrame) }
    }

    /// Passes every change on to him.
    private func followModel(with face: AvatarView) {
        let model = model!
        Task { [weak self] in
            for await now in Observations({ (mood: model.mood, drinks: model.drinks, mug: model.mugLevel, barrel: model.barrelLevel) }) {
                face.update(resting: now.mood, drinks: now.drinks, mug: now.mug, barrel: now.barrel)
                self?.avatar.levelText = now.mug.formatted(.percent.precision(.fractionLength(0)))
            }
        }
    }

    private func useShortcut(_ shortcut: Shortcut) throws {
        try hotKey.register(shortcut) { [weak self] in self?.toggleQuickAdd() }
    }

    private func toggleQuickAdd() { quickAdd.toggle(for: list.isOpen ? list.state.tab : .today) }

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
}
