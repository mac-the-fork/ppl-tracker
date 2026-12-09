public struct PlannedSet: Hashable, Sendable {
    public let prescription: SetPrescription
    /// Target weight. `nil` when the exercise has no working weight yet
    /// (first use, or main lift before the starting-weight setup).
    public let weight: Double?
    /// Reps to pre-fill in the logging screen.
    public let prefillReps: Int
}

public struct PlannedExercise: Hashable, Sendable {
    public let slot: Slot
    public let sets: [PlannedSet]
    /// How the weight changed going into today, if it did.
    public let change: WeightChange?

    public var exercise: Exercise { slot.exercise }
    public var needsWeight: Bool { sets.first?.weight == nil }
}

/// Today's workout with every set's target filled in.
public struct WorkoutPlan: Hashable, Sendable {
    public let workout: WorkoutID
    public let exercises: [PlannedExercise]

    public init(workout: WorkoutID, exercises: [PlannedExercise]) {
        self.workout = workout
        self.exercises = exercises
    }

    public var mainLift: PlannedExercise? {
        exercises.first { $0.exercise.kind == .main }
    }

    /// The same plan with one exercise replaced, e.g. after a swap.
    public func replacing(_ index: Int, with exercise: PlannedExercise) -> WorkoutPlan {
        var list = exercises
        list[index] = exercise
        return WorkoutPlan(workout: workout, exercises: list)
    }

    /// The plan with swaps applied (exercise index → exercise ID). Swaps to
    /// exercises that aren't options for that slot are ignored.
    public func applying(_ swaps: [Int: ExerciseID], state: ProgramState) -> WorkoutPlan {
        swaps.reduce(self) { plan, swap in
            guard plan.exercises.indices.contains(swap.key) else { return plan }
            let slot = plan.exercises[swap.key].slot
            guard let exercise = slot.options.first(where: { $0.id == swap.value }) else { return plan }
            return plan.replacing(swap.key, with: state.planned(slot.with(exercise)))
        }
    }
}

extension ProgramState {
    /// The plan for the next workout in the rotation.
    public func nextPlan(settings: ProgramSettings = ProgramSettings()) -> WorkoutPlan {
        plan(next, settings: settings)
    }

    /// The plan for a given workout, using current working weights.
    public func plan(_ workout: WorkoutID, settings: ProgramSettings = ProgramSettings())
        -> WorkoutPlan
    {
        let template = Catalog.template(workout, settings: settings)
        return WorkoutPlan(workout: workout, exercises: template.slots.map(planned))
    }

    /// One slot's targets from its chosen exercise's own working weight and
    /// last reps. Also used when swapping an exercise.
    public func planned(_ slot: Slot) -> PlannedExercise {
        let lift = lifts[slot.exercise.id]
        let sets = slot.sets.enumerated().map { index, prescription in
            PlannedSet(
                prescription: prescription,
                weight: lift?.workingWeight,
                prefillReps: Self.prefill(index: index, prescription: prescription, lastReps: lift?.lastReps))
        }
        return PlannedExercise(slot: slot, sets: sets, change: lift?.lastChange)
    }

    /// Main lifts pre-fill their target (5). Accessories pre-fill what was done on
    /// the same set last time, or the bottom of the range after a weight change.
    static func prefill(index: Int, prescription: SetPrescription, lastReps: [Int]?) -> Int {
        if case .range = prescription.reps, let lastReps, index < lastReps.count {
            return lastReps[index]
        }
        return prescription.reps.minimum
    }
}
