import BeerbotCore

/// Quick ticks do not line up. Only one reaction waits, and finishing the day beats a single tick.
struct ReactionQueue {
    private var waiting: Reaction?

    mutating func push(_ r: Reaction) {
        if waiting?.mood == .proudOfYou && r.mood == .trustMeBro { return }
        waiting = r
    }

    mutating func next() -> Reaction? {
        defer { waiting = nil }
        return waiting
    }
}
