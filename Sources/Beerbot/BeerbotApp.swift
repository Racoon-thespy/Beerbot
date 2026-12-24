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

    func applicationDidFinishLaunching(_ notification: Notification) {
        do {
            model = try AppModel(store: Store(path: Self.dataPath()), now: Date.init, timeZone: { .current })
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
