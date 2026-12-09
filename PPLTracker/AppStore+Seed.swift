#if DEBUG
import Foundation
import SwiftData
import PPLCore

/// Sample data for simulator testing.
extension AppStore {
    /// Sample weights for simulator testing. Launch with `-seedDemo`.
    func seedDemo() {
        updateState { $0 = ProgramState(next: .pullA, lifts: [
            Catalog.deadlift.id: LiftState(workingWeight: 235, lastChange: .up),
            Catalog.barbellRow.id: LiftState(workingWeight: 145),
            Catalog.bench.id: LiftState(workingWeight: 165, strikes: 1),
            Catalog.overheadPress.id: LiftState(workingWeight: 95),
            Catalog.squat.id: LiftState(workingWeight: 205),
            Catalog.latPulldown.id: LiftState(workingWeight: 120, lastReps: [12, 11, 10]),
            Catalog.seatedCableRow.id: LiftState(workingWeight: 115, lastChange: .up),
            Catalog.facePull.id: LiftState(workingWeight: 40, lastReps: [20, 19, 18, 18, 17]),
            Catalog.hammerCurl.id: LiftState(workingWeight: 30, lastReps: [10, 9, 9, 9]),
        ]) }
    }

    /// Replaces all history with 12 weeks of simulated training (5 days a
    /// week, run through the real engine) and daily weigh-ins. Launch with
    /// `-seedHistory`. Bench stalls at 170 to show misses and a deload.
    func seedHistory() {
        try? context.delete(model: SessionRecord.self)
        try? context.delete(model: BodyweightEntry.self)
        discardSavedWorkout()

        var seed: UInt64 = 42
        func random(_ range: ClosedRange<Int>) -> Int {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return range.lowerBound + Int((seed >> 33) % UInt64(range.count))
        }

        let starts: [ExerciseID: Double] = [
            Catalog.squat.id: 135, Catalog.deadlift.id: 185, Catalog.bench.id: 135,
            Catalog.overheadPress.id: 85, Catalog.barbellRow.id: 115,
        ]
        var program = ProgramState(lifts: starts.mapValues { LiftState(workingWeight: $0) })
        let today = Calendar.current.startOfDay(for: .now)

        for dayOffset in stride(from: -84, through: -1, by: 1) {
            let date = Calendar.current.date(byAdding: .day, value: dayOffset, to: today)!
            let weekday = (dayOffset + 84) % 7

            let bodyweight = 169.5 + Double(dayOffset + 84) * 0.045 + Double(random(-8...8)) / 10
            context.insert(BodyweightEntry(date: date.addingTimeInterval(7 * 3600), weight: (bodyweight * 10).rounded() / 10, unit: .lb))

            guard weekday != 3 && weekday != 6 else { continue }
            var plan = program.nextPlan(settings: settings)
            // The last two Pull A's swap in incline curls, so the next Pull A
            // shows the "make it your usual?" suggestion (PROGRAM 13).
            if plan.workout == .pullA && dayOffset > -20,
                let index = plan.exercises.firstIndex(where: { $0.slot.key == "pull.curl" })
            {
                plan = plan.applying([index: Catalog.inclineDumbbellCurl.id], state: program)
            }
            let exercises = plan.exercises.map { planned -> ExerciseLog in
                let weight = planned.sets.first?.weight ?? WorkoutSession.fallbackWeight(planned.exercise)
                let reps = planned.sets.enumerated().map { index, set -> Int in
                    if planned.exercise.kind == .main {
                        if planned.exercise.id == Catalog.bench.id && weight >= 170 && weight < 175 { return set.prescription.isAMRAP ? 4 : 5 }
                        return set.prescription.isAMRAP ? 5 + random(0...3) : 5
                    }
                    return min(planned.slot.repRange.upperBound, set.prefillReps + random(0...2))
                }
                return ExerciseLog(exerciseID: planned.exercise.id, sets: reps.map { LoggedSet(weight: weight, reps: $0) })
            }
            let log = SessionLog(workout: plan.workout, exercises: exercises)
            program = program.completing(log, settings: settings).state
            context.insert(SessionRecord(date: date.addingTimeInterval(18 * 3600), log: log, unit: .lb, note: "", endedEarly: false))
        }
        updateState { $0 = program }
    }
}
#endif
