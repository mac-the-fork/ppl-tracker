import Foundation
import Testing
@testable import PPLCore

@Suite("Recaps (DESIGN 4.11)")
struct RecapTests {
    private let settings = ProgramSettings()
    private let start = Date(timeIntervalSince1970: 1_790_000_000)

    private func day(_ n: Int) -> Date { start.addingTimeInterval(Double(n) * 86_400) }

    private func main(_ id: ExerciseID, _ weight: Double, _ reps: [Int]) -> ExerciseLog {
        ExerciseLog(exerciseID: id, sets: reps.map { LoggedSet(weight: weight, reps: $0) })
    }

    /// `rotations` full rotations, one workout a day. `exercises` supplies the
    /// log for each workout from its rotation (0-based) and workout.
    private func history(
        _ rotations: Int, _ exercises: (Int, WorkoutID) -> [ExerciseLog] = { _, _ in [] }
    ) -> [Recap.Session] {
        (0..<rotations).flatMap { rotation in
            WorkoutID.allCases.enumerated().map { index, workout in
                (day(rotation * 6 + index), SessionLog(workout: workout, exercises: exercises(rotation, workout)))
            }
        }
    }

    private func all(_ sessions: [Recap.Session]) -> [Recap] { Recap.all(sessions: sessions, settings: settings) }

    // MARK: When they happen

    @Test func oneEveryFourRotations() {
        #expect(all([]).isEmpty)
        #expect(all(history(4).dropLast()).isEmpty)
        let recaps = all(history(9))
        #expect(recaps.map(\.number) == [1, 2])
        #expect(recaps.map(\.rotationRange) == [1...4, 5...8])
        #expect(recaps.map(\.workouts) == [24, 24])
        #expect(recaps[1].start == day(24) && recaps[1].end == day(47))
    }

    @Test func slowRotationsJustWait() {
        var sessions = history(4)
        sessions[23].date = day(90)
        let recaps = all(sessions)
        #expect(recaps.count == 1 && recaps[0].end == day(90))
    }

    @Test func progressCountsTowardTheNextOne() {
        #expect(Recap.progress(sessions: []) == RecapProgress(nextNumber: 1, workoutsDone: 0))
        #expect(Recap.progress(sessions: history(4)) == RecapProgress(nextNumber: 2, workoutsDone: 0))
        let partway = Array(history(6).dropLast(4))
        #expect(Recap.progress(sessions: partway) == RecapProgress(nextNumber: 2, workoutsDone: 8))
        #expect(RecapProgress.workoutsNeeded == 24)
    }

    @Test func orderOfSessionsDoesNotMatter() {
        #expect(all(history(8).reversed()) == all(history(8)))
    }

    // MARK: Total

    @Test func totalCountsTwoDumbbells() {
        func total(_ id: ExerciseID) -> Double {
            settings.totalWeight(of: SessionLog(workout: .pullA, exercises: [main(id, 20, [10, 10])]))
        }
        #expect(total(Catalog.bench.id) == 400)
        #expect(total(Catalog.hammerCurl.id) == 800)
        #expect(total(Catalog.dumbbellRow.id) == 800)
        #expect(total(Catalog.calfRaise.id) == 400)
        #expect(total(Catalog.dumbbellCalfRaise.id) == 800)
        #expect(total(Catalog.dumbbellOverheadExtension.id) == 400)
        #expect(total("deleted_variation") == 400)
    }

    @Test func variationsFollowTheSlotTheyVary() {
        var settings = ProgramSettings()
        let curl = CustomExercise(id: "c1", name: "Decline curl", slotKey: "pull.curl", isBodyweight: false)
        let row = CustomExercise(id: "c2", name: "My row", slotKey: "pull.row", isBodyweight: false)
        let plain = CustomExercise(id: "c3", name: "Plain", slotKey: "pull.curl", isBodyweight: true)
        settings.customExercises = [curl, row, plain]
        #expect(settings.loadMultiplier(for: "c1") == 2)
        #expect(settings.loadMultiplier(for: "c2") == 1)
        #expect(settings.loadMultiplier(for: "c3") == 1)
    }

    @Test func barsShowTheLatestSix() {
        let sessions = history(36) { rotation, workout in
            workout == .pushA ? [self.main(Catalog.bench.id, Double(100 + rotation / 4), [5])] : []
        }
        let recaps = all(sessions)
        #expect(recaps[0].totals == [2000])
        #expect(recaps[5].totals.count == 6)
        #expect(recaps[8].totals.count == 6)
        #expect(recaps[8].totals.first == recaps[3].total && recaps[8].totals.last == recaps[8].total)
    }

    // MARK: Since last recap

    private func bench(_ weights: [Double?]) -> [Recap.Session] {
        history(weights.count) { rotation, workout in
            guard workout == .pushA, let weight = weights[rotation] else { return [] }
            return [self.main(Catalog.bench.id, weight, [5, 5, 5, 5, 5])]
        }
    }

    private func benchResult(_ recap: Recap) -> Recap.LiftChange.Result? {
        recap.lifts.first { $0.exerciseID == Catalog.bench.id }?.result
    }

