import CoreGraphics
import Testing
@testable import Beerbot

@Suite struct CornerGeometryTests {
    private let left = CGRect(x: -1920, y: -200, width: 1920, height: 1080)
    private let main = CGRect(x: 0, y: 0, width: 1440, height: 900)
    private let size = CGSize(width: 128, height: 128)

    private func hit(_ x: CGFloat, _ y: CGFloat) -> Int? {
        CornerGeometry.screenIndex(cornerHitBy: CGPoint(x: x, y: y), screens: [main, left], inset: 2)
    }

    @Test func eachScreenHasItsOwnCorner() {
        #expect(hit(1439, 899) == 0)
        #expect(hit(1439.9, 900) == 0)
        #expect(hit(-1, 879) == 1)
    }

    @Test func nowhereElseCounts() {
        #expect(hit(1430, 899) == nil)
        #expect(hit(1439, 890) == nil)
        #expect(hit(1, 899) == nil)
        #expect(hit(1439, 1) == nil)
        #expect(hit(700, 899) == nil)
    }

    @Test func heStaysOnTheVisiblePartOfTheScreen() {
        for visible in [main.insetBy(dx: 0, dy: 30), left, CGRect(x: 0, y: 0, width: 200, height: 150)] {
            let frame = CornerGeometry.panelFrame(size: size, visible: visible)
            #expect(visible.contains(frame))
            #expect(frame.maxX == visible.maxX - 8 && frame.maxY == visible.maxY - 8)
        }
    }

    @Test func slidesOnlyWhereThereIsNoOtherScreen() {
        let onMain = CornerGeometry.panelFrame(size: size, visible: main)
        #expect(CornerGeometry.hiddenFrame(for: onMain, screens: [main, left]).minX >= main.maxX)
        let onLeft = CornerGeometry.panelFrame(size: size, visible: left)
        #expect(CornerGeometry.hiddenFrame(for: onLeft, screens: [main, left]) == onLeft)
    }
}
