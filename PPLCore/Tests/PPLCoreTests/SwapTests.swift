import Foundation
import Testing
@testable import PPLCore

@Suite("Swaps, variations and abs (PROGRAM 13)")
struct SwapTests {
    private func log(_ exercise: Exercise, _ weight: Double, _ reps: [Int]) -> ExerciseLog {
        ExerciseLog(exerciseID: exercise.id, sets: reps.map { LoggedSet(weight: weight, reps: $0) })
    }

    @Test func slotKeysAreUniquePerWorkoutAndExerciseIDsAreUnique() {
        for id in WorkoutID.allCases {
            let keys = Catalog.template(id).slots.map(\.key)
            #expect(Set(keys).count == keys.count)
            #expect(!keys.contains(""))
        }
        let ids = Catalog.allExercises.map(\.id)
        #expect(Set(ids).count == ids.count)
    }

    @Test func mainLiftsHaveNoAlternatives() {
        for id in WorkoutID.allCases {
            let main = Catalog.template(id).slots[0]
            #expect(main.options.count == 1 && !main.isSwappable)
        }
    }

    @Test func absOnDeadliftAndSquatDaysOnlyAndCanBeTurnedOff() {
        let on = ProgramSettings()
        #expect(Catalog.template(.pullA, settings: on).slots.last?.exercise == Catalog.declineCrunch)
        #expect(Catalog.template(.legsA, settings: on).slots.last?.exercise == Catalog.declineCrunch)
        #expect(Catalog.template(.legsB, settings: on).slots.last?.exercise == Catalog.declineCrunch)
        #expect(!Catalog.template(.pullB, settings: on).slots.contains { $0.key == "abs" })
        #expect(!Catalog.template(.pushA, settings: on).slots.contains { $0.key == "abs" })
        let off = ProgramSettings(abWork: false)
        #expect(!Catalog.template(.pullA, settings: off).slots.contains { $0.key == "abs" })
    }

    @Test func slotChoiceBecomesTheDefault() {
        let settings = ProgramSettings(slotChoices: ["pull.curl": Catalog.inclineDumbbellCurl.id])
        let slot = Catalog.template(.pullA, settings: settings).slots.first { $0.key == "pull.curl" }!
        #expect(slot.exercise == Catalog.inclineDumbbellCurl)
        #expect(slot.defaultExercise == Catalog.dumbbellCurl)
    }

    @Test func olderVerticalPullSettingStillApplies() {
        let slot = Catalog.template(.pullA, settings: ProgramSettings(verticalPull: .chinUp)).slots[1]
        #expect(slot.exercise == Catalog.chinUp)
    }

    @Test func variationsResolveAndBorrowTheSlotsRules() {
        let decline = CustomExercise(name: "Decline curl", slotKey: "pull.curl", isBodyweight: false)
        let settings = ProgramSettings(slotChoices: ["pull.curl": decline.id], customExercises: [decline])
        let slot = Catalog.template(.pullA, settings: settings).slots.first { $0.key == "pull.curl" }!
        #expect(slot.exercise.name == "Decline curl")
        #expect(slot.exercise.restCategory == Catalog.dumbbellCurl.restCategory)
        #expect(slot.repRange == 8...12)
        #expect(settings.exercise(decline.id)?.name == "Decline curl")
    }

    @Test func swappedExerciseProgressesOnItsOwn() {
        let state = ProgramState(next: .pullA, lifts: [
            Catalog.dumbbellCurl.id: LiftState(workingWeight: 25),
            Catalog.inclineDumbbellCurl.id: LiftState(workingWeight: 20),
        ])
        let session = SessionLog(workout: .pullA, exercises: [log(Catalog.inclineDumbbellCurl, 20, [12, 12, 12, 12])])
        let result = state.completing(session)
        #expect(result.outcomes[Catalog.inclineDumbbellCurl.id] == .increased(from: 20, to: 25))
        #expect(result.state.lifts[Catalog.dumbbellCurl.id]?.workingWeight == 25)
        #expect(result.outcomes[Catalog.dumbbellCurl.id] == nil)
    }

    @Test func variationLoggedTodayOnlyProgresses() {
        let decline = CustomExercise(name: "Decline curl", slotKey: "pull.curl", isBodyweight: false)
        let settings = ProgramSettings(customExercises: [decline])
        let exercise = settings.exercise(decline.id)!
        let result = ProgramState().completing(
            SessionLog(workout: .pullA, exercises: [log(exercise, 30, [12, 12, 12, 12])]), settings: settings)
        #expect(result.state.lifts[decline.id]?.workingWeight == 35)
    }

