import Foundation

/// The in-progress workout, saved after every action so it survives the app
/// being closed. There's only ever one; it's deleted when the workout is saved
/// or discarded.
public struct WorkoutSnapshot: Codable, Hashable, Sendable {
    public var workout: WorkoutID
    public var startedAt: Date
    /// Last time anything happened. Staleness is judged from this.
    public var savedAt: Date
    /// Position in `WorkoutPlan.steps()`.
    public var stepIndex: Int
    /// Logged sets per exercise, in plan order.
    public var logs: [[LoggedSet]]
    /// Indices of skipped exercises.
    public var skipped: [Int]
    public var restEndsAt: Date?
    public var restTotal: TimeInterval?
    /// True if it was on the review screen.
    public var finished: Bool
    /// Exercises swapped in for this workout (exercise index → exercise ID).
    /// Optional so snapshots saved before swaps existed still load.
    public var swaps: [Int: ExerciseID]?
    /// Block order if changed mid-workout (PROGRAM 12), by each block's first
    /// exercise index. Nil means plan order, including older snapshots.
    public var order: [Int]?

    public init(
        workout: WorkoutID, startedAt: Date, savedAt: Date = .now, stepIndex: Int,
        logs: [[LoggedSet]], skipped: [Int] = [], restEndsAt: Date? = nil,
        restTotal: TimeInterval? = nil, finished: Bool = false, swaps: [Int: ExerciseID]? = nil,
        order: [Int]? = nil
    ) {
        self.workout = workout
        self.startedAt = startedAt
        self.savedAt = savedAt
        self.stepIndex = stepIndex
        self.logs = logs
        self.skipped = skipped
        self.restEndsAt = restEndsAt
        self.restTotal = restTotal
        self.finished = finished
        self.swaps = swaps
        self.order = order
    }

    /// Within this window the workout resumes on its own. After it, the app
    /// asks whether to review and save or discard.
    public static let resumeWindow: TimeInterval = 6 * 60 * 60

    public func isStale(now: Date = .now) -> Bool {
        now.timeIntervalSince(savedAt) > Self.resumeWindow
    }

    /// Whether this snapshot still matches the plan it'll be restored into.
    /// Guards against a program change between saving and restoring.
    public func fits(_ plan: WorkoutPlan) -> Bool {
        plan.workout == workout
            && logs.count == plan.exercises.count
            && zip(logs, plan.exercises).allSatisfy { $0.count <= $1.sets.count }
            && skipped.allSatisfy { plan.exercises.indices.contains($0) }
            && (order.map(plan.isValidOrder) ?? true)
            && (0...plan.steps().count).contains(stepIndex)
    }
}
