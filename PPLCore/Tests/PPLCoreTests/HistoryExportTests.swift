import Foundation
import Testing
@testable import PPLCore

@Suite("History export (DESIGN 4.10)")
struct HistoryExportTests {
    let utc = TimeZone(identifier: "UTC")!
    /// 2026-12-08 18:05 UTC.
    let date = Date(timeIntervalSince1970: 1_796_753_100)

    private func name(_ id: ExerciseID) -> String { Catalog.exercise(id)?.name ?? id.rawValue }

    private func session(
        _ workout: WorkoutID = .pushA, sets: [LoggedSet], unit: WeightUnit = .lb,
        note: String = "", endedEarly: Bool = false, daysLater: Double = 0
    ) -> ExportedSession {
        ExportedSession(
            date: date.addingTimeInterval(daysLater * 86_400),
            log: SessionLog(workout: workout, exercises: [ExerciseLog(exerciseID: Catalog.bench.id, sets: sets)]),
            unit: unit, note: note, endedEarly: endedEarly)
    }

    private func lines(_ csv: String) -> [String] {
        csv.components(separatedBy: "\r\n").dropLast().map { $0 }
    }

    @Test func emptyHistoryIsJustTheHeaders() {
        #expect(HistoryExport.workoutsCSV([], name: name, timeZone: utc)
            == "Date,Workout,Exercise,Set,Weight,Unit,Reps,Ended early,Note\r\n")
        #expect(HistoryExport.weighInsCSV([], timeZone: utc) == "Date,Weight,Unit\r\n")
    }

    @Test func oneRowPerSetNumberedInOrder() {
        let sets = [LoggedSet(weight: 135, reps: 5), LoggedSet(weight: 135, reps: 5), LoggedSet(weight: 135, reps: 7)]
        let rows = lines(HistoryExport.workoutsCSV([session(sets: sets)], name: name, timeZone: utc))
        #expect(rows.count == 4)
        #expect(rows[1] == "2026-12-08 18:05,Push A,\(Catalog.bench.name),1,135,lb,5,,")
        #expect(rows[3] == "2026-12-08 18:05,Push A,\(Catalog.bench.name),3,135,lb,7,,")
    }

    @Test func workoutsAreOldestFirst() {
        let later = session(.pullA, sets: [LoggedSet(weight: 100, reps: 5)], daysLater: 2)
        let earlier = session(.pushA, sets: [LoggedSet(weight: 90, reps: 5)])
        let rows = lines(HistoryExport.workoutsCSV([later, earlier], name: name, timeZone: utc))
        #expect(rows[1].contains("Push A"))
        #expect(rows[2].contains("Pull A"))
    }

    @Test func unitsStayAsEnteredAndAreNeverConverted() {
        let lb = session(sets: [LoggedSet(weight: 135, reps: 5)])
        let kg = session(sets: [LoggedSet(weight: 61.25, reps: 5)], unit: .kg, daysLater: 1)
        let rows = lines(HistoryExport.workoutsCSV([lb, kg], name: name, timeZone: utc))
        #expect(rows[1].contains(",135,lb,"))
        #expect(rows[2].contains(",61.25,kg,"))
    }

    @Test func notesWithCommasQuotesAndLineBreaksAreQuoted() {
        let note = "Felt \"heavy\", slept badly\nNext time eat first"
        let csv = HistoryExport.workoutsCSV([session(sets: [LoggedSet(weight: 135, reps: 5)], note: note)], name: name, timeZone: utc)
        #expect(csv.hasSuffix(",\"Felt \"\"heavy\"\", slept badly\nNext time eat first\"\r\n"))
    }

    @Test func endedEarlyAndNoteOnEveryRowOfThatWorkout() {
        let sets = [LoggedSet(weight: 135, reps: 5), LoggedSet(weight: 135, reps: 4)]
        let rows = lines(HistoryExport.workoutsCSV([session(sets: sets, note: "Gym closing", endedEarly: true)], name: name, timeZone: utc))
        #expect(rows.dropFirst().allSatisfy { $0.hasSuffix(",yes,Gym closing") })
    }

    @Test func skippedExercisesHaveNoRows() {
        let log = SessionLog(workout: .pushA, exercises: [
            ExerciseLog(exerciseID: Catalog.bench.id, sets: [LoggedSet(weight: 135, reps: 5)]),
            ExerciseLog(exerciseID: Catalog.overheadPress.id, sets: []),
        ])
        let csv = HistoryExport.workoutsCSV([ExportedSession(date: date, log: log, unit: .lb, note: "", endedEarly: false)], name: name, timeZone: utc)
        #expect(lines(csv).count == 2)
    }

    @Test func unknownExerciseUsesTheGivenName() {
        let log = SessionLog(workout: .pullA, exercises: [ExerciseLog(exerciseID: ExerciseID(rawValue: "custom-gone"), sets: [LoggedSet(weight: 20, reps: 10)])])
        let csv = HistoryExport.workoutsCSV([ExportedSession(date: date, log: log, unit: .lb, note: "", endedEarly: false)], name: name, timeZone: utc)
        #expect(lines(csv)[1].contains(",custom-gone,"))
    }

    @Test func numbersHaveNoTrailingZerosAndUseADot() {
        #expect(HistoryExport.number(135) == "135")
        #expect(HistoryExport.number(102.5) == "102.5")
        #expect(HistoryExport.number(61.234) == "61.23")
        #expect(HistoryExport.number(0) == "0")
    }

    @Test func fieldsAreQuotedOnlyWhenNeeded() {
        #expect(HistoryExport.field("Dumbbell curl") == "Dumbbell curl")
        #expect(HistoryExport.field("Curl, incline") == "\"Curl, incline\"")
        #expect(HistoryExport.field("6\" box") == "\"6\"\" box\"")
    }

    @Test func weighInsOldestFirstInTheirOwnUnits() {
        let rows = lines(HistoryExport.weighInsCSV([
            ExportedWeighIn(date: date.addingTimeInterval(86_400), weight: 80.4, unit: .kg),
            ExportedWeighIn(date: date, weight: 178.2, unit: .lb),
        ], timeZone: utc))
        #expect(rows[1] == "2026-12-08 18:05,178.2,lb")
        #expect(rows[2] == "2026-12-09 18:05,80.4,kg")
    }
}
