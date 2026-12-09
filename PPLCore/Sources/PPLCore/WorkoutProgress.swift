import Foundation

/// A workout in progress (DESIGN 4.3–4.6): walks the plan's steps, holds what's
/// been logged, and tracks rest. A plain value with no clock or storage of its
/// own: every action that depends on time takes `now`, so it can be tested.
/// The app wraps it to run the timer and save snapshots.
public struct WorkoutProgress: Sendable {
    public enum Phase: Equatable, Sendable {
        case lifting
        /// The end time, not a countdown, so the timer survives backgrounding.
        case resting(endsAt: Date, total: TimeInterval)
        case finished
    }

    /// A sound to play during rest.
    public enum Cue: Equatable, Sendable { case warning, done }

    /// Seconds before rest ends when the warning cue plays.
    public static let warningLead: TimeInterval = 15

    public private(set) var plan: WorkoutPlan
    /// Exercises swapped in this workout (exercise index → exercise ID).
    public private(set) var swaps: [Int: ExerciseID]
    /// Block order (PROGRAM 12), by each block's first exercise index.
    public private(set) var order: [Int]
    public private(set) var steps: [WorkoutStep]
    public let rest: RestSettings
    /// The unit weights are logged in, for first-use fallback weights.
    public let unit: WeightUnit
    public private(set) var startedAt: Date
    /// When anything last happened, so a workout resumed days later still
    /// reports how long it actually took.
    public private(set) var lastActivityAt: Date

    public private(set) var index = 0
    public private(set) var phase: Phase = .lifting
    public private(set) var logs: [[LoggedSet]]
    public private(set) var skipped: Set<Int> = []
    public private(set) var lastLogged: (exerciseIndex: Int, set: LoggedSet)?

    /// The entry being edited for the current set.
    public var weight: Double = 0
    public var reps: Int = 0

    private var warningFired = false

    public init(
        plan: WorkoutPlan, rest: RestSettings, unit: WeightUnit, swaps: [Int: ExerciseID] = [:], now: Date = .now
    ) {
        self.plan = plan
        self.swaps = swaps
        self.rest = rest
        self.unit = unit
        self.order = plan.defaultOrder
        self.steps = plan.steps(rest: rest)
        self.logs = Array(repeating: [], count: plan.exercises.count)
        self.startedAt = now
        self.lastActivityAt = now
        loadEntry()
    }

    /// Restores a saved workout. Returns nil if the snapshot no longer fits
    /// the plan (e.g. the program changed in an update).
    public init?(plan: WorkoutPlan, rest: RestSettings, unit: WeightUnit, snapshot: WorkoutSnapshot, now: Date = .now) {
        guard snapshot.fits(plan) else { return nil }
        self.plan = plan
        self.rest = rest
        self.unit = unit
        self.order = snapshot.order ?? plan.defaultOrder
        self.steps = plan.steps(rest: rest, order: snapshot.order)
        self.logs = snapshot.logs
        self.swaps = snapshot.swaps ?? [:]
        self.skipped = Set(snapshot.skipped)
        self.startedAt = snapshot.startedAt
        self.lastActivityAt = snapshot.savedAt
        self.index = snapshot.stepIndex
        if let last = snapshot.logs.indices.last(where: { !snapshot.logs[$0].isEmpty }),
            let set = snapshot.logs[last].last
        {
            lastLogged = (last, set)
        }
        loadEntry()

        if snapshot.finished || currentStep == nil {
            phase = .finished
        } else if let endsAt = snapshot.restEndsAt, let total = snapshot.restTotal, endsAt > now {
            phase = .resting(endsAt: endsAt, total: total)
            warningFired = endsAt.timeIntervalSince(now) <= Self.warningLead
        }
    }

    public var snapshot: WorkoutSnapshot {
        var restEndsAt: Date?
        var restTotal: TimeInterval?
        if case .resting(let endsAt, let total) = phase {
            restEndsAt = endsAt
            restTotal = total
        }
        return WorkoutSnapshot(
            workout: plan.workout, startedAt: startedAt, savedAt: lastActivityAt, stepIndex: index, logs: logs,
            skipped: skipped.sorted(), restEndsAt: restEndsAt, restTotal: restTotal,
            finished: phase == .finished, swaps: swaps.isEmpty ? nil : swaps,
            order: order == plan.defaultOrder ? nil : order)
    }

    public var duration: TimeInterval { lastActivityAt.timeIntervalSince(startedAt) }

    // MARK: Where we are

    public var currentStep: WorkoutStep? { index < steps.count ? steps[index] : nil }

    public var current: PlannedExercise? { currentStep.map { plan.exercises[$0.exerciseIndex] } }

    public var currentSet: PlannedSet? {
        guard let step = currentStep else { return nil }
        return plan.exercises[step.exerciseIndex].sets[step.setIndex]
    }

