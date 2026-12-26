import BeerbotCore
import Foundation
import Testing
@testable import Beerbot

@Suite struct PerformanceTests {
    /// 4 frames each. Proud of you keeps repeating its last 2.
    private func make(_ resting: Mood = .slowSip, atBarrel: Bool = true) -> Performance {
        var p = Performance(resting: resting, lengths: { ClipLength(frames: 4, hold: $0 == .proudOfYou ? 2..<4 : nil) })
        p.setAtBarrel(atBarrel)
        return p
    }

    private func frames(_ p: inout Performance, _ count: Int) -> [String] {
        (0..<count).map { _ in
            p.advance()
            return "\(p.mood.rawValue) \(p.frame)"
        }
    }

    @Test func restingFacePlaysOnceAndStops() {
        var p = make()
        p.start()
        #expect(p.isPlaying && p.frame == 0)
        #expect(frames(&p, 4) == ["slowSip 1", "slowSip 2", "slowSip 3", "slowSip 3"])
        #expect(!p.isPlaying)
    }

    @Test func aTickInterruptsHisRest() {
        var p = make()
        p.start()
        p.advance()
        p.drink()
        #expect(p.mood == .drink && p.frame == 0 && p.isPlaying)
    }

    @Test func heOnlyDrinksAtTheBarrel() {
        var p = make(atBarrel: false)
        p.start()
        p.drink()
        #expect(p.mood == .slowSip)
        p.setAtBarrel(true)
        #expect(p.mood == .slowSip)
        p.drink()
        #expect(p.mood == .drink)
    }

    @Test func closingTheListEndsTheDrink() {
        var p = make()
        p.start()
        p.drink()
        p.drink()
        p.setResting(.deadInside)
        p.advance()
        p.setAtBarrel(false)
        #expect(p.mood == .deadInside && p.frame == 0 && p.isPlaying)
        #expect(frames(&p, 5).last == "deadInside 3") // and no second drink
    }

    @Test func openingAndClosingTheListDoesNotRestartHisFace() {
        var p = make()
        p.start()
        p.advance()
        p.setAtBarrel(false)
        p.setAtBarrel(true)
        #expect(p.mood == .slowSip && p.frame == 1)
    }

    @Test func fiveQuickTicksAreAtMostTwoDrinks() {
        var p = make()
        p.start()
        for _ in 1...5 { p.drink() }
        var played = 1
        while p.isPlaying {
            p.advance()
            if p.mood == .drink && p.frame == 0 { played += 1 }
        }
        #expect(played == 2)
        #expect(p.mood == .slowSip)
    }

    @Test func afterTheLastDrinkHeIsProudAndHoldsIt() {
        var p = make()
        p.start()
        p.drink()
        p.setResting(.proudOfYou)
        #expect(frames(&p, 9).suffix(6) == ["proudOfYou 0", "proudOfYou 1", "proudOfYou 2", "proudOfYou 3", "proudOfYou 2", "proudOfYou 3"])
    }

    @Test func aNewRestingFaceWaitsForTheDrink() {
        var p = make()
        p.start()
        p.drink()
        p.setResting(.deadInside)
        #expect(p.mood == .drink)
        #expect(frames(&p, 4).last == "deadInside 0")
    }

    @Test func holdingStopsAfterAWhile() {
        var p = make(.proudOfYou)
        p.start()
        var steps = 0
        while p.isPlaying && steps < 1000 { p.advance(); steps += 1 }
        #expect(steps < 1000)
        #expect(p.mood == .proudOfYou && p.frame == 3)
    }

    @Test func nothingMovesWhileHidden() {
        var p = make()
        p.start()
        p.drink()
        p.drink()
        p.stop()
        #expect(!p.isPlaying)
        p.drink()
        #expect(!p.isPlaying)
        p.start()
        #expect(p.mood == .slowSip && p.frame == 0)
    }
}

@Suite struct LevelPourTests {
    @Test func theFilmDecidesWhenTheBeerMoves() {
        var level = LevelRise(1)
        level.target = 0.8
        level.pour()
        #expect(level.shown == 1)
        level.follow(0.5)
        #expect(abs(level.shown - 0.9) < 0.0001)
        level.advance(by: 10)
        #expect(abs(level.shown - 0.9) < 0.0001) // time alone changes nothing
        level.follow(1)
        level.endPour()
        #expect(abs(level.shown - 0.8) < 0.0001 && !level.isMoving)
    }

    @Test func aTickDuringTheDrinkWaitsForTheNextOne() {
        var level = LevelRise(0)
        level.target = 0.2
        level.pour()
        level.target = 0.4
        level.follow(1)
        #expect(abs(level.shown - 0.2) < 0.0001)
        level.pour()
        level.follow(1)
        level.endPour()
        #expect(abs(level.shown - 0.4) < 0.0001)
    }

    @Test func sloshingNeverLeavesTheBarrel() {
        var level = LevelRise(0.9)
        level.target = 1
        level.pour()
        level.follow(1.3)
        #expect(level.shown == 1)
    }

    @Test func anInterruptedDrinkStillReachesItsLevel() {
        var level = LevelRise(1)
        level.target = 0.5
        level.pour()
        level.follow(0.4)
        level.endPour()
        #expect(level.isMoving)
        level.advance(by: 1)
        #expect(level.shown == 0.5)
    }
}

@Suite struct LevelRiseTests {
    @Test func risesInHalfASecond() {
        var level = LevelRise(0.2)
        level.target = 0.6
        level.advance(by: 0.25)
        #expect(level.shown > 0.2 && level.shown < 0.6)
        level.advance(by: 0.25)
        #expect(level.shown == 0.6 && !level.isMoving)
    }

    @Test func aSecondTickCarriesOnFromWhereItIs() {
        var level = LevelRise(0)
        level.target = 0.5
        level.advance(by: 0.25)
        let before = level.shown
        level.target = 1
        #expect(level.shown == before)
        level.advance(by: 0.5)
        #expect(level.shown == 1)
    }
}
