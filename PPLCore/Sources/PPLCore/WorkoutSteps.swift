/// One set to perform, in the order the workout screen walks through them.
public struct WorkoutStep: Hashable, Sendable {
    /// Index into `WorkoutPlan.exercises`.
    public let exerciseIndex: Int
    public let setIndex: Int
    /// Seconds of rest after this set. 0 between superset halves and after
    /// the final set of the workout.
    public let restAfter: Int
}

extension WorkoutPlan {
    /// Exercises grouped the way they're performed: each exercise on its own,
    /// or a superset's exercises together. Blocks are what can be reordered
    /// mid-workout (PROGRAM 12).
    public func blocks() -> [[Int]] {
        var blocks: [[Int]] = []
        var index = 0
        while index < exercises.count {
            var block = [index]
            if let group = exercises[index].slot.supersetGroup {
                while let next = block.last.map({ $0 + 1 }), next < exercises.count,
                    exercises[next].slot.supersetGroup == group
                {
                    block.append(next)
                }
            }
            blocks.append(block)
            index = block.last! + 1
        }
        return blocks
    }

    /// The plan's own block order, by each block's first exercise index.
    public var defaultOrder: [Int] { blocks().map { $0[0] } }

    /// Whether `order` lists every block exactly once.
    public func isValidOrder(_ order: [Int]) -> Bool {
        order.count == blocks().count && Set(order) == Set(defaultOrder)
    }

    /// Every set in performing order. Supersets alternate A1, B1, A2, B2, …
    /// with no rest after A and normal rest after B (PROGRAM 7). `order` lists
    /// blocks by their first exercise index; nil means plan order.
    public func steps(rest: RestSettings = RestSettings(), order: [Int]? = nil) -> [WorkoutStep] {
        let all = blocks()
        let byStart = Dictionary(uniqueKeysWithValues: all.map { ($0[0], $0) })
        let ordered = (order.flatMap { isValidOrder($0) ? $0 : nil } ?? defaultOrder).compactMap { byStart[$0] }

        var steps: [WorkoutStep] = []
        for block in ordered {
            let restAfterRound = block.map { rest.seconds(for: exercises[$0].exercise) }.max() ?? 0
            let rounds = block.map { exercises[$0].sets.count }.max() ?? 0
            for round in 0..<rounds {
                let members = block.filter { round < exercises[$0].sets.count }
                for (position, exerciseIndex) in members.enumerated() {
                    let isLastInRound = position == members.count - 1
                    steps.append(
                        WorkoutStep(
                            exerciseIndex: exerciseIndex, setIndex: round,
                            restAfter: isLastInRound ? restAfterRound : 0))
                }
            }
        }

        // Nothing to rest for after the final set.
        if let last = steps.popLast() {
            steps.append(
                WorkoutStep(exerciseIndex: last.exerciseIndex, setIndex: last.setIndex, restAfter: 0))
        }
        return steps
    }
}
