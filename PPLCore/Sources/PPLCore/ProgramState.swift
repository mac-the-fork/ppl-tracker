import Foundation

/// How an exercise's weight changed after its last session. Drives
/// "Weight goes up today" on the Today screen.
public enum WeightChange: String, Codable, Hashable, Sendable {
    case up, down, deload
}

/// Progression state for one exercise.
public struct LiftState: Codable, Hashable, Sendable {
    /// Pounds. For bodyweight exercises this is *added* weight.
    public var workingWeight: Double
    /// Consecutive counted misses on a main lift (PROGRAM 4).
    public var strikes: Int
    /// Reps from the last session at this weight, used to pre-fill accessories.
    /// Cleared whenever the weight changes.
    public var lastReps: [Int]?
    /// Set when the last session changed the weight.
    public var lastChange: WeightChange?

    public init(
        workingWeight: Double, strikes: Int = 0, lastReps: [Int]? = nil,
        lastChange: WeightChange? = nil
    ) {
        self.workingWeight = workingWeight
        self.strikes = strikes
        self.lastReps = lastReps
        self.lastChange = lastChange
    }
}

/// Everything the engine needs to know between sessions. Codable so the app
/// can persist it as-is.
public struct ProgramState: Codable, Hashable, Sendable {
    /// The next workout in the rotation.
    public var next: WorkoutID
    public var lifts: [ExerciseID: LiftState]

    public init(next: WorkoutID = .pullA, lifts: [ExerciseID: LiftState] = [:]) {
        self.next = next
        self.lifts = lifts
    }
}

/// A variation the user has added to a slot, e.g. "Decline curl" in the curl slot.
/// It's its own exercise with its own weight and progress (PROGRAM 13).
public struct CustomExercise: Codable, Hashable, Sendable, Identifiable {
    public let id: ExerciseID
    public var name: String
    public var slotKey: String
    public var isBodyweight: Bool

    public init(id: ExerciseID = ExerciseID(rawValue: "custom_" + UUID().uuidString.lowercased()),
                name: String, slotKey: String, isBodyweight: Bool) {
        self.id = id
        self.name = name
        self.slotKey = slotKey
        self.isBodyweight = isBodyweight
    }

    /// The full exercise, borrowing kind, increment and rest from the slot's default.
    public var exercise: Exercise? {
        guard let base = Catalog.defaultExercise(forSlot: slotKey) else { return nil }
        let equipment: Equipment = isBodyweight ? .bodyweight : (base.isBodyweight ? .dumbbell : base.equipment)
        return Exercise(id: id, name: name, kind: .accessory, equipment: equipment,
                        increment: base.increment, restCategory: base.restCategory)
    }
}

public struct ProgramSettings: Codable, Hashable, Sendable {
    public var verticalPull: VerticalPull
    public var rest: RestSettings
    /// Default exercise per slot key, when not the program's default.
    public var slotChoices: [String: ExerciseID]
    public var customExercises: [CustomExercise]
    /// Optional ab work on deadlift and squat days (the post).
    public var abWork: Bool
    /// The user's own notes per exercise, shown in its guide.
    public var exerciseNotes: [ExerciseID: String]
    /// Pounds or kilograms (PROGRAM 14).
    public var unit: WeightUnit
    /// Lean bulk, maintain or cut (PROGRAM 15).
    public var goal: Goal
    /// When the goal was last chosen. The Body chart's target band starts
    /// here, so switching goals doesn't judge months of the old goal.
    public var goalSince: Date?

    public init(
        verticalPull: VerticalPull = .latPulldown, rest: RestSettings = RestSettings(),
        slotChoices: [String: ExerciseID] = [:], customExercises: [CustomExercise] = [],
        abWork: Bool = true, exerciseNotes: [ExerciseID: String] = [:], unit: WeightUnit = .lb,
        goal: Goal = .leanBulk, goalSince: Date? = nil
    ) {
        self.verticalPull = verticalPull
        self.rest = rest
        self.slotChoices = slotChoices
        self.customExercises = customExercises
        self.abWork = abWork
        self.exerciseNotes = exerciseNotes
        self.unit = unit
        self.goal = goal
        self.goalSince = goalSince
    }

    enum CodingKeys: String, CodingKey {
        case verticalPull, rest, slotChoices, customExercises, abWork, exerciseNotes, unit, goal, goalSince
    }

    /// Fields added after the first release default when missing, so settings
    /// already saved on the phone keep loading.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        verticalPull = try c.decodeIfPresent(VerticalPull.self, forKey: .verticalPull) ?? .latPulldown
        rest = try c.decodeIfPresent(RestSettings.self, forKey: .rest) ?? RestSettings()
        slotChoices = try c.decodeIfPresent([String: ExerciseID].self, forKey: .slotChoices) ?? [:]
        customExercises = try c.decodeIfPresent([CustomExercise].self, forKey: .customExercises) ?? []
        abWork = try c.decodeIfPresent(Bool.self, forKey: .abWork) ?? true
        exerciseNotes = try c.decodeIfPresent([ExerciseID: String].self, forKey: .exerciseNotes) ?? [:]
        unit = try c.decodeIfPresent(WeightUnit.self, forKey: .unit) ?? .lb
        goal = try c.decodeIfPresent(Goal.self, forKey: .goal) ?? .leanBulk
        goalSince = try c.decodeIfPresent(Date.self, forKey: .goalSince)
    }

    /// The chosen default for a slot. The older vertical-pull setting still
    /// applies when no choice has been made.
    public func choice(forSlot key: String) -> ExerciseID? {
        if let id = slotChoices[key] { return id }
        if key == "pull.vertical" { return verticalPull.exercise.id }
        return nil
    }

    public func variations(forSlot key: String) -> [Exercise] {
        customExercises.filter { $0.slotKey == key }.compactMap(\.exercise)
    }

    /// Any exercise by ID: the catalog or one of the user's variations.
    public func exercise(_ id: ExerciseID) -> Exercise? {
        Catalog.exercise(id) ?? customExercises.first { $0.id == id }?.exercise
    }
}

/// Rest by category (PROGRAM 10). `overrides` sets one exercise's rest; the
/// app's Settings only change the categories.
public struct RestSettings: Codable, Hashable, Sendable {
    public var main: Int
    public var compound: Int
    public var isolation: Int
    public var overrides: [ExerciseID: Int]

    public init(
        main: Int = 240, compound: Int = 120, isolation: Int = 90,
        overrides: [ExerciseID: Int] = [:]
    ) {
        self.main = main
        self.compound = compound
        self.isolation = isolation
        self.overrides = overrides
    }

    /// Seconds of rest after a set of this exercise.
    public func seconds(for exercise: Exercise) -> Int {
        if let override = overrides[exercise.id] { return override }
        switch exercise.restCategory {
        case .main: return main
        case .compound: return compound
        case .isolation: return isolation
        }
    }
}
