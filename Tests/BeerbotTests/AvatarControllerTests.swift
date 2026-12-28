import AppKit
import Testing

@testable import Beerbot

/// Stands in for a second display.
private final class OtherScreen: NSScreen {
    override var frame: NSRect { NSRect(x: 5000, y: 0, width: 1440, height: 900) }
    override var visibleFrame: NSRect { frame }
    override func isEqual(_ object: Any?) -> Bool { object as AnyObject === self }
    override var hash: Int { ObjectIdentifier(self).hashValue }
}

@MainActor struct AvatarControllerTests {
    @Test func whatHeSaidDoesNotStayOnTheScreenHeLeft() {
        let avatar = AvatarController(content: NSView())
        var left = 0
        avatar.onLeave = { left += 1 }

        avatar.comeOut(on: OtherScreen(), for: .reminder)
        #expect(left == 0)

        avatar.comeOut(on: OtherScreen(), for: .corner)
        #expect(left == 1)
        avatar.hide()
    }

    /// macOS can tie a hidden window to one desktop for good. He then never showed over a full-screen app again.
    @Test func hisWindowIsNewEachTimeHeComesOut() throws {
        let screen = try #require(NSScreen.main)
        let face = NSView(frame: NSRect(origin: .zero, size: AvatarController.size))
        let him = AvatarController(content: face)
        him.levelText = "50%"
        him.comeOut(on: screen, for: .corner)
        let first = try #require(face.window)
        // Still out, so still the same one.
        him.comeOut(on: screen, for: .corner)
        #expect(face.window === first)
        NotificationCenter.default.post(name: NSApplication.didChangeScreenParametersNotification, object: nil)
        #expect(!him.isOut && !first.isVisible)
        him.comeOut(on: screen, for: .corner)
        let second = try #require(face.window)
        #expect(second !== first && second.isVisible && !first.isVisible)
        #expect(second.contentView?.accessibilityValue() as? String == "50%")
        NotificationCenter.default.post(name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }
}
