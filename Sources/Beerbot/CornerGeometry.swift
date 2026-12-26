import CoreGraphics

/// Where the corner is and where he goes. macOS measures up from the bottom left.
enum CornerGeometry {
    static let margin: CGFloat = 8

    static func screenIndex(cornerHitBy p: CGPoint, screens: [CGRect], inset: CGFloat) -> Int? {
        screens.firstIndex {
            p.x >= $0.maxX - inset && p.x < $0.maxX && p.y >= $0.maxY - inset && p.y <= $0.maxY
        }
    }

    static func panelFrame(size: CGSize, visible: CGRect) -> CGRect {
        CGRect(x: visible.maxX - size.width - margin, y: visible.maxY - size.height - margin, width: size.width, height: size.height)
    }

    /// On his left, with its tail just reaching into his window, where the film is still empty.
    static func bubbleFrame(size: CGSize, beside him: CGRect) -> CGRect {
        CGRect(x: him.minX + 14 - size.width, y: him.minY + him.height * 0.6 - size.height / 2, width: size.width, height: size.height)
    }

    /// As tall as the window and against its right edge, where he stands in every film. A wider film is cut off on the left.
    static func filmFrame(width: Int, height: Int, in window: CGRect) -> CGRect {
        let shown = window.height * CGFloat(width) / CGFloat(height)
        return CGRect(x: window.maxX - shown, y: window.minY, width: shown, height: window.height)
    }

    /// Just past the right edge, or the same place if another screen is there and he should fade instead.
    static func hiddenFrame(for shown: CGRect, screens: [CGRect]) -> CGRect {
        let away = shown.offsetBy(dx: shown.width + margin, dy: 0)
        return screens.contains { $0.insetBy(dx: 1, dy: 1).intersects(away) } ? shown : away
    }
}
