import Foundation

/// How much beer is in a glass, and which task poured each part of it.
/// The mug is one day and the barrel is one week. The barrel never spills.
public struct BeerLedger: Codable, Equatable, Sendable {
    static let spillCost = 0.15
    static let moveCost = 0.25

    private struct Pour: Codable, Equatable {
        var key: OccurrenceKey
        /// The part of the glass this task stands for.
        var share: Double
        /// What it really poured, which is less if it was moved.
        var amount: Double
    }

    private var pours: [Pour] = []
    private var spills: Set<OccurrenceKey> = []

    public init() {}

    public var level: Double {
        let poured = pours.reduce(0) { $0 + $1.amount }
        return min(1, max(0, poured - Self.spillCost * Double(spills.count)))
    }

    /// The part of its share that a task pours after being moved `moves` times.
    public static func pour(moves: Int) -> Double {
        max(0, 1 - moveCost * Double(moves))
    }

    /// `open` is how many tasks were still to do, this one included.
    public mutating func tick(_ key: OccurrenceKey, open: Int, moves: Int) {
        guard !pours.contains(where: { $0.key == key }) else { return }
        let share = max(0, 1 - filledShare) / Double(max(1, open))
        pours.append(Pour(key: key, share: share, amount: share * Self.pour(moves: moves)))
    }

    public mutating func untick(_ key: OccurrenceKey) {
        pours.removeAll { $0.key == key }
    }

    /// Counts once per key.
    public mutating func spill(_ key: OccurrenceKey) {
        spills.insert(key)
    }

    /// After a drop or a move: with nothing left to do, the finished tasks stand for the whole glass.
    public mutating func settle(open: Int) {
        guard open == 0, filledShare > 0 else { return }
        let scale = 1 / filledShare
        for i in pours.indices {
            pours[i].share *= scale
            pours[i].amount *= scale
        }
    }

    private var filledShare: Double { pours.reduce(0) { $0 + $1.share } }
}
