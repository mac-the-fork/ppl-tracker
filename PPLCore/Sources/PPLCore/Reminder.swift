import Foundation

/// The afternoon workout reminder (DESIGN 5).
public enum Reminder {
    /// When to fire over the next `days` days at the given time of day.
    /// Today is left out if its time has passed or `skipToday` is set
    /// (already lifted, a workout in progress, or a rest day).
    public static func fireDates(
        from now: Date, minutesAfterMidnight: Int, days: Int = 7, skipToday: Bool,
        calendar: Calendar = .current
    ) -> [Date] {
        let today = calendar.startOfDay(for: now)
        return (0..<days).compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: offset, to: today),
                let fire = calendar.date(
                    bySettingHour: minutesAfterMidnight / 60, minute: minutesAfterMidnight % 60, second: 0, of: day)
            else { return nil }
            if offset == 0 && (skipToday || fire <= now) { return nil }
            return fire
        }
    }

    /// e.g. "Pull A today: deadlift 235 lb".
    public static func message(for plan: WorkoutPlan, unit: WeightUnit = .lb) -> String {
        let workout = plan.workout.rawValue
        guard let main = plan.mainLift else { return "\(workout) today" }
        let lift = main.exercise.name.lowercased()
        guard let weight = main.sets.first?.weight else { return "\(workout) today: \(lift)" }
        let number = weight.formatted(.number.precision(.fractionLength(0...1)))
        return "\(workout) today: \(lift) \(number) \(unit.symbol)"
    }
}