    @Test func planApplyingSwapsUsesTheSwappedExercisesWeight() {
        let state = ProgramState(lifts: [Catalog.dumbbellRow.id: LiftState(workingWeight: 70, lastReps: [10, 9, 9])])
        let plan = state.plan(.pullA)
        let rowIndex = plan.exercises.firstIndex { $0.slot.key == "pull.row" }!
        let swapped = plan.applying([rowIndex: Catalog.dumbbellRow.id], state: state)
        #expect(swapped.exercises[rowIndex].exercise == Catalog.dumbbellRow)
        #expect(swapped.exercises[rowIndex].sets.map(\.prefillReps) == [10, 9, 9])
        #expect(swapped.steps() == plan.steps())
        // A swap to something that isn't an option for that slot is ignored.
        #expect(plan.applying([rowIndex: Catalog.squat.id], state: state) == plan)
    }

    @Test func settingsSavedBeforeThisReleaseStillDecode() throws {
        let old = #"{"verticalPull":"pullUp","rest":{"main":180,"compound":120,"isolation":90,"overrides":[]}}"#
        let settings = try JSONDecoder().decode(ProgramSettings.self, from: Data(old.utf8))
        #expect(settings.verticalPull == .pullUp)
        #expect(settings.rest.main == 180)
        #expect(settings.abWork)
        #expect(settings.slotChoices.isEmpty && settings.customExercises.isEmpty)
    }

    @Test func settingsRoundTrip() throws {
        let decline = CustomExercise(name: "Decline curl", slotKey: "pull.curl", isBodyweight: false)
        let settings = ProgramSettings(
            slotChoices: ["pull.row": Catalog.dumbbellRow.id], customExercises: [decline],
            abWork: false, exerciseNotes: [Catalog.bench.id: "Grip on the rings"])
        let data = try JSONEncoder().encode(settings)
        #expect(try JSONDecoder().decode(ProgramSettings.self, from: data) == settings)
    }

    @Test func snapshotSwapsRoundTripAndOldSnapshotsDecode() throws {
        let snapshot = WorkoutSnapshot(
            workout: .pullA, startedAt: .now, stepIndex: 0, logs: [], swaps: [2: Catalog.dumbbellRow.id])
        let data = try JSONEncoder().encode(snapshot)
        #expect(try JSONDecoder().decode(WorkoutSnapshot.self, from: data).swaps == [2: Catalog.dumbbellRow.id])

        var old = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        old.removeValue(forKey: "swaps")
        let decoded = try JSONDecoder().decode(WorkoutSnapshot.self, from: JSONSerialization.data(withJSONObject: old))
        #expect(decoded.swaps == nil)
    }
}

@Suite("Swap streak (PROGRAM 13)")
struct SwapStreakTests {
    private func session(_ day: Int, _ workout: WorkoutID, _ exercise: Exercise?) -> (date: Date, log: SessionLog) {
        let logs = exercise.map { [ExerciseLog(exerciseID: $0.id, sets: [LoggedSet(weight: 30, reps: 10)])] } ?? []
        return (Date(timeIntervalSince1970: Double(day) * 86_400), SessionLog(workout: workout, exercises: logs))
    }

    @Test func countsConsecutiveSameSwapsForThatWorkout() {
        let history = [
            session(1, .pullA, Catalog.dumbbellCurl),
            session(2, .pullA, Catalog.inclineDumbbellCurl),
            session(3, .pushA, nil),
            session(4, .pullA, Catalog.inclineDumbbellCurl),
        ]
        let streak = History.swapStreak(
            of: Catalog.inclineDumbbellCurl.id, slotKey: "pull.curl", workout: .pullA,
            previous: history, settings: ProgramSettings())
        #expect(streak == 3)
    }

    @Test func aDifferentChoiceBreaksTheStreakButSkippingDoesNot() {
        let history = [
            session(1, .pullA, Catalog.cableCurl),
            session(2, .pullA, nil),
            session(3, .pullA, Catalog.inclineDumbbellCurl),
        ]
        #expect(History.swapStreak(of: Catalog.inclineDumbbellCurl.id, slotKey: "pull.curl", workout: .pullA,
                                   previous: history, settings: ProgramSettings()) == 2)
        #expect(History.swapStreak(of: Catalog.ezBarCurl.id, slotKey: "pull.curl", workout: .pullA,
                                   previous: history, settings: ProgramSettings()) == 1)
    }

    @Test func arnoldPressIsABuiltInOptionForTheSecondaryPress() {
        let slot = Catalog.template(.pushA).slots.first { $0.key == "push.secondaryA" }!
        #expect(slot.options.contains(Catalog.arnoldPress))
        #expect(slot.isSwappable)
    }
}

@Suite("Units and mid-exercise drops (PROGRAM 5, 14)")
struct UnitsAndDropTests {
    private func log(_ exercise: Exercise, _ sets: [(Double, Int)], counted: Bool = true) -> ExerciseLog {
        ExerciseLog(exerciseID: exercise.id, sets: sets.map { LoggedSet(weight: $0.0, reps: $0.1) }, missCounted: counted)
    }

