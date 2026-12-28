import Foundation
import Testing
@testable import BeerbotCore

private func isClose(_ a: Double, _ b: Double) -> Bool { abs(a - b) < 0.0001 }

@Suite struct BeerLedgerTests {
    private let keys = (0..<8).map { _ in OccurrenceKey(taskID: UUID(), period: dec(25)) }

    @Test func fourTasksFillInQuarters() {
        var beer = BeerLedger()
        #expect(beer.level == 0)
        for (i, expected) in [0.25, 0.5, 0.75, 1.0].enumerated() {
            beer.tick(keys[i], open: 4 - i, moves: 0)
            #expect(isClose(beer.level, expected))
        }
    }

    @Test func addingNeverLowers() {
        var beer = BeerLedger()
        beer.tick(keys[0], open: 4, moves: 0)
        #expect(isClose(beer.level, 0.25))
        beer.tick(keys[1], open: 4, moves: 0) // 3 were left, one was added
        #expect(isClose(beer.level, 0.4375))
    }

    @Test func addingAfterFullStaysFull() {
        var beer = BeerLedger()
        beer.tick(keys[0], open: 1, moves: 0)
        beer.tick(keys[1], open: 1, moves: 0)
        #expect(isClose(beer.level, 1))
    }

    @Test func untickReturnsToBefore() {
        var beer = BeerLedger()
        beer.tick(keys[0], open: 4, moves: 0)
        beer.tick(keys[1], open: 3, moves: 0)
        let before = beer
        beer.tick(keys[2], open: 2, moves: 0)
        #expect(isClose(beer.level, 0.75))
        beer.untick(keys[2])
        #expect(beer == before)
    }

    @Test func tickingTwiceCountsOnce() {
        var beer = BeerLedger()
        beer.tick(keys[0], open: 2, moves: 0)
        beer.tick(keys[0], open: 2, moves: 0)
        #expect(isClose(beer.level, 0.5))
    }

    @Test func movedTasksPourLess() {
        #expect((0...5).map(BeerLedger.pour) == [1, 0.75, 0.5, 0.25, 0, 0])
        var beer = BeerLedger()
        beer.tick(keys[0], open: 2, moves: 2)
        beer.tick(keys[1], open: 1, moves: 0)
        #expect(isClose(beer.level, 0.75))
    }

    @Test func spillsCannotBeEarnedBack() {
        var beer = BeerLedger()
        beer.spill(keys[6])
        beer.spill(keys[7])
        beer.tick(keys[0], open: 2, moves: 0)
        beer.tick(keys[1], open: 1, moves: 0)
        #expect(isClose(beer.level, 0.70))
    }

    @Test func sameTaskSpillsOncePerDay() {
        var beer = BeerLedger()
        beer.tick(keys[0], open: 1, moves: 0)
        beer.spill(keys[1])
        beer.spill(keys[1])
        #expect(isClose(beer.level, 0.85))
    }

    @Test func neverBelowEmpty() {
        var beer = BeerLedger()
        keys[0..<3].forEach { beer.spill($0) }
        #expect(beer.level == 0)
    }

    @Test func droppingTheLastTaskFillsTheGap() {
        var beer = BeerLedger()
        beer.tick(keys[0], open: 4, moves: 0)
        beer.tick(keys[1], open: 3, moves: 0)
        beer.settle(open: 1)
        #expect(isClose(beer.level, 0.5))
        beer.settle(open: 0)
        #expect(isClose(beer.level, 1))
    }

    @Test func settlingKeepsMoveCostsAndSpills() {
        var beer = BeerLedger()
        beer.tick(keys[0], open: 2, moves: 1)
        beer.spill(keys[7])
        beer.settle(open: 0)
        #expect(isClose(beer.level, 0.75 - 0.15))
    }

    @Test func theMugIsDrunkFromFullToEmpty() {
        var beer = BeerLedger()
        #expect(beer.left == 1)
        for (i, expected) in [0.75, 0.5, 0.25, 0].enumerated() {
            beer.tick(keys[i], open: 4 - i, moves: 0)
            #expect(isClose(beer.left, expected))
        }
    }

    @Test func aMovedTaskStillEmptiesTheMug() {
        var beer = BeerLedger()
        beer.tick(keys[0], open: 1, moves: 2)
        #expect(beer.left == 0)
        #expect(isClose(beer.level, 0.5)) // what reaches the barrel
    }

    @Test func aSpillTakesBeerButNeverTheLastOfItWhileThereIsWork() {
        var beer = BeerLedger()
        beer.spill(keys[7])
        #expect(isClose(beer.left, 0.85))
        beer.tick(keys[0], open: 2, moves: 0)
        #expect(isClose(beer.left, 0.425))
        beer.tick(keys[1], open: 1, moves: 0)
        #expect(beer.left == 0)
    }

    @Test func untickingPutsTheBeerBack() {
        var beer = BeerLedger()
        beer.tick(keys[0], open: 2, moves: 0)
        beer.untick(keys[0])
        #expect(beer.left == 1)
    }

    @Test func settlingAnEmptyDayDoesNothing() {
        var beer = BeerLedger()
        beer.settle(open: 0)
        #expect(beer.level == 0)
    }

    @Test func survivesSaving() throws {
        var beer = BeerLedger()
        beer.tick(keys[0], open: 3, moves: 1)
        beer.spill(keys[1])
        #expect(try JSONDecoder().decode(BeerLedger.self, from: JSONEncoder().encode(beer)) == beer)
    }
}
