import Foundation

/// A look back over four rotations (DESIGN 4.11). Worked out from saved
/// workouts, so past recaps exist as soon as there's enough history.
public struct Recap: Hashable, Sendable, Identifiable {
    /// Rotations per recap: about when a real change in lifting stands out
    /// from session-to-session noise (DESIGN 4.11).
    public static let rotations = 4
    /// Bars shown beside the total, counting this recap.
    public static let maximumBars = 6

    /// 1 for the first recap.
    public let number: Int
    public let start: Date
    public let end: Date
    public let workouts: Int
    /// Weight × reps over every logged set, in the current unit.
    public let total: Double
    /// Totals of the latest recaps up to this one, oldest first.
    public let totals: [Double]
    public let lifts: [LiftChange]
    public let topSet: TopSet?

    public var id: Int { number }

    /// The rotations covered, e.g. 5...8.
    public var rotationRange: ClosedRange<Int> {
        ((number - 1) * Self.rotations + 1)...(number * Self.rotations)
    }

    /// A main lift's working weight, last recap against this one.
    public struct LiftChange: Hashable, Sendable, Identifiable {
        public enum Result: Hashable, Sendable {
            /// `deloaded` explains a lower weight.
            case weights(from: Double, to: Double, deloaded: Bool)
            case skipped
        }

        public let exerciseID: ExerciseID
        public let result: Result

        public var id: ExerciseID { exerciseID }
    }

    /// The best 5+ set: the most reps past the 5 needed.
    public struct TopSet: Hashable, Sendable {
        public let exerciseID: ExerciseID
        public let weight: Double
        public let reps: Int
        public let date: Date
        /// Beat every earlier estimated max for this lift.
        public let isNewBest: Bool

        public var extraReps: Int { reps - 5 }
    }
}

/// How far along the current recap is.
public struct RecapProgress: Hashable, Sendable {
    public let nextNumber: Int
    public let workoutsDone: Int

    public static let workoutsNeeded = Recap.rotations * WorkoutID.allCases.count
}

extension Recap {
    public typealias Session = (date: Date, log: SessionLog)

    /// Every completed recap, oldest first.
    public static func all(sessions: [Session], settings: ProgramSettings) -> [Recap] {
        let sorted = sessions.sorted { $0.date < $1.date }
        let blocks = split(sorted).complete
        var recaps: [Recap] = []
        var earlier: [Session] = []

        for (index, block) in blocks.enumerated() {
            let total = block.reduce(0) { $0 + settings.totalWeight(of: $1.log) }
            let totals = recaps.map(\.total) + [total]
            recaps.append(
                Recap(
                    number: index + 1, start: block.first!.date, end: block.last!.date,
                    workouts: block.count, total: total, totals: Array(totals.suffix(maximumBars)),
                    lifts: mainLifts.map { change($0, earlier: earlier, block: block) },
                    topSet: topSet(earlier: earlier, block: block)))
            earlier += block
        }
        return recaps
    }

    public static func progress(sessions: [Session]) -> RecapProgress {
        let parts = split(sessions.sorted { $0.date < $1.date })
        return RecapProgress(nextNumber: parts.complete.count + 1, workoutsDone: parts.rest.count)
    }

    /// Main lifts in display order.
    static let mainLifts = [
        Catalog.squat.id, Catalog.deadlift.id, Catalog.bench.id, Catalog.overheadPress.id, Catalog.barbellRow.id,
    ]

    /// Groups workouts into blocks of four rotations. A rotation ends with Legs B.
    private static func split(_ sorted: [Session]) -> (complete: [[Session]], rest: [Session]) {
        var complete: [[Session]] = []
        var current: [Session] = []
        var rotationsDone = 0
        for session in sorted {
            current.append(session)
            guard session.log.workout == .legsB else { continue }
            rotationsDone += 1
            if rotationsDone == rotations {
                complete.append(current)
                current = []
                rotationsDone = 0
            }
        }
        return (complete, current)
    }

