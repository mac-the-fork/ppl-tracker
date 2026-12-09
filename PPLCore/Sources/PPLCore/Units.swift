import Foundation

/// Pounds or kilograms (PROGRAM 14). Working weights are kept in the chosen
/// unit and converted to its plate grid on a switch. Saved workouts and
/// weigh-ins keep the unit they were entered in and are converted only when
/// shown, so switching back and forth never changes them. Values follow the post, which gives
/// both: +5 lb / +2.5 kg per session, +10 lb / +5 kg for deadlifts.
public enum WeightUnit: String, Codable, CaseIterable, Sendable {
    case lb, kg

    /// Exact: 1 lb is defined as 0.45359237 kg.
    public static let poundsPerKilogram = 1 / 0.45359237

    public var symbol: String { rawValue }

    /// Empty barbell.
    public var bar: Double { self == .lb ? 45 : 20 }

    /// First deadlift warm-up: the bar with standard plates.
    public var deadliftStart: Double { self == .lb ? 135 : 60 }

    /// Rounding step for deloads, warm-ups and converted working weights.
    public var step: Double { self == .lb ? 5 : 2.5 }

    /// How much an exercise goes up (or down) per change in this unit.
    /// Built-in increments are written in pounds: 10 (deadlift) or 5.
    public func increment(for exercise: Exercise) -> Double {
        switch self {
        case .lb: exercise.increment
        case .kg: exercise.increment >= 10 ? 5 : 2.5
        }
    }

    public func roundToStep(_ weight: Double) -> Double {
        (weight / step).rounded() * step
    }

    /// Converts a weight from this unit to another, unrounded.
    public func convert(_ weight: Double, to other: WeightUnit) -> Double {
        guard self != other else { return weight }
        return self == .lb ? weight / Self.poundsPerKilogram : weight * Self.poundsPerKilogram
    }
}

extension ProgramState {
    /// Working weights converted to another unit, rounded to its step so
    /// progression stays on the plate grid. Bodyweight added weight can be 0.
    public func converted(from old: WeightUnit, to new: WeightUnit) -> ProgramState {
        guard old != new else { return self }
        var copy = self
        copy.lifts = lifts.mapValues { lift in
            var converted = lift
            converted.workingWeight = new.roundToStep(old.convert(lift.workingWeight, to: new))
            return converted
        }
        return copy
    }
}

extension SessionLog {
    /// Logged sets converted to another unit, unrounded: for showing history
    /// saved in one unit while the app is set to the other.
    public func converted(from old: WeightUnit, to new: WeightUnit) -> SessionLog {
        guard old != new else { return self }
        var copy = self
        copy.exercises = exercises.map { log in
            var converted = log
            converted.sets = log.sets.map { set in
                LoggedSet(weight: old.convert(set.weight, to: new), reps: set.reps)
            }
            return converted
        }
        return copy
    }
}
