public struct WarmupSet: Hashable, Sendable {
    public let weight: Double
    public let reps: Int
}

/// Warm-up ramps for main lifts (PROGRAM 8), modelled on the post's example:
/// 200 lb → bar × 10, 95 × 10, 135 × 5, 185 × 3.
public enum Warmup {
    public static let barWeight: Double = 45
    /// Deadlifts start from the bar loaded with 45s, which sets the pull height.
    public static let deadliftStart: Double = 135

    public static func ramp(for exercise: Exercise, workingWeight: Double, unit: WeightUnit = .lb) -> [WarmupSet] {
        guard exercise.kind == .main else { return [] }

        let first =
            exercise.id == Catalog.deadlift.id
            ? WarmupSet(weight: unit.deadliftStart, reps: 5)
            : WarmupSet(weight: unit.bar, reps: 10)

        let ramp: [(fraction: Double, reps: Int)] = [(0.475, 10), (0.675, 5), (0.925, 3)]
        var sets = [first]
        for step in ramp {
            let weight = unit.roundToStep(workingWeight * step.fraction)
            if weight > sets.last!.weight { sets.append(WarmupSet(weight: weight, reps: step.reps)) }
        }
        return sets.filter { $0.weight < workingWeight }
    }

}

public enum Metrics {
    /// Epley estimate of a one-rep max from an AMRAP set (DESIGN 4.9).
    public static func estimatedMax(weight: Double, reps: Int) -> Double {
        guard reps > 0 else { return 0 }
        return weight * (1 + Double(reps) / 30)
    }

    /// Starting-weight flow (PROGRAM 9): back off one step (5 lb / 2.5 kg) from
    /// where the bar slowed, never below the empty bar.
    public static func startingWeight(barSlowedAt weight: Double, unit: WeightUnit = .lb) -> Double {
        max(unit.bar, weight - unit.step)
    }

    /// True when 3 of the last 6 workouts ended early (PROGRAM 11). Pass
    /// most-recent-last; `true` means that workout ended early.
    public static func endsEarlyOften(_ recentEndedEarly: [Bool]) -> Bool {
        recentEndedEarly.suffix(6).filter { $0 }.count >= 3
    }
}
