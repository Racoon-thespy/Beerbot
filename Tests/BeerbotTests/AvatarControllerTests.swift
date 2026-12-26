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
}
