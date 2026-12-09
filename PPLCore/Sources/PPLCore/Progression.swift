import Foundation

public struct LoggedSet: Codable, Hashable, Sendable {
    public var weight: Double
    public var reps: Int

    public init(weight: Double, reps: Int) {
        self.weight = weight
        self.reps = reps
    }
}

public struct ExerciseLog: Codable, Hashable, Sendable {
    public var exerciseID: ExerciseID
    public var sets: [LoggedSet]
    /// Only used for a main lift that missed: `true` = "Count it",
    /// `false` = "Bad day" (PROGRAM 4).
    public var missCounted: Bool

    public init(exerciseID: ExerciseID, sets: [LoggedSet], missCounted: Bool = true) {
        self.exerciseID = exerciseID
        self.sets = sets
        self.missCounted = missCounted
    }
}

/// A finished (or ended-early) session. Exercises that are missing or have no
/// sets are treated as skipped.
public struct SessionLog: Codable, Hashable, Sendable {
    public var workout: WorkoutID
    public var exercises: [ExerciseLog]

    public init(workout: WorkoutID, exercises: [ExerciseLog]) {
        self.workout = workout
        self.exercises = exercises
    }
}

/// What happened to one exercise when a session was completed.
public enum Outcome: Hashable, Sendable {
    case increased(from: Double, to: Double)
    case decreased(from: Double, to: Double)
    /// Same weight next time.
    case held
    /// A counted main-lift miss. `strikes` is the new count (1 or 2).
    case missed(strikes: Int)
    /// Third counted miss in a row: weight dropped 10% (PROGRAM 4).
    case deloaded(from: Double, to: Double)
    /// A main-lift miss marked "Bad day": no strike, same weight.
    case missNotCounted
    /// Not logged this session: weight and strikes unchanged (PROGRAM 11).
    case skipped
}

public struct CompletionResult: Hashable, Sendable {
    public let state: ProgramState
    public let outcomes: [ExerciseID: Outcome]
}

extension ProgramState {
    /// Main lifts in this session that missed, so the app can ask
    /// "Count this miss?" before completing.
    public static func mainLiftMisses(in session: SessionLog) -> [ExerciseID] {
        session.exercises.compactMap { log in
            guard Catalog.exercise(log.exerciseID)?.kind == .main, isMainMiss(log) else { return nil }
            return log.exerciseID
        }
    }

    /// A main-lift miss: any set under 5 reps, or any set dropped below the
    /// first set's weight (the session wasn't completed at that weight).
    static func isMainMiss(_ log: ExerciseLog) -> Bool {
        guard let first = log.sets.first?.weight else { return false }
        return log.sets.contains { $0.reps < 5 || $0.weight < first }
    }

    /// An accessory where the weight went down partway through.
    public static func droppedMidExercise(_ log: ExerciseLog) -> Bool {
        guard let first = log.sets.first?.weight else { return false }
        return log.sets.contains { $0.weight < first }
    }

    /// Applies the session to the program: progression for every exercise,
    /// then the rotation advances. Ending early still counts (PROGRAM 11).
    public func completing(_ session: SessionLog, settings: ProgramSettings = ProgramSettings())
        -> CompletionResult
    {
        var state = self
        var outcomes: [ExerciseID: Outcome] = [:]
        let template = Catalog.template(session.workout, settings: settings)

        for templateSlot in template.slots {
            // The log may be for any of the slot's options (a swap), and that
            // exercise progresses on its own (PROGRAM 13).
            let optionIDs = Set(templateSlot.options.map(\.id))
            guard let log = session.exercises.first(where: { optionIDs.contains($0.exerciseID) && !$0.sets.isEmpty }),
                let logged = templateSlot.options.first(where: { $0.id == log.exerciseID })
            else {
                outcomes[templateSlot.exercise.id] = .skipped
                continue
            }
            let slot = templateSlot.with(logged)
            let id = logged.id
            // Main lifts: the first set's weight (a later drop is a miss).
            // Accessories: the lowest weight used, so next time starts where
            // the whole range could be done (PROGRAM 5).
            let lifted = logged.kind == .main ? log.sets[0].weight : log.sets.map(\.weight).min()!
            var lift = state.lifts[id] ?? LiftState(workingWeight: lifted)
            lift.workingWeight = lifted

            let outcome: Outcome
            switch slot.exercise.kind {
            case .main:
                outcome = Self.progressMain(&lift, slot: slot, log: log, unit: settings.unit)
            case .accessory:
                outcome = Self.progressAccessory(&lift, slot: slot, log: log, unit: settings.unit)
            }
            state.lifts[id] = lift
            outcomes[id] = outcome
        }

        state.next = session.workout.next
        return CompletionResult(state: state, outcomes: outcomes)
    }

    // MARK: Main lifts (PROGRAM 3, 4)

    static func progressMain(_ lift: inout LiftState, slot: Slot, log: ExerciseLog, unit: WeightUnit) -> Outcome {
        let weight = lift.workingWeight
        lift.lastReps = nil

        if isMainMiss(log) {
            guard log.missCounted else {
                lift.lastChange = nil
                return .missNotCounted
            }
            lift.strikes += 1
            if lift.strikes >= 3 {
                let deloaded = deloadWeight(weight, unit: unit)
                lift.workingWeight = deloaded
                lift.strikes = 0
                lift.lastChange = .deload
                return .deloaded(from: weight, to: deloaded)
            }
            lift.lastChange = nil
            return .missed(strikes: lift.strikes)
        }

        // Stopped partway through without a miss: not a failure, just hold.
        guard log.sets.count >= slot.sets.count else {
            lift.lastChange = nil
            return .held
        }

        let next = weight + unit.increment(for: slot.exercise)
        lift.workingWeight = next
        lift.strikes = 0
        lift.lastChange = .up
        return .increased(from: weight, to: next)
    }

    /// 90%, rounded down to the unit's step (5 lb / 2.5 kg).
    public static func deloadWeight(_ weight: Double, unit: WeightUnit = .lb) -> Double {
        (weight * 0.9 / unit.step).rounded(.down) * unit.step
    }

    // MARK: Accessories (PROGRAM 5)

    static func progressAccessory(_ lift: inout LiftState, slot: Slot, log: ExerciseLog, unit: WeightUnit)
        -> Outcome
    {
        let weight = lift.workingWeight
        let range = slot.repRange
        let increment = unit.increment(for: slot.exercise)
        let reps = log.sets.map(\.reps)

        let allSetsAtTop = log.sets.count >= slot.sets.count && reps.allSatisfy { $0 >= range.upperBound }
        if allSetsAtTop {
            lift.workingWeight = weight + increment
            lift.lastReps = nil
            lift.lastChange = .up
            return .increased(from: weight, to: lift.workingWeight)
        }

        let belowRange = reps.contains { $0 < range.lowerBound }
        let floor = slot.exercise.isBodyweight ? 0 : increment
        if belowRange && weight - increment >= floor {
            lift.workingWeight = weight - increment
            lift.lastReps = nil
            lift.lastChange = .down
            return .decreased(from: weight, to: lift.workingWeight)
        }

        lift.lastReps = reps
        lift.lastChange = nil
        return .held
    }
}
