import BeerbotCore
import CoreGraphics
import Testing
@testable import Beerbot

@MainActor @Suite struct BarTabTests {
    @Test func glidingPicksTheTabUnderTheCursor() {
        let at = { ListState.Tab.at($0, width: 300) }
        #expect(at(10) == .today && at(99) == .today && at(101) == .week && at(290) == .month)
        #expect(at(-40) == .today && at(900) == .month)
    }

    @Test func leftAndRightChangeTabsAndStopAtTheEnds() throws {
        let s = ListState(app: try World().model)
        s.stepTab(1)
        #expect(s.tab == .week)
        s.stepTab(1); s.stepTab(1)
        #expect(s.tab == .month)
        s.stepTab(-1); s.stepTab(-1); s.stepTab(-1)
        #expect(s.tab == .today)
    }

    @Test func aTickedTaskWaitsForItsBeerBeforeItSinks() throws {
        let w = try World()
        for title in ["a", "b"] { try w.add(title) }
        let s = ListState(app: w.model)
        s.toggle(s.rows[0])
        #expect(s.sinkDelay > 0.5)
        s.toggle(s.rows[1])
        #expect(s.sinkDelay == 0) // unticked
        s.toggle(s.rows[0])
        s.drop(s.rows[0])
        #expect(s.sinkDelay == 0)
    }

    @Test func aTickFillsWithBeerAndThenCalmsDown() {
        let steps = stride(from: 0.0, through: 1, by: 0.05).map(BeerFill.init(progress:))
        #expect(steps.first!.level == 0 && steps.last!.level >= 1)
        #expect(zip(steps, steps.dropFirst()).allSatisfy { $0.level <= $1.level })
        #expect(abs(steps.first!.wave) < 0.001 && abs(steps.last!.wave) < 0.001)
        #expect(steps.contains { $0.wave > 0.05 })
        #expect(steps.first!.mark == 0 && steps.last!.mark == 1 && steps.last!.scale == 1)
        #expect(steps.first { $0.mark > 0 }!.level > 0.8)
    }

    @Test func panelHangsUnderHisFeetAndGrowsOutOfHim() {
        let him = CGRect(x: 1092, y: 694, width: 340, height: 170)
        let place = ListGeometry(avatar: him)
        #expect(place.frame.maxX == him.maxX)
        #expect(place.shelfTop > him.minY && place.shelfTop < him.midY)
        #expect(place.origin.x > 0.6 && place.origin.x < 1) // under him, not under the barrel
        // Measured from the top of the panel, so his feet are at the shelf.
        #expect(abs(place.frame.maxY - place.origin.y * place.frame.height - place.shelfTop) < 0.001)
    }
}
