import Foundation
import Testing
@testable import PPLCore

@Suite("Goal (PROGRAM 15)")
struct GoalTests {
    @Test func pacesPerGoal() {
        #expect(Goal.leanBulk.weeklyPace == 0.0025...0.005)
        #expect(Goal.maintain.weeklyPace.contains(0))
        #expect(Goal.cut.weeklyPace.upperBound < 0)
        let range = Goal.leanBulk.weeklyRange(at: 180)
        #expect(abs(range.lowerBound - 0.45) < 0.0001 && abs(range.upperBound - 0.9) < 0.0001)
        #expect(Goal.cut.weeklyRange(at: 200).lowerBound == -2)
    }

    @Test func settingsWithoutGoalDecodeAsLeanBulk() throws {
        let old = #"{"unit":"kg"}"#
        let settings = try JSONDecoder().decode(ProgramSettings.self, from: Data(old.utf8))
        #expect(settings.goal == .leanBulk)
        #expect(settings.goalSince == nil)
        #expect(settings.unit == .kg)
    }

    @Test func bandStartsWhenGoalWasChosen() {
        let cal = Calendar(identifier: .gregorian)
        let day0 = cal.date(from: DateComponents(year: 2026, month: 8, day: 1, hour: 7))!
        let weighIns = (0..<60).map { WeighIn(date: cal.date(byAdding: .day, value: $0, to: day0)!, weight: 170 + Double($0) * 0.1) }
        let trend = History.bodyTrend(weighIns, calendar: cal)
        // No date: the first weigh-in, as before.
        #expect(History.goalAnchor(trend, since: nil, calendar: cal) == trend.first)
        // Chosen on day 30 in the evening: that morning's weigh-in.
        let chosen = cal.date(byAdding: .hour, value: 12, to: trend[30].date)!
        #expect(History.goalAnchor(trend, since: chosen, calendar: cal) == trend[30])
        // Chosen before any weigh-in (first run): the first one.
        #expect(History.goalAnchor(trend, since: cal.date(byAdding: .day, value: -3, to: day0), calendar: cal) == trend.first)
        // Chosen after the last weigh-in: the latest one.
        #expect(History.goalAnchor(trend, since: cal.date(byAdding: .day, value: 90, to: day0), calendar: cal) == trend.last)
    }
}