    /// Working weights in order: the first set's, since a later drop is a miss.
    private static func workingWeights(_ id: ExerciseID, _ sessions: [Session]) -> [Double] {
        sessions.compactMap { session in
            session.log.exercises.first { $0.exerciseID == id }?.sets.first?.weight
        }
    }

    private static func change(_ id: ExerciseID, earlier: [Session], block: [Session]) -> LiftChange {
        let now = workingWeights(id, block)
        guard let to = now.last else { return LiftChange(exerciseID: id, result: .skipped) }
        let before = workingWeights(id, earlier).last
        let from = before ?? now[0]
        // A drop of 5% or more between workouts, as on the lift charts.
        let path = (before.map { [$0] } ?? []) + now
        let dropped = zip(path, path.dropFirst()).contains { $1 < $0 * 0.95 }
        return LiftChange(exerciseID: id, result: .weights(from: from, to: to, deloaded: to < from && dropped))
    }

    private static func topSet(earlier: [Session], block: [Session]) -> TopSet? {
        var candidates: [TopSet] = []
        for id in mainLifts {
            var best = amraps(id, earlier).map(\.estimatedMax).max()
            for set in amraps(id, block) {
                // Nothing to beat the first time, so it doesn't count.
                if let previous = best {
                    candidates.append(
                        TopSet(exerciseID: id, weight: set.weight, reps: set.reps, date: set.date,
                               isNewBest: set.estimatedMax > previous))
                }
                best = max(best ?? 0, set.estimatedMax)
            }
        }
        let past = candidates.filter { $0.extraReps > 0 }
        // New bests first: otherwise an easy set after a deload would win.
        let bests = past.filter(\.isNewBest)
        return (bests.isEmpty ? past : bests).max { ($0.reps, $0.date) < ($1.reps, $1.date) }
    }

    /// The 5+ sets of a lift. Only when every set was logged: if the lift
    /// ended early, the last set isn't the 5+ set.
    private static func amraps(
        _ id: ExerciseID, _ sessions: [Session]
    ) -> [(date: Date, weight: Double, reps: Int, estimatedMax: Double)] {
        sessions.compactMap { session in
            guard let log = session.log.exercises.first(where: { $0.exerciseID == id }),
                let slot = Catalog.template(session.log.workout).slots.first(where: { $0.exercise.id == id }),
                log.sets.count >= slot.sets.count, let last = log.sets.last
            else { return nil }
            return (session.date, last.weight, last.reps, Metrics.estimatedMax(weight: last.weight, reps: last.reps))
        }
    }
}

extension ProgramSettings {
    /// How many times an exercise's logged weight counts. Dumbbell weights are
    /// entered for one dumbbell, and most exercises use two.
    public func loadMultiplier(for id: ExerciseID) -> Double {
        if let custom = customExercises.first(where: { $0.id == id }) {
            guard !custom.isBodyweight, let base = Catalog.defaultExercise(forSlot: custom.slotKey) else { return 1 }
            return Catalog.usesTwoDumbbells(base) ? 2 : 1
        }
        return Catalog.exercise(id).map(Catalog.usesTwoDumbbells) == true ? 2 : 1
    }

    /// Weight × reps over a workout. Bodyweight exercises count added weight only.
    public func totalWeight(of log: SessionLog) -> Double {
        log.exercises.reduce(0) { total, exercise in
            let lifted = exercise.sets.reduce(0) { $0 + $1.weight * Double($1.reps) }
            return total + lifted * loadMultiplier(for: exercise.exerciseID)
        }
    }
}

extension Catalog {
    /// The dumbbell overhead extension holds one dumbbell in both hands. A row
    /// is done on both sides, so it counts twice like the rest.
    public static func usesTwoDumbbells(_ exercise: Exercise) -> Bool {
        exercise.equipment == .dumbbell && exercise.id != dumbbellOverheadExtension.id
    }
}
