import Foundation
import Testing
@testable import PPLCore

@Suite("History (DESIGN 4.9)")
struct HistoryTests {
    let calendar = Calendar(identifier: .gregorian)
    let start = Date(timeIntervalSince1970: 1_790_000_000)

    private func day(_ n: Int) -> Date { start.addingTimeInterval(Double(n) * 86_400) }

    private func bench(_ weight: Double, _ amrap: Int, on dayNumber: Int) -> (date: Date, log: SessionLog) {
        let sets = [5, 5, 5, 5, amrap].map { LoggedSet(weight: weight, reps: $0) }
        return (day(dayNumber), SessionLog(workout: .pushA, exercises: [ExerciseLog(exerciseID: Catalog.bench.id, sets: sets)]))
    }

    @Test func pointsAreChronologicalWithEstimatedMax() {
        let points = History.liftPoints(Catalog.bench.id, sessions: [bench(170, 6, on: 7), bench(165, 8, on: 0)])
        #expect(points.map(\.weight) == [165, 170])
        #expect(points[0].estimatedMax == Metrics.estimatedMax(weight: 165, reps: 8))
    }

    @Test func pointsKeepEverySetInOrder() {
        let points = History.liftPoints(Catalog.bench.id, sessions: [bench(165, 8, on: 0)])
        #expect(points[0].sets.map(\.reps) == [5, 5, 5, 5, 8])
        #expect(points[0].sets.allSatisfy { $0.weight == 165 })
    }

    @Test func repBestOnlyWhenBeatingTheSameWeight() {
        let points = History.liftPoints(Catalog.bench.id, sessions: [
            bench(165, 6, on: 0), bench(165, 7, on: 7), bench(165, 7, on: 14), bench(170, 9, on: 21),
        ])
        #expect(points.map(\.isRepBest) == [false, true, false, false])
    }

    @Test func deloadFlaggedOnABigDrop() {
        let points = History.liftPoints(Catalog.bench.id, sessions: [bench(165, 4, on: 0), bench(145, 8, on: 7), bench(150, 6, on: 14)])
        #expect(points.map(\.isDeload) == [false, true, false])
    }

    @Test func sessionsWithoutTheLiftAreIgnored() {
        let other = (day(3), SessionLog(workout: .legsA, exercises: []))
        #expect(History.liftPoints(Catalog.bench.id, sessions: [other, bench(165, 6, on: 0)]).count == 1)
    }

    @Test func bodyTrendKeepsLatestPerDayAndAveragesSevenDays() {
        var weighIns = (0..<10).map { WeighIn(date: day($0), weight: 170 + Double($0)) }
        weighIns.append(WeighIn(date: day(9).addingTimeInterval(-3600), weight: 999)) // earlier same day: ignored
        let trend = History.bodyTrend(weighIns, calendar: calendar)
        #expect(trend.count == 10)
        #expect(trend.last?.weight == 179)
        // Days 3...9 → 173...179, average 176
        #expect(trend.last?.average == 176)
        #expect(trend.first?.average == 170)
    }

    private func weekly(_ weighIns: [WeighIn], since: Date? = nil) -> Double? {
        History.weeklyTrend(History.bodyTrend(weighIns, calendar: calendar), since: since, calendar: calendar)
    }

    private func close(_ value: Double?, _ expected: Double) -> Bool {
        value.map { abs($0 - expected) < 0.0001 } ?? false
    }

    @Test func weeklyTrendFitsTheLastFourWeeks() {
        // Two flat months, then 4 weeks at +0.1 a day: only the 4 weeks count.
        let weighIns = (0..<88).map { WeighIn(date: day($0), weight: $0 < 60 ? 170 : 170 + 0.1 * Double($0 - 60)) }
        #expect(close(weekly(weighIns), 0.7))
        let losing = (0..<28).map { WeighIn(date: day($0), weight: 190 - 0.2 * Double($0)) }
        #expect(close(weekly(losing), -1.4))
    }

    @Test func weeklyTrendNeedsEnoughWeighIns() {
        let daily = (0..<40).map { WeighIn(date: day($0), weight: 170 + 0.1 * Double($0)) }
        #expect(weekly([]) == nil)
        #expect(weekly(Array(daily.prefix(20))) == nil) // 20 days
        #expect(close(weekly(Array(daily.prefix(21))), 0.7)) // 21 days
        // Every other day for 4 weeks is enough; every third day isn't.
        #expect(close(weekly(daily.prefix(28).enumerated().filter { $0.offset % 2 == 0 }.map(\.element)), 0.7))
        #expect(weekly(daily.prefix(28).enumerated().filter { $0.offset % 3 == 0 }.map(\.element)) == nil)
    }

    @Test func weeklyTrendStartsOverWithANewGoal() {
        // 30 days gaining, then 25 days losing on a cut chosen on day 30.
        let weighIns = (0..<55).map { WeighIn(date: day($0), weight: $0 < 30 ? 170 + 0.1 * Double($0) : 173 - 0.1 * Double($0 - 30)) }
        #expect(close(weekly(weighIns, since: day(30)), -0.7))
        #expect(weekly(Array(weighIns.prefix(45)), since: day(30)) == nil) // 15 days in
    }

    @Test func oneOddWeighInBarelyMovesTheTrend() {
        var weighIns = (0..<28).map { WeighIn(date: day($0), weight: 170 + 0.1 * Double($0)) }
        weighIns[27] = WeighIn(date: day(27), weight: weighIns[27].weight - 3)
        #expect(weekly(weighIns)! > 0)
    }
}