    @Test func comparesLastWorkoutsOfEachRecap() {
        let recaps = all(bench([135, 140, 145, 150, 155, 160, 160, 165]))
        // The first has nothing before it: it compares with the first workout.
        #expect(benchResult(recaps[0]) == .weights(from: 135, to: 150, deloaded: false))
        #expect(benchResult(recaps[1]) == .weights(from: 150, to: 165, deloaded: false))
        #expect(recaps[0].lifts.map(\.exerciseID) == [Catalog.squat.id, Catalog.deadlift.id, Catalog.bench.id, Catalog.overheadPress.id, Catalog.barbellRow.id])
    }

    @Test func deloadsAreExplainedOnlyWhenLower() {
        let lower = all(bench([150, 155, 160, 160, 160, 160, 140, 145]))[1]
        #expect(benchResult(lower) == .weights(from: 160, to: 145, deloaded: true))
        let recovered = all(bench([150, 155, 160, 160, 140, 150, 160, 165]))[1]
        #expect(benchResult(recovered) == .weights(from: 160, to: 165, deloaded: false))
        // Straight after the last recap counts too.
        let atStart = all(bench([150, 155, 160, 160, 140, 145, 150, 155]))[1]
        #expect(benchResult(atStart) == .weights(from: 160, to: 155, deloaded: true))
    }

    @Test func skippedLiftsSaySoAndKeepTheirLastWeight() {
        let recaps = all(bench([135, 140, nil, nil, nil, nil, nil, nil, nil, 145, 150, nil]))
        #expect(benchResult(recaps[0]) == .weights(from: 135, to: 140, deloaded: false))
        #expect(benchResult(recaps[1]) == .skipped)
        #expect(benchResult(recaps[2]) == .weights(from: 140, to: 150, deloaded: false))
    }

    @Test func aDropMidWorkoutUsesTheFirstSet() {
        let sessions = history(4) { _, workout in
            workout == .pushA
                ? [ExerciseLog(exerciseID: Catalog.bench.id, sets: [LoggedSet(weight: 150, reps: 5), LoggedSet(weight: 130, reps: 5)])] : []
        }
        #expect(benchResult(all(sessions)[0]) == .weights(from: 150, to: 150, deloaded: false))
    }

    // MARK: Top set

    private func amraps(_ sets: [(Double, Int)], squat: [(Double, Int)] = []) -> [Recap.Session] {
        history(4) { rotation, workout in
            if workout == .pushA, rotation < sets.count {
                return [self.main(Catalog.bench.id, sets[rotation].0, [5, 5, 5, 5, sets[rotation].1])]
            }
            if workout == .legsA, rotation < squat.count {
                return [self.main(Catalog.squat.id, squat[rotation].0, [5, 5, squat[rotation].1])]
            }
            return []
        }
    }

    @Test func mostRepsPastFiveAmongNewBestsWins() {
        let top = all(amraps([(135, 6), (140, 8), (145, 6), (150, 5)], squat: [(185, 5), (190, 7), (195, 6), (200, 5)]))[0].topSet
        #expect(top?.exerciseID == Catalog.bench.id && top?.weight == 140 && top?.reps == 8)
        #expect(top?.extraReps == 3 && top?.isNewBest == true)
    }

    @Test func anEasySetAfterADeloadDoesNotWin() {
        // 10 reps at 120 is below the 150 × 8 already done.
        let top = all(amraps([(145, 8), (150, 8), (120, 10), (155, 7)]))[0].topSet
        #expect(top?.weight == 150 && top?.reps == 8)
    }

    @Test func tiesGoToTheMoreRecent() {
        let top = all(amraps([(135, 5), (140, 7), (145, 7), (150, 5)]))[0].topSet
        #expect(top?.weight == 145)
    }

    @Test func withoutANewBestItShowsTheMostRepsButDoesNotCallItOne() {
        let top = all(amraps([(150, 10), (120, 8), (125, 7), (130, 6)]))[0].topSet
        #expect(top?.weight == 120 && top?.isNewBest == false)
    }

    @Test func noTopSetWithoutRepsPastFive() {
        #expect(all(amraps([(135, 8), (140, 5), (145, 5), (150, 4)]))[0].topSet == nil) // first time doesn't count
        #expect(all(history(4))[0].topSet == nil)
    }

    @Test func endingALiftEarlyIsNotAFivePlusSet() {
        let sessions = history(4) { rotation, workout in
            guard workout == .pushA else { return [] }
            return [self.main(Catalog.bench.id, 135 + Double(rotation), rotation == 2 ? [5, 12] : [5, 5, 5, 5, 6])]
        }
        #expect(all(sessions)[0].topSet?.reps == 6)
    }

    @Test func deadliftsOnlySetCounts() {
        let sessions = history(4) { rotation, workout in
            workout == .pullA ? [self.main(Catalog.deadlift.id, 200 + Double(rotation) * 10, [rotation == 3 ? 9 : 5])] : []
        }
        let top = all(sessions)[0].topSet
        #expect(top?.exerciseID == Catalog.deadlift.id && top?.weight == 230 && top?.reps == 9)
    }
}
