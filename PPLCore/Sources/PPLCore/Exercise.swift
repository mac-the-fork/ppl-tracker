/// Stable identifier for an exercise. History and progression state key off
/// this, so IDs must never be renamed.
public struct ExerciseID: Hashable, Codable, Sendable, RawRepresentable,
    ExpressibleByStringLiteral, CustomStringConvertible
{
    public let rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
    public init(stringLiteral value: String) { self.rawValue = value }
    public var description: String { rawValue }
}

public enum ExerciseKind: String, Codable, Sendable {
    /// The heavy barbell lift that opens each day (PROGRAM 3).
    case main
    /// Everything after the main lift (PROGRAM 5).
    case accessory
}

public enum Equipment: String, Codable, Sendable {
    case barbell, dumbbell, cable, machine, bodyweight
}

/// Drives the default rest time (PROGRAM 10).
public enum RestCategory: String, Codable, Sendable, CaseIterable {
    case main, compound, isolation
}

public struct Exercise: Codable, Hashable, Sendable, Identifiable {
    public let id: ExerciseID
    public let name: String
    public let kind: ExerciseKind
    public let equipment: Equipment
    /// Pounds added on success (main lifts) or at the top of the range (accessories).
    public let increment: Double
    public let restCategory: RestCategory

    public init(
        id: ExerciseID, name: String, kind: ExerciseKind, equipment: Equipment,
        increment: Double, restCategory: RestCategory
    ) {
        self.id = id
        self.name = name
        self.kind = kind
        self.equipment = equipment
        self.increment = increment
        self.restCategory = restCategory
    }

    /// Bodyweight exercises track *added* weight, which can be zero.
    public var isBodyweight: Bool { equipment == .bodyweight }
}

public enum RepTarget: Hashable, Sendable {
    case exactly(Int)
    case range(ClosedRange<Int>)

    public var minimum: Int {
        switch self {
        case .exactly(let n): n
        case .range(let r): r.lowerBound
        }
    }

    public var maximum: Int {
        switch self {
        case .exactly(let n): n
        case .range(let r): r.upperBound
        }
    }
}

public struct SetPrescription: Hashable, Sendable {
    public let reps: RepTarget
    /// "5+": as many clean reps as possible, at least `reps.minimum`.
    public let isAMRAP: Bool

    public init(reps: RepTarget, isAMRAP: Bool = false) {
        self.reps = reps
        self.isAMRAP = isAMRAP
    }
}
