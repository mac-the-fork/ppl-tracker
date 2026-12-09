import Testing
@testable import PPLCore

/// Logs `reps` at `weight`, one set per element.
private func log(_ exercise: Exercise, _ weight: Double, _ reps: [Int], counted: Bool = true) -> ExerciseLog {
    ExerciseLog(
        exerciseID: exercise.id, sets: reps.map { LoggedSet(weight: weight, reps: $0) },
        missCounted: counted)
}

@Suite("Main lifts (PROGRAM 3, 4)")
struct MainLiftTests {
    let start = ProgramState(next: .pushA, lifts: [Catalog.bench.id: LiftState(workingWeight: 165)])

    private func bench(_ reps: [Int], counted: Bool = true, from state: ProgramState? = nil) -> CompletionResult {
        (state ?? start).completing(
            SessionLog(workout: .pushA, exercises: [log(Catalog.bench, (state ?? start).lifts[Catalog.bench.id]!.workingWeight, reps, counted: counted)]))
    }

    @Test func successAddsIncrementAndAdvancesRotation() {
        let result = bench([5, 5, 5, 5, 8])
        #expect(result.outcomes[Catalog.bench.id] == .increased(from: 165, to: 170))
        #expect(result.state.lifts[Catalog.bench.id]!.lastChange == .up)
        #expect(result.state.next == .legsA)
    }

    @Test func deadliftGoesUpTen() {
        let state = ProgramState(lifts: [Catalog.deadlift.id: LiftState(workingWeight: 225)])
        let result = state.completing(SessionLog(workout: .pullA, exercises: [log(Catalog.deadlift, 225, [6])]))
        #expect(result.state.lifts[Catalog.deadlift.id]!.workingWeight == 235)
    }

    @Test func anySetUnderFiveIsAMiss() {
        let session = SessionLog(workout: .pushA, exercises: [log(Catalog.bench, 165, [5, 5, 4, 5, 5])])
        #expect(ProgramState.mainLiftMisses(in: session) == [Catalog.bench.id])
        let result = start.completing(session)
        #expect(result.outcomes[Catalog.bench.id] == .missed(strikes: 1))
        #expect(result.state.lifts[Catalog.bench.id]!.workingWeight == 165)
    }

    @Test func amrapUnderFiveIsAMiss() {
        #expect(bench([5, 5, 5, 5, 4]).outcomes[Catalog.bench.id] == .missed(strikes: 1))
    }

    @Test func badDayMissAddsNoStrike() {
        let result = bench([5, 5, 3, 3, 3], counted: false)
        #expect(result.outcomes[Catalog.bench.id] == .missNotCounted)
        #expect(result.state.lifts[Catalog.bench.id]!.strikes == 0)
        #expect(result.state.lifts[Catalog.bench.id]!.workingWeight == 165)
    }

    @Test func thirdCountedMissInARowDeloadsTenPercent() {
        var state = start
        for expected in 1...2 {
            let r = bench([5, 5, 5, 5, 4], from: state)
            #expect(r.outcomes[Catalog.bench.id] == .missed(strikes: expected))
            state = r.state
        }
        let third = bench([5, 5, 5, 5, 4], from: state)
        // 165 × 0.9 = 148.5 → rounded down to 145
        #expect(third.outcomes[Catalog.bench.id] == .deloaded(from: 165, to: 145))
        #expect(third.state.lifts[Catalog.bench.id]!.strikes == 0)
        #expect(third.state.lifts[Catalog.bench.id]!.lastChange == .deload)
    }

    @Test func badDayBetweenMissesKeepsTheCount() {
        var state = bench([4, 4, 4, 4, 4]).state
        state = bench([3, 3, 3, 3, 3], counted: false, from: state).state
        #expect(state.lifts[Catalog.bench.id]!.strikes == 1)
    }

    @Test func successResetsStrikes() {
        var state = bench([5, 5, 5, 5, 4]).state
        state = bench([5, 5, 5, 5, 5], from: state).state
        #expect(state.lifts[Catalog.bench.id]!.strikes == 0)
    }

    @Test func deloadExamples() {
        #expect(ProgramState.deloadWeight(235) == 210)
        #expect(ProgramState.deloadWeight(100) == 90)
        #expect(ProgramState.deloadWeight(200) == 180)
    }

    @Test func stoppingPartwayWithoutAMissHolds() {
        let result = bench([5, 5, 5])
        #expect(result.outcomes[Catalog.bench.id] == .held)
        #expect(result.state.lifts[Catalog.bench.id]!.workingWeight == 165)
    }

    @Test func manualWeightOverrideBecomesWorkingWeight() {
        let session = SessionLog(workout: .pushA, exercises: [log(Catalog.bench, 175, [5, 5, 5, 5, 5])])
        #expect(start.completing(session).state.lifts[Catalog.bench.id]!.workingWeight == 180)
    }
}

@Suite("Accessories (PROGRAM 5)")
struct AccessoryTests {
    let start = ProgramState(lifts: [Catalog.latPulldown.id: LiftState(workingWeight: 120)])

