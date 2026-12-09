import Foundation
import Observation
import PPLCore

/// The app's handle on a workout in progress. The rules live in PPLCore's
/// `WorkoutProgress` (tested there); this class makes it observable for the
/// screens, supplies the clock, and saves a snapshot after every action so
/// the workout survives the app being closed. Nothing is saved to history
/// until the finish screen.
@MainActor
@Observable
final class WorkoutSession: Identifiable {
    typealias Phase = WorkoutProgress.Phase
    typealias Cue = WorkoutProgress.Cue

    private(set) var progress: WorkoutProgress

    /// Called with a fresh snapshot after every action.
    @ObservationIgnored var persist: ((WorkoutSnapshot) -> Void)?

    init(plan: WorkoutPlan, rest: RestSettings, swaps: [Int: ExerciseID] = [:]) {
        progress = WorkoutProgress(plan: plan, rest: rest, unit: Format.unit, swaps: swaps)
    }

    /// Restores a saved workout. Returns nil if the snapshot no longer fits the plan.
    init?(plan: WorkoutPlan, rest: RestSettings, snapshot: WorkoutSnapshot, now: Date = .now) {
        guard let restored = WorkoutProgress(plan: plan, rest: rest, unit: Format.unit, snapshot: snapshot, now: now)
        else { return nil }
        progress = restored
    }

    /// Runs an action, then saves a snapshot.
    private func act(_ action: (inout WorkoutProgress) -> Void) {
        action(&progress)
        persist?(progress.snapshot)
    }

    // MARK: State (read from WorkoutProgress)

    var plan: WorkoutPlan { progress.plan }
    var order: [Int] { progress.order }
    var steps: [WorkoutStep] { progress.steps }
    var startedAt: Date { progress.startedAt }
    var phase: Phase { progress.phase }
    var logs: [[LoggedSet]] { progress.logs }
    var skipped: Set<Int> { progress.skipped }
    var lastLogged: (exerciseIndex: Int, set: LoggedSet)? { progress.lastLogged }
    var snapshot: WorkoutSnapshot { progress.snapshot }
    var duration: TimeInterval { progress.duration }
    var currentStep: WorkoutStep? { progress.currentStep }
    var current: PlannedExercise? { progress.current }
    var currentSet: PlannedSet? { progress.currentSet }
    var exerciseNumber: Int { progress.exerciseNumber }
    var isFirstSetOfExercise: Bool { progress.isFirstSetOfExercise }
    var endedEarly: Bool { progress.endedEarly }
    var loggedSetCount: Int { progress.loggedSetCount }

    /// The entry being edited for the current set. Typing isn't saved until
    /// the next action, as before.
    var weight: Double {
        get { progress.weight }
        set { progress.weight = newValue }
    }

    var reps: Int {
        get { progress.reps }
        set { progress.reps = newValue }
    }

    func canMove(block start: Int) -> Bool { progress.canMove(block: start) }
    func canSwap(_ exerciseIndex: Int) -> Bool { progress.canSwap(exerciseIndex) }
    func supersetPartner(after exerciseIndex: Int) -> PlannedExercise? { progress.supersetPartner(after: exerciseIndex) }
    func sessionLog(missCounted: [ExerciseID: Bool] = [:]) -> SessionLog { progress.sessionLog(missCounted: missCounted) }

    // MARK: Actions

    func logSet() { act { $0.logSet() } }
    func skipExercise() { act { $0.skipExercise() } }
    func finish(recordActivity: Bool = true) { act { $0.finish(recordActivity: recordActivity) } }
    func endRest() { act { $0.endRest() } }

    func editSet(exerciseIndex: Int, setIndex: Int, weight: Double, reps: Int) {
        act { $0.editSet(exerciseIndex: exerciseIndex, setIndex: setIndex, weight: weight, reps: reps) }
    }

    func deleteSet(exerciseIndex: Int, setIndex: Int) {
        act { $0.deleteSet(exerciseIndex: exerciseIndex, setIndex: setIndex) }
    }

    func reorder(movable: [Int]) {
        guard progress.reorder(movable: movable) else { return }
        persist?(progress.snapshot)
    }

    func swap(_ exerciseIndex: Int, to planned: PlannedExercise, usual: ExerciseID) {
        guard progress.swap(exerciseIndex, to: planned, usual: usual) else { return }
        persist?(progress.snapshot)
    }

    func adjustRest(by seconds: TimeInterval) {
        guard progress.adjustRest(by: seconds) else { return }
        persist?(progress.snapshot)
    }

    /// Advances the rest timer, every quarter second. Returns a cue to play.
    /// Not saved: the snapshot stores the rest end time, not progress toward it.
    /// Works on a copy so the screens only redraw when something changed.
    func tick(now: Date = .now) -> Cue? {
        guard case .resting = progress.phase else { return nil }
        var next = progress
        let cue = next.tick(now: now)
        if cue != nil || next.phase != progress.phase { progress = next }
        return cue
    }

    static func fallbackWeight(_ exercise: Exercise) -> Double {
        WorkoutProgress.fallbackWeight(exercise, unit: Format.unit)
    }
}
