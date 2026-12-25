import BeerbotCore
import Foundation
import Testing
@testable import Beerbot

@Suite struct ReactionQueueTests {
    @Test func onlyTheNewestWaits() {
        var queue = ReactionQueue()
        for id in 1...5 { queue.push(Reaction(mood: .trustMeBro, id: id)) }
        #expect(queue.next()?.id == 5)
        #expect(queue.next() == nil)
    }

    @Test func finishingTheDayBeatsASingleTick() {
        var queue = ReactionQueue()
        queue.push(Reaction(mood: .trustMeBro, id: 1))
        queue.push(Reaction(mood: .proudOfYou, id: 2))
        queue.push(Reaction(mood: .trustMeBro, id: 3))
        #expect(queue.next()?.id == 2)
        #expect(queue.next() == nil)
    }
}

@Suite struct PerformanceTests {
    /// 4 frames each. Proud of you keeps repeating its last 2.
    private func make(_ resting: Mood = .slowSip) -> Performance {
        Performance(resting: resting, lengths: { ClipLength(frames: 4, hold: $0 == .proudOfYou ? 2..<4 : nil) })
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
        p.react(Reaction(mood: .trustMeBro, id: 1))
        #expect(p.mood == .trustMeBro && p.frame == 0 && p.isPlaying)
    }

    @Test func fiveQuickTicksPlayAtMostTwoReactions() {
        var p = make()
        p.start()
        for id in 1...5 { p.react(Reaction(mood: .trustMeBro, id: id)) }
        var played = 1
        while p.isPlaying {
            p.advance()
            if p.mood == .trustMeBro && p.frame == 0 { played += 1 }
        }
        #expect(played == 2)
        #expect(p.mood == .slowSip)
    }

    @Test func proudOfYouRunsOnIntoItsHoldInsteadOfStartingAgain() {
        var p = make()
        p.start()
        p.react(Reaction(mood: .proudOfYou, id: 1))
        p.setResting(.proudOfYou)
        #expect(frames(&p, 5) == ["proudOfYou 1", "proudOfYou 2", "proudOfYou 3", "proudOfYou 2", "proudOfYou 3"])
    }

    @Test func aNewRestingFaceWaitsForTheReaction() {
        var p = make()
        p.start()
        p.react(Reaction(mood: .trustMeBro, id: 1))
        p.setResting(.deadInside)
        #expect(p.mood == .trustMeBro)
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
        p.react(Reaction(mood: .trustMeBro, id: 1))
        p.react(Reaction(mood: .trustMeBro, id: 2))
        p.stop()
        #expect(!p.isPlaying)
        p.react(Reaction(mood: .trustMeBro, id: 3))
        #expect(!p.isPlaying)
        p.start()
        #expect(p.mood == .slowSip && p.frame == 0)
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
