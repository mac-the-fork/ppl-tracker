import Foundation

/// One session's result for a lift, for charts (DESIGN 4.9).
public struct LiftPoint: Hashable, Sendable {
    public let date: Date
    /// The working weight lifted (lowest logged weight that session).
    public let weight: Double
    /// Reps on the last logged set: the AMRAP set for main lifts.
    public let reps: Int
    /// Every set logged that session, in order.
    public let sets: [LoggedSet]
    public let estimatedMax: Double
    /// Beat the previous best reps at this same weight.
    public let isRepBest: Bool
    /// Weight dropped at least 5% from the previous session.
    public let isDeload: Bool
}

public struct WeighIn: Hashable, Sendable {
    public let date: Date
    /// In the app's current unit.
    public let weight: Double

    public init(date: Date, weight: Double) {
        self.date = date
        self.weight = weight
    }
}

public struct TrendPoint: Hashable, Sendable {
    public let date: Date
    public let weight: Double
    /// Average of weigh-ins over the 7 days ending on this date.
    public let average: Double
}

public enum History {
    /// Every session that included this exercise, oldest first.
    public static func liftPoints(
        _ id: ExerciseID, sessions: [(date: Date, log: SessionLog)]
    ) -> [LiftPoint] {
        var points: [LiftPoint] = []
        var bestAtWeight: [Double: Int] = [:]
        for session in sessions.sorted(by: { $0.date < $1.date }) {
            guard let log = session.log.exercises.first(where: { $0.exerciseID == id }),
                let last = log.sets.last
            else { continue }
            let weight = log.sets.map(\.weight).min()!
            let previousBest = bestAtWeight[weight]
            let isDeload = points.last.map { weight < $0.weight * 0.95 } ?? false
            points.append(
                LiftPoint(
                    date: session.date, weight: weight, reps: last.reps, sets: log.sets,
                    estimatedMax: Metrics.estimatedMax(weight: weight, reps: last.reps),
                    isRepBest: previousBest.map { last.reps > $0 } ?? false,
                    isDeload: isDeload))
            bestAtWeight[weight] = max(previousBest ?? 0, last.reps)
        }
        return points
    }

    /// One point per day (the latest weigh-in that day) with a trailing
    /// 7-day average, oldest first.
    public static func bodyTrend(_ weighIns: [WeighIn], calendar: Calendar = .current) -> [TrendPoint] {
        var latestPerDay: [Date: WeighIn] = [:]
        for weighIn in weighIns {
            let day = calendar.startOfDay(for: weighIn.date)
            if let existing = latestPerDay[day], existing.date > weighIn.date { continue }
            latestPerDay[day] = weighIn
        }
        let daily = latestPerDay.values.sorted { $0.date < $1.date }
        return daily.map { point in
            let end = calendar.startOfDay(for: point.date)
            let start = calendar.date(byAdding: .day, value: -6, to: end)!
            let window = daily.filter {
                let day = calendar.startOfDay(for: $0.date)
                return day >= start && day <= end
            }
            let average = window.map(\.weight).reduce(0, +) / Double(window.count)
            return TrendPoint(date: point.date, weight: point.weight, average: average)
        }
    }

    /// Fewest weigh-ins, and days they must cover, before a trend is shown.
    /// Less than this and daily swings can hide or reverse a real trend.
    public static let trendMinimumWeighIns = 12
    public static let trendMinimumDays = 21

    /// Weight change per week: a straight line fitted to the daily weigh-ins
    /// of the 4 weeks up to the latest one (DESIGN 4.9). Comparing two weeks is
    /// too noisy: a lean bulk on pace would often look like a loss. Starts no
    /// earlier than `since`, the day the goal was chosen, so a new goal isn't
    /// judged on the old one. Nil without enough data.
    public static func weeklyTrend(_ trend: [TrendPoint], since: Date? = nil, calendar: Calendar = .current) -> Double? {
        guard let latest = trend.last else { return nil }
        let end = calendar.startOfDay(for: latest.date)
        var start = calendar.date(byAdding: .day, value: -27, to: end)!
        if let since { start = max(start, calendar.startOfDay(for: since)) }

        // Whole days, so a daylight saving change doesn't bend the line.
        let points = trend.compactMap { point -> (day: Double, weight: Double)? in
            let day = calendar.startOfDay(for: point.date)
            guard day >= start else { return nil }
            return (Double(calendar.dateComponents([.day], from: start, to: day).day!), point.weight)
        }
        guard points.count >= trendMinimumWeighIns,
            points.last!.day - points.first!.day + 1 >= Double(trendMinimumDays)
        else { return nil }

        let meanDay = points.map(\.day).reduce(0, +) / Double(points.count)
        let meanWeight = points.map(\.weight).reduce(0, +) / Double(points.count)
        let covariance = points.reduce(0) { $0 + ($1.day - meanDay) * ($1.weight - meanWeight) }
        let variance = points.reduce(0) { $0 + ($1.day - meanDay) * ($1.day - meanDay) }
        return covariance / variance * 7
    }

    /// Where the goal's target band starts (PROGRAM 15): the last point on or
    /// before the day the goal was chosen, else the first point.
    public static func goalAnchor(_ trend: [TrendPoint], since: Date?, calendar: Calendar = .current) -> TrendPoint? {
        guard let since else { return trend.first }
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: since))!
        return trend.last(where: { $0.date < endOfDay }) ?? trend.first
    }
}

extension History {
    /// How many workouts of this type in a row (most recent last, including
    /// `current`) logged `current` in the slot `slotKey`. Workouts where the
    /// slot wasn't logged are skipped rather than breaking the streak.
    /// Drives "You've done decline curls the last 3 times" (PROGRAM 13).
    public static func swapStreak(
        of current: ExerciseID, slotKey: String, workout: WorkoutID,
        previous sessions: [(date: Date, log: SessionLog)], settings: ProgramSettings
    ) -> Int {
        guard let slot = Catalog.template(workout, settings: settings).slots.first(where: { $0.key == slotKey })
        else { return 0 }
        let optionIDs = Set(slot.options.map(\.id))
        var streak = 1
        for session in sessions.sorted(by: { $0.date > $1.date }) where session.log.workout == workout {
            guard let logged = session.log.exercises.first(where: { optionIDs.contains($0.exerciseID) && !$0.sets.isEmpty })
            else { continue }
            guard logged.exerciseID == current else { break }
            streak += 1
        }
        return streak
    }
}