    /// 1-based count for "3 of 6": exercises finished or skipped, plus the
    /// current one. Independent of order, so it stays right after a reorder.
    public var exerciseNumber: Int {
        let finished = plan.exercises.indices.filter {
            skipped.contains($0) || logs[$0].count >= plan.exercises[$0].sets.count
        }.count
        return min(finished + 1, plan.exercises.count)
    }

    public var isFirstSetOfExercise: Bool {
        guard let step = currentStep else { return false }
        return logs[step.exerciseIndex].isEmpty && step.setIndex == 0
    }

    /// Ended with the End button or with skipped exercises (PROGRAM 11).
    public var endedEarly: Bool { index < steps.count || !skipped.isEmpty }

    public var loggedSetCount: Int { logs.reduce(0) { $0 + $1.count } }

    // MARK: Logging

    public mutating func logSet(now: Date = .now) {
        guard let step = currentStep else { return }
        let set = LoggedSet(weight: weight, reps: reps)
        logs[step.exerciseIndex].append(set)
        lastLogged = (step.exerciseIndex, set)

        index += 1
        skipPastDone()
        loadEntry()

        if currentStep == nil {
            phase = .finished
        } else if step.restAfter > 0 {
            let total = TimeInterval(step.restAfter)
            phase = .resting(endsAt: now.addingTimeInterval(total), total: total)
            warningFired = total <= Self.warningLead
        } else {
            phase = .lifting
        }
        lastActivityAt = now
    }

    /// Skips the rest of the current exercise. Sets already logged are kept.
    public mutating func skipExercise(now: Date = .now) {
        guard let step = currentStep else { return }
        skipped.insert(step.exerciseIndex)
        skipPastDone()
        loadEntry()
        phase = currentStep == nil ? .finished : .lifting
        lastActivityAt = now
    }

    /// `recordActivity: false` when reopening an old workout for review, so
    /// its duration and date stay as they were.
    public mutating func finish(now: Date = .now, recordActivity: Bool = true) {
        phase = .finished
        if recordActivity { lastActivityAt = now }
    }

    // MARK: Fixing typos (DESIGN 4.5)

    /// Corrects a logged set. If it's the latest set of the exercise in
    /// progress, the corrected weight also carries forward to the next set.
    public mutating func editSet(exerciseIndex: Int, setIndex: Int, weight newWeight: Double, reps newReps: Int, now: Date = .now) {
        guard logs.indices.contains(exerciseIndex), logs[exerciseIndex].indices.contains(setIndex) else { return }
        let corrected = LoggedSet(weight: newWeight, reps: newReps)
        logs[exerciseIndex][setIndex] = corrected
        if let last = lastLogged, last.exerciseIndex == exerciseIndex, setIndex == logs[exerciseIndex].count - 1 {
            lastLogged = (exerciseIndex, corrected)
        }
        if currentStep?.exerciseIndex == exerciseIndex, setIndex == logs[exerciseIndex].count - 1 {
            weight = newWeight
        }
        lastActivityAt = now
    }

    /// Removes a logged set. Deleting the set just logged mid-workout steps
    /// back so that set comes up again; on Review it's simply removed.
    public mutating func deleteSet(exerciseIndex: Int, setIndex: Int, now: Date = .now) {
        guard logs.indices.contains(exerciseIndex), logs[exerciseIndex].indices.contains(setIndex) else { return }
        let removed = logs[exerciseIndex].remove(at: setIndex)
        let wasJustLogged = lastLogged.map { $0.exerciseIndex == exerciseIndex && $0.set == removed } ?? false
        lastLogged = nil

        if phase != .finished, wasJustLogged,
            let back = steps.firstIndex(where: { $0.exerciseIndex == exerciseIndex && $0.setIndex == setIndex })
        {
            index = back
            loadEntry()
            weight = removed.weight
            reps = removed.reps
            phase = .lifting
        }
        lastActivityAt = now
    }

    // MARK: Changing the order (PROGRAM 12)

    /// Whether a block can be dragged: not the main lift, not skipped and not
    /// finished. The block is identified by its first exercise index.
    public func canMove(block start: Int) -> Bool {
        guard let block = plan.blocks().first(where: { $0[0] == start }) else { return false }
        return block.allSatisfy { index in
            plan.exercises[index].exercise.kind != .main && !skipped.contains(index)
                && logs[index].count < plan.exercises[index].sets.count
        }
    }

    /// Applies a new order for the movable blocks. Fixed blocks stay in
    /// front, in their current order, so nothing jumps ahead of the main lift
    /// or a finished exercise. Returns false if nothing changed.
    @discardableResult
    public mutating func reorder(movable: [Int], now: Date = .now) -> Bool {
        let fixed = order.filter { !canMove(block: $0) }
        let newOrder = fixed + movable
        guard plan.isValidOrder(newOrder), newOrder != order else { return false }
        let before = currentStep
        order = newOrder
        steps = plan.steps(rest: rest, order: newOrder)
        index = steps.firstIndex { !isDone($0) } ?? steps.count
        // Keep anything typed for the current set unless the set changed.
        if currentStep?.exerciseIndex != before?.exerciseIndex || currentStep?.setIndex != before?.setIndex {
            loadEntry()
        }
        lastActivityAt = now
        return true
    }

