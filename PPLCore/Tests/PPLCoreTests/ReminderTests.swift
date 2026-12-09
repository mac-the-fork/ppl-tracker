import Foundation
import Testing
@testable import PPLCore

@Suite("Reminder (DESIGN 5)")
struct ReminderTests {
    let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Chicago")!
        return c
    }()

    private func date(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour, minute: minute))!
    }

    @Test func includesTodayWhenTheTimeIsStillAhead() {
        let dates = Reminder.fireDates(from: date(10, 9), minutesAfterMidnight: 16 * 60, skipToday: false, calendar: calendar)
        #expect(dates.count == 7)
        #expect(dates.first == date(10, 16))
        #expect(dates.last == date(16, 16))
    }

    @Test func dropsTodayWhenPastTheTime() {
        let dates = Reminder.fireDates(from: date(10, 17), minutesAfterMidnight: 16 * 60, skipToday: false, calendar: calendar)
        #expect(dates.count == 6)
        #expect(dates.first == date(11, 16))
    }

    @Test func dropsTodayWhenAlreadyLiftedOrResting() {
        let dates = Reminder.fireDates(from: date(10, 9), minutesAfterMidnight: 16 * 60 + 30, skipToday: true, calendar: calendar)
        #expect(dates.first == date(11, 16, 30))
    }

    @Test func messageNamesWorkoutAndMainLift() {
        let state = ProgramState(next: .pullA, lifts: [Catalog.deadlift.id: LiftState(workingWeight: 235)])
        #expect(Reminder.message(for: state.nextPlan()) == "Pull A today: deadlift 235 lb")
        #expect(Reminder.message(for: ProgramState(next: .pushA).nextPlan()) == "Push A today: bench press")
    }
}