    @Test func kgIncrementsFollowThePost() {
        let kg = ProgramSettings(unit: .kg)
        let state = ProgramState(lifts: [Catalog.bench.id: LiftState(workingWeight: 80), Catalog.deadlift.id: LiftState(workingWeight: 120)])
        let bench = state.completing(SessionLog(workout: .pushA, exercises: [log(Catalog.bench, Array(repeating: (80, 5), count: 5))]), settings: kg)
        #expect(bench.state.lifts[Catalog.bench.id]?.workingWeight == 82.5)
        let dead = state.completing(SessionLog(workout: .pullA, exercises: [log(Catalog.deadlift, [(120, 6)])]), settings: kg)
        #expect(dead.state.lifts[Catalog.deadlift.id]?.workingWeight == 125)
        #expect(ProgramState.deloadWeight(100, unit: .kg) == 90)
        #expect(ProgramState.deloadWeight(83, unit: .kg) == 72.5)
    }

    @Test func kgWarmupsAndStartingWeight() {
        #expect(Warmup.ramp(for: Catalog.bench, workingWeight: 80, unit: .kg).map(\.weight) == [20, 37.5, 55, 75])
        #expect(Warmup.ramp(for: Catalog.deadlift, workingWeight: 100, unit: .kg).first?.weight == 60)
        #expect(Metrics.startingWeight(barSlowedAt: 60, unit: .kg) == 57.5)
        #expect(Metrics.startingWeight(barSlowedAt: 20, unit: .kg) == 20)
    }

    @Test func accessoryDropStartsNextTimeAtTheLowerWeight() {
        let state = ProgramState(lifts: [Catalog.lateralRaiseB.id: LiftState(workingWeight: 25)])
        let entry = log(Catalog.lateralRaiseB, [(25, 16), (20, 17), (20, 15)])
        #expect(ProgramState.droppedMidExercise(entry))
        let result = state.completing(SessionLog(workout: .pushA, exercises: [entry]))
        #expect(result.state.lifts[Catalog.lateralRaiseB.id]?.workingWeight == 20)
        #expect(result.outcomes[Catalog.lateralRaiseB.id] == .held)
    }

    @Test func mainLiftDropIsAMissAtThePlannedWeight() {
        let state = ProgramState(lifts: [Catalog.bench.id: LiftState(workingWeight: 165)])
        let entry = log(Catalog.bench, [(165, 5), (165, 5), (165, 5), (155, 5), (155, 6)])
        let session = SessionLog(workout: .pushA, exercises: [entry])
        #expect(ProgramState.mainLiftMisses(in: session) == [Catalog.bench.id])
        let result = state.completing(session)
        #expect(result.outcomes[Catalog.bench.id] == .missed(strikes: 1))
        #expect(result.state.lifts[Catalog.bench.id]?.workingWeight == 165)
    }

    @Test func heavierThanPlannedStillProgressesFromIt() {
        let state = ProgramState(lifts: [Catalog.bench.id: LiftState(workingWeight: 165)])
        let result = state.completing(SessionLog(workout: .pushA, exercises: [log(Catalog.bench, Array(repeating: (175, 5), count: 5))]))
        #expect(result.state.lifts[Catalog.bench.id]?.workingWeight == 180)
    }

    @Test func settingsWithoutUnitDecodeAsPounds() throws {
        let old = #"{"verticalPull":"latPulldown"}"#
        #expect(try JSONDecoder().decode(ProgramSettings.self, from: Data(old.utf8)).unit == .lb)
    }

    @Test func convertingStateRoundsToThePlateGridAndRoundTrips() {
        let state = ProgramState(lifts: [Catalog.squat.id: LiftState(workingWeight: 225), Catalog.pullUp.id: LiftState(workingWeight: 0)])
        let kg = state.converted(from: .lb, to: .kg)
        #expect(kg.lifts[Catalog.squat.id]?.workingWeight == 102.5)
        #expect(kg.lifts[Catalog.pullUp.id]?.workingWeight == 0)
        #expect(kg.converted(from: .kg, to: .lb).lifts[Catalog.squat.id]?.workingWeight == 225)
        let history = SessionLog(workout: .legsA, exercises: [log(Catalog.squat, [(225, 5)])]).converted(from: .lb, to: .kg)
        #expect(abs(history.exercises[0].sets[0].weight - 102.0583) < 0.0001)
    }

    @Test func historyConversionIsLosslessBackAndForth() {
        let original = SessionLog(workout: .pullA, exercises: [log(Catalog.hammerCurl, [(25, 12), (27.5, 10)])])
        var log = original
        for _ in 0..<20 { log = log.converted(from: .lb, to: .kg).converted(from: .kg, to: .lb) }
        for (a, b) in zip(log.exercises[0].sets, original.exercises[0].sets) {
            #expect(abs(a.weight - b.weight) < 1e-9 && a.reps == b.reps)
        }
        #expect(WeightUnit.kg.convert(100, to: .lb) == 100 / 0.45359237)
    }
}