    // MARK: Swaps (PROGRAM 13)

    /// The other half of a superset when `exerciseIndex` is its first half.
    public func supersetPartner(after exerciseIndex: Int) -> PlannedExercise? {
        let next = exerciseIndex + 1
        guard let group = plan.exercises[exerciseIndex].slot.supersetGroup,
            plan.exercises.indices.contains(next),
            plan.exercises[next].slot.supersetGroup == group
        else { return nil }
        return plan.exercises[next]
    }

    /// Swaps are allowed for accessories before their first set is logged.
    public func canSwap(_ exerciseIndex: Int) -> Bool {
        plan.exercises[exerciseIndex].slot.isSwappable && logs[exerciseIndex].isEmpty
    }

    /// Replaces an exercise for this workout. The new exercise shares the
    /// slot's scheme, so the step order doesn't change. Returns false if the
    /// swap isn't allowed.
    @discardableResult
    public mutating func swap(_ exerciseIndex: Int, to planned: PlannedExercise, usual: ExerciseID, now: Date = .now) -> Bool {
        guard canSwap(exerciseIndex) else { return false }
        plan = plan.replacing(exerciseIndex, with: planned)
        // Swapping back to the usual exercise clears the swap.
        swaps[exerciseIndex] = planned.exercise.id == usual ? nil : planned.exercise.id
        if currentStep?.exerciseIndex == exerciseIndex { loadEntry() }
        lastActivityAt = now
        return true
    }

    // MARK: Rest (DESIGN 4.4)

    /// Adds or removes rest time, never ending sooner than a second from now.
    /// Returns false when not resting.
    @discardableResult
    public mutating func adjustRest(by seconds: TimeInterval, now: Date = .now) -> Bool {
        guard case .resting(let endsAt, let total) = phase else { return false }
        let newEnd = max(now.addingTimeInterval(1), endsAt.addingTimeInterval(seconds))
        let remaining = newEnd.timeIntervalSince(now)
        if remaining > Self.warningLead { warningFired = false }
        phase = .resting(endsAt: newEnd, total: max(total, remaining))
        lastActivityAt = now
        return true
    }

    public mutating func endRest(now: Date = .now) {
        if case .resting = phase { phase = .lifting }
        lastActivityAt = now
    }

    /// Advances the rest timer. Returns a cue to play, if one is due.
    public mutating func tick(now: Date = .now) -> Cue? {
        guard case .resting(let endsAt, _) = phase else { return nil }
        let left = endsAt.timeIntervalSince(now)
        if left <= 0 {
            phase = .lifting
            // Coming back from the background long after rest ended: no chime.
            return left > -3 ? .done : nil
        }
        if left <= Self.warningLead && !warningFired {
            warningFired = true
            return .warning
        }
        return nil
    }

    // MARK: Saving

    public func sessionLog(missCounted: [ExerciseID: Bool] = [:]) -> SessionLog {
        let exercises = plan.exercises.enumerated().compactMap { index, planned -> ExerciseLog? in
            guard !logs[index].isEmpty else { return nil }
            let id = planned.exercise.id
            return ExerciseLog(exerciseID: id, sets: logs[index], missCounted: missCounted[id] ?? true)
        }
        return SessionLog(workout: plan.workout, exercises: exercises)
    }

    // MARK: Helpers

    /// Moves past skipped exercises and sets already logged. Sets can be
    /// logged ahead of their place after a reorder mid-exercise.
    private mutating func skipPastDone() {
        while let step = currentStep, isDone(step) { index += 1 }
    }

    private func isDone(_ step: WorkoutStep) -> Bool {
        skipped.contains(step.exerciseIndex) || logs[step.exerciseIndex].count > step.setIndex
    }

    /// Pre-fills the entry: the weight used on the last set of this exercise,
    /// else the planned weight; reps from the plan.
    private mutating func loadEntry() {
        guard let step = currentStep else { return }
        let planned = plan.exercises[step.exerciseIndex]
        let set = planned.sets[step.setIndex]
        weight = logs[step.exerciseIndex].last?.weight ?? set.weight ?? Self.fallbackWeight(planned.exercise, unit: unit)
        reps = set.prefillReps
    }

    /// A starting weight for an exercise with none yet.
    public static func fallbackWeight(_ exercise: Exercise, unit: WeightUnit) -> Double {
        if exercise.isBodyweight { return 0 }
        if exercise.id == Catalog.deadlift.id { return unit.deadliftStart }
        return exercise.kind == .main ? unit.bar : (unit == .lb ? 20 : 10)
    }
}