    private func pulldown(_ reps: [Int], weight: Double = 120, state: ProgramState? = nil) -> CompletionResult {
        (state ?? start).completing(SessionLog(workout: .pullA, exercises: [log(Catalog.latPulldown, weight, reps)]))
    }

    @Test func topOfRangeOnAllSetsAddsWeight() {
        let r = pulldown([12, 12, 12])
        #expect(r.outcomes[Catalog.latPulldown.id] == .increased(from: 120, to: 125))
        #expect(r.state.lifts[Catalog.latPulldown.id]!.lastReps == nil)
    }

    @Test func inRangeHoldsAndRemembersReps() {
        let r = pulldown([12, 11, 10])
        #expect(r.outcomes[Catalog.latPulldown.id] == .held)
        #expect(r.state.lifts[Catalog.latPulldown.id]!.lastReps == [12, 11, 10])
    }

    @Test func belowRangeDropsWeight() {
        let r = pulldown([9, 8, 7])
        #expect(r.outcomes[Catalog.latPulldown.id] == .decreased(from: 120, to: 115))
        #expect(r.state.lifts[Catalog.latPulldown.id]!.lastChange == .down)
    }

    @Test func fourSetExerciseNeedsTopOnAllFour() {
        let state = ProgramState(lifts: [Catalog.hammerCurl.id: LiftState(workingWeight: 30)])
        let three = state.completing(SessionLog(workout: .pullA, exercises: [log(Catalog.hammerCurl, 30, [12, 12, 12, 11])]))
        #expect(three.outcomes[Catalog.hammerCurl.id] == .held)
        let four = state.completing(SessionLog(workout: .pullA, exercises: [log(Catalog.hammerCurl, 30, [12, 12, 12, 12])]))
        #expect(four.outcomes[Catalog.hammerCurl.id] == .increased(from: 30, to: 35))
    }

    @Test func facePullsUseTheirOwnRange() {
        let state = ProgramState(lifts: [Catalog.facePull.id: LiftState(workingWeight: 40)])
        let r = state.completing(SessionLog(workout: .pullA, exercises: [log(Catalog.facePull, 40, [20, 20, 20, 20, 20])]))
        #expect(r.outcomes[Catalog.facePull.id] == .increased(from: 40, to: 45))
    }

    @Test func endingEarlyMidExerciseCannotAddWeight() {
        #expect(pulldown([12, 12]).outcomes[Catalog.latPulldown.id] == .held)
    }

    @Test func firstUseAdoptsTheLoggedWeight() {
        let r = ProgramState().completing(SessionLog(workout: .pullA, exercises: [log(Catalog.dumbbellCurl, 25, [10, 9, 9, 8])]))
        #expect(r.state.lifts[Catalog.dumbbellCurl.id]!.workingWeight == 25)
    }

    @Test func bodyweightCanDropToZeroButNotBelow() {
        let state = ProgramState(lifts: [Catalog.pullUp.id: LiftState(workingWeight: 5)])
        let session = { (w: Double, s: ProgramState) in
            s.completing(SessionLog(workout: .pullA, exercises: [log(Catalog.pullUp, w, [6, 5, 5])]), settings: ProgramSettings(verticalPull: .pullUp))
        }
        let once = session(5, state)
        #expect(once.state.lifts[Catalog.pullUp.id]!.workingWeight == 0)
        #expect(session(0, once.state).outcomes[Catalog.pullUp.id] == .held)
    }

    @Test func weightedAccessoryNeverDropsToZero() {
        let state = ProgramState(lifts: [Catalog.dumbbellCurl.id: LiftState(workingWeight: 5)])
        let r = state.completing(SessionLog(workout: .pullA, exercises: [log(Catalog.dumbbellCurl, 5, [6, 6, 6, 6])]))
        #expect(r.outcomes[Catalog.dumbbellCurl.id] == .held)
    }
}

@Suite("Ending early (PROGRAM 11)")
struct EndingEarlyTests {
    @Test func skippedExercisesKeepWeightAndStrikesAndRotationAdvances() {
        let state = ProgramState(next: .pullA, lifts: [
            Catalog.deadlift.id: LiftState(workingWeight: 235, strikes: 2),
            Catalog.hammerCurl.id: LiftState(workingWeight: 30),
        ])
        let result = state.completing(SessionLog(workout: .pullA, exercises: [
            log(Catalog.latPulldown, 120, [12, 11, 10]),
            ExerciseLog(exerciseID: Catalog.seatedCableRow.id, sets: []),
        ]))
        #expect(result.outcomes[Catalog.deadlift.id] == .skipped)
        #expect(result.outcomes[Catalog.seatedCableRow.id] == .skipped)
        #expect(result.outcomes[Catalog.hammerCurl.id] == .skipped)
        #expect(result.state.lifts[Catalog.deadlift.id] == LiftState(workingWeight: 235, strikes: 2))
        #expect(result.state.next == .pushA)
    }

    @Test func endsEarlyHintAfterThreeOfLastSix() {
        #expect(!Metrics.endsEarlyOften([true, true, false, false, false, false, false]))
        #expect(Metrics.endsEarlyOften([false, true, false, true, false, true]))
        #expect(!Metrics.endsEarlyOften([true, true]))
    }
}
