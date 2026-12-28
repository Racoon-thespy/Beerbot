import AppKit
import SwiftUI

/// What he says when he comes out by himself. Sits on his left and points at him.
@MainActor final class SpeechBubble {
    var onClick: () -> Void = {}
    private(set) var isShowing = false
    private(set) var window = AvatarPanel(content: NSView())

    func show(_ line: String, beside him: NSRect) {
        let content = BubbleContent(rootView: BubbleView(line: line))
        content.onClick = { [weak self] in self?.onClick() }
        if !isShowing {
            // The last one may still be fading.
            window.orderOut(nil)
            window = AvatarPanel(content: content)
            window.alphaValue = 0
        }
        window.contentView = content
        window.setFrame(CornerGeometry.bubbleFrame(size: content.fittingSize, beside: him), display: true)
        isShowing = true
        window.orderFrontRegardless()
        // He arrives first, then he talks.
        fade(to: 1, after: 0.4)
        NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested, userInfo: [
            .announcement: line, .priority: NSAccessibilityPriorityLevel.medium.rawValue,
        ])
    }

    func hide() {
        guard isShowing else { return }
        isShowing = false
        fade(to: 0, after: 0)
    }

    private func fade(to alpha: Double, after delay: Double) {
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            // It may have changed its mind while waiting.
            guard let self, isShowing == (alpha == 1) else { return }
            NSAnimationContext.runAnimationGroup {
                $0.duration = 0.2
                self.window.animator().alphaValue = alpha
            } completionHandler: { [weak self] in
                MainActor.assumeIsolated {
                    guard let self, !self.isShowing else { return }
                    self.window.orderOut(nil)
                }
            }
        }
    }
}

private final class BubbleContent: NSHostingView<BubbleView> {
    var onClick: () -> Void = {}
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { frame.contains(point) ? self : nil }
    override func mouseDown(with event: NSEvent) { onClick() }
}

struct BubbleView: View {
    let line: String

    var body: some View {
        // A breath between the two halves of the joke.
        Text(line.replacing(". ", with: ".\n"))
            .font(Paper.type(14))
            .foregroundStyle(Paper.ink)
            .fixedSize()
            .padding(.horizontal, 13)
            .padding(.vertical, 9)
            .padding(.trailing, Bubble.tail)
            .background { Bubble().fill(Paper.sheet).shadow(color: .black.opacity(0.28), radius: 6, y: 3) }
            // Room for the shadow.
            .padding(EdgeInsets(top: 8, leading: 10, bottom: 12, trailing: 4))
    }
}

/// Rounded, with a small tail on the right.
struct Bubble: Shape {
    static let tail = 9.0

    func path(in rect: CGRect) -> Path {
        let body = CGRect(x: rect.minX, y: rect.minY, width: rect.width - Self.tail, height: rect.height)
        let tail = Path { path in
            path.move(to: CGPoint(x: body.maxX - 1, y: rect.midY - 7))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY + 1))
            path.addLine(to: CGPoint(x: body.maxX - 1, y: rect.midY + 7))
            path.closeSubpath()
        }
        return Path(roundedRect: body, cornerRadius: 13).union(tail)
    }
}
