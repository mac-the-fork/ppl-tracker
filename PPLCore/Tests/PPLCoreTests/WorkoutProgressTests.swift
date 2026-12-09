import Foundation
import Testing
@testable import PPLCore

@Suite("Workout in progress (DESIGN 4.3–4.6)")
struct WorkoutProgressTests {
    private let t0 = Date(timeIntervalSince1970: 1_790_000_000)
    private func at(_ seconds: TimeInterval) -> Date { t0.addingTimeInterval(seconds) }

    /// Squat 100 lb, RDL 60 lb; other accessories have no weight yet.
    private let state = ProgramState(lifts: [
        Catalog.squat.id: LiftState(workingWeight: 100),
        Catalog.romanianDeadlift.id: LiftState(workingWeight: 60),
    ])

    private func legs(unit: WeightUnit = .lb) -> WorkoutProgress {
        WorkoutProgress(plan: state.plan(.legsA), rest: RestSettings(), unit: unit, now: t0)
    }

    private func push() -> WorkoutProgress {
        WorkoutProgress(plan: state.plan(.pushA), rest: RestSettings(), unit: .lb, now: t0)
    }

    /// Logs the current set as pre-filled and skips any rest.
    private func logAndGo(_ w: inout WorkoutProgress, times: Int = 1) {
        for _ in 0..<times {
            w.logSet(now: t0)
            w.endRest(now: t0)
        }
    }

    // MARK: Logging

    @Test func startsOnTheFirstSetPrefilled() {
        let w = legs()
        #expect(w.currentStep == WorkoutStep(exerciseIndex: 0, setIndex: 0, restAfter: 240))
        #expect(w.weight == 100 && w.reps == 5)
        #expect(w.phase == .lifting && w.isFirstSetOfExercise && w.exerciseNumber == 1)
        #expect(!w.endedEarly || w.index == 0)
    }

    @Test func loggingAdvancesAndStartsRest() {
        var w = legs()
        w.reps = 6
        w.logSet(now: at(10))
        #expect(w.logs[0] == [LoggedSet(weight: 100, reps: 6)])
        #expect(w.lastLogged?.exerciseIndex == 0)
        #expect(w.phase == .resting(endsAt: at(250), total: 240))
        #expect(w.currentStep?.setIndex == 1 && w.reps == 5)
        #expect(w.lastActivityAt == at(10) && w.duration == 10)
    }

    @Test func nextSetKeepsTheWeightLastUsed() {
        var w = legs()
        w.weight = 95
        logAndGo(&w)
        #expect(w.weight == 95)
    }

    @Test func accessoryWithoutAWeightFallsBack() {
        var w = legs()
        logAndGo(&w, times: 3 + 3) // squat, RDL
        #expect(w.current?.exercise == Catalog.legPress && w.weight == 20)
        #expect(WorkoutProgress.fallbackWeight(Catalog.legPress, unit: .kg) == 10)
        #expect(WorkoutProgress.fallbackWeight(Catalog.deadlift, unit: .lb) == 135)
        #expect(WorkoutProgress.fallbackWeight(Catalog.squat, unit: .kg) == 20)
        #expect(WorkoutProgress.fallbackWeight(Catalog.pullUp, unit: .lb) == 0)
    }

    @Test func lastSetFinishesWithoutRest() {
        var w = legs()
        logAndGo(&w, times: w.steps.count - 1)
        w.logSet(now: at(5))
        #expect(w.phase == .finished && w.currentStep == nil && !w.endedEarly)
        #expect(w.loggedSetCount == w.steps.count)
        #expect(w.exerciseNumber == w.plan.exercises.count)
    }

    @Test func supersetFirstHalfHasNoRest() {
        var w = push()
        logAndGo(&w, times: 5 + 3 + 3) // bench, OHP, incline
        #expect(w.current?.slot.supersetGroup != nil)
        #expect(w.supersetPartner(after: w.currentStep!.exerciseIndex) != nil)
        w.logSet(now: t0)
        #expect(w.phase == .lifting && w.currentStep?.exerciseIndex == 4)
        w.logSet(now: t0)
        if case .resting = w.phase {} else { Issue.record("rest after the second half") }
    }

    // MARK: Skipping and ending

    @Test func skippingMovesOnAndKeepsLoggedSets() {
        var w = legs()
        logAndGo(&w)
        w.skipExercise(now: at(3))
        #expect(w.skipped == [0] && w.logs[0].count == 1)
        #expect(w.current?.exercise == Catalog.romanianDeadlift && w.weight == 60)
        #expect(w.endedEarly && w.exerciseNumber == 2)
    }

    @Test func skippingTheLastExerciseFinishes() {
        var w = legs()
        for _ in w.plan.exercises { w.skipExercise(now: t0) }
        #expect(w.phase == .finished)
        #expect(w.sessionLog().exercises.isEmpty)
    }

    @Test func finishCanKeepTheOriginalTime() {
        var w = legs()
        w.logSet(now: at(60))
        w.finish(now: at(9_000), recordActivity: false)
        #expect(w.phase == .finished && w.lastActivityAt == at(60))
        #expect(w.endedEarly)
    }

    @Test func sessionLogHasOnlyLoggedExercisesAndMissChoices() {
        var w = legs()
        w.reps = 3
        logAndGo(&w)
        let log = w.sessionLog(missCounted: [Catalog.squat.id: false])
        #expect(log.workout == .legsA && log.exercises.count == 1)
        #expect(log.exercises[0].exerciseID == Catalog.squat.id && !log.exercises[0].missCounted)
    }

    // MARK: Fixing typos

    @Test func editingTheLatestSetCarriesTheWeightForward() {
        var w = legs()
        w.weight = 110
        w.logSet(now: t0)
        w.editSet(exerciseIndex: 0, setIndex: 0, weight: 100, reps: 5, now: at(20))
        #expect(w.logs[0] == [LoggedSet(weight: 100, reps: 5)])
        #expect(w.weight == 100 && w.lastLogged?.set.weight == 100)
        #expect(w.lastActivityAt == at(20))
    }

    @Test func editingAnOlderSetLeavesTheEntryAlone() {
        var w = legs()
        logAndGo(&w, times: 2)
        w.weight = 105
        w.editSet(exerciseIndex: 0, setIndex: 0, weight: 90, reps: 4)
        #expect(w.logs[0][0] == LoggedSet(weight: 90, reps: 4) && w.weight == 105)
        w.editSet(exerciseIndex: 0, setIndex: 9, weight: 1, reps: 1) // out of range: ignored
        #expect(w.logs[0].count == 2)
    }

    @Test func deletingTheSetJustLoggedStepsBack() {
        var w = legs()
        w.weight = 110
        w.reps = 4
        w.logSet(now: t0)
        w.deleteSet(exerciseIndex: 0, setIndex: 0)
        #expect(w.logs[0].isEmpty && w.lastLogged == nil)
        #expect(w.currentStep?.setIndex == 0 && w.phase == .lifting)
        #expect(w.weight == 110 && w.reps == 4)
    }

    @Test func deletingOnReviewJustRemoves() {
        var w = legs()
        logAndGo(&w, times: 2)
        w.finish(now: t0)
        w.deleteSet(exerciseIndex: 0, setIndex: 1)
        #expect(w.logs[0].count == 1 && w.phase == .finished)
    }

    // MARK: Changing the order

    @Test func mainLiftAndFinishedExercisesCantMove() {
        var w = legs()
        #expect(!w.canMove(block: 0) && w.canMove(block: 1))
        logAndGo(&w, times: 3 + 3)
        #expect(!w.canMove(block: 1) && w.canMove(block: 2))
    }

    @Test func reorderChangesWhatsNext() {
        var w = legs()
        logAndGo(&w, times: 3 + 3)
        let r1 = w.reorder(movable: [3, 2, 4, 5], now: at(7))
        #expect(r1)
        #expect(w.current?.exercise == Catalog.legCurl)
        #expect(w.order == [0, 1, 3, 2, 4, 5] && w.lastActivityAt == at(7))
        #expect(w.snapshot.order == [0, 1, 3, 2, 4, 5])
        let r2 = w.reorder(movable: [3, 2, 4, 5])
        #expect(!r2) // unchanged
        let r3 = w.reorder(movable: [3, 2])
        #expect(!r3) // invalid
    }

    @Test func movingAnExerciseMidwayResumesAtTheNextSet() {
        var w = legs()
        logAndGo(&w, times: 3) // squat
        w.weight = 55
        logAndGo(&w) // one RDL set at 55
        // Leg press first, then back to RDL (index 1 is now movable since unfinished).
        let r4 = w.reorder(movable: [2, 1, 3, 4, 5])
        #expect(r4)
        #expect(w.current?.exercise == Catalog.legPress)
        logAndGo(&w, times: 3)
        #expect(w.current?.exercise == Catalog.romanianDeadlift && w.currentStep?.setIndex == 1)
        #expect(w.weight == 55)
        #expect(w.exerciseNumber == 3)
    }

    @Test func typedEntryIsKeptWhenTheCurrentSetDoesntChange() {
        var w = legs()
        logAndGo(&w, times: 3)
        w.weight = 65
        let r5 = w.reorder(movable: [1, 3, 2, 4, 5])
        #expect(r5)
        #expect(w.current?.exercise == Catalog.romanianDeadlift && w.weight == 65)
    }

    // MARK: Swaps

    @Test func swapReplacesUntilTheFirstSet() {
        var w = push()
        let index = 1 // overhead press secondary
        let usual = w.plan.exercises[index].exercise.id
        let arnold = state.planned(w.plan.exercises[index].slot.with(Catalog.arnoldPress))
        #expect(!w.canSwap(0)) // main lift
        let r6 = w.swap(index, to: arnold, usual: usual)
        #expect(r6)
        #expect(w.plan.exercises[index].exercise == Catalog.arnoldPress && w.swaps[index] == Catalog.arnoldPress.id)
        // Back to the usual clears it.
        let r7 = w.swap(index, to: state.planned(w.plan.exercises[index].slot.with(Catalog.exercise(usual)!)), usual: usual)
        #expect(r7)
        #expect(w.swaps.isEmpty)
    }

    @Test func swapRefusedOnceLogged() {
        var w = push()
        logAndGo(&w, times: 5)
        let slot = w.plan.exercises[1].slot
        logAndGo(&w)
        #expect(!w.canSwap(1))
        let r8 = w.swap(1, to: state.planned(slot.with(Catalog.arnoldPress)), usual: slot.exercise.id)
        #expect(!r8)
    }

    @Test func swappingTheCurrentExerciseReloadsTheEntry() {
        var w = push()
        logAndGo(&w, times: 5)
        let slot = w.plan.exercises[1].slot
        var withWeight = state
        withWeight.lifts[Catalog.arnoldPress.id] = LiftState(workingWeight: 30)
        w.swap(1, to: withWeight.planned(slot.with(Catalog.arnoldPress)), usual: slot.exercise.id)
        #expect(w.weight == 30)
    }

    // MARK: Rest

    @Test func warningThenDoneCue() {
        var w = legs()
        w.logSet(now: t0) // rest until 240
        let r9 = w.tick(now: at(100))
        #expect(r9 == nil)
        let r10 = w.tick(now: at(226))
        #expect(r10 == .warning)
        let r11 = w.tick(now: at(230))
        #expect(r11 == nil) // only once
        let r12 = w.tick(now: at(241))
        #expect(r12 == .done)
        #expect(w.phase == .lifting)
        let r13 = w.tick(now: at(242))
        #expect(r13 == nil)
    }

    @Test func noChimeWhenComingBackLongAfterRest() {
        var w = legs()
        w.logSet(now: t0)
        let r14 = w.tick(now: at(600))
        #expect(r14 == nil && w.phase == .lifting)
    }

    @Test func adjustingRestNeverEndsInThePast() {
        var w = legs()
        let r15 = w.adjustRest(by: 15)
        #expect(!r15) // not resting
        w.logSet(now: t0)
        w.adjustRest(by: 15, now: at(10))
        #expect(w.phase == .resting(endsAt: at(255), total: 245))
        w.adjustRest(by: -600, now: at(20))
        if case .resting(let endsAt, _) = w.phase { #expect(endsAt == at(21)) } else { Issue.record("still resting") }
    }

    @Test func addingTimeAfterTheWarningRearmsIt() {
        var w = legs()
        w.logSet(now: t0)
        let r16 = w.tick(now: at(230))
        #expect(r16 == .warning)
        w.adjustRest(by: 60, now: at(231))
        let r17 = w.tick(now: at(290))
        #expect(r17 == .warning)
    }

    // MARK: Saving and restoring

    @Test func snapshotRoundTripsMidRest() {
        var w = push()
        logAndGo(&w, times: 5)
        w.logSet(now: at(30))
        let snap = w.snapshot
        let restored = WorkoutProgress(plan: w.plan, rest: RestSettings(), unit: .lb, snapshot: snap, now: at(40))
        #expect(restored?.index == w.index && restored?.logs == w.logs)
        #expect(restored?.phase == w.phase && restored?.startedAt == t0 && restored?.lastActivityAt == at(30))
        #expect(restored?.lastLogged?.exerciseIndex == 1)
    }

    @Test func restoringAfterRestEndedResumesLifting() {
        var w = legs()
        w.logSet(now: t0)
        let restored = WorkoutProgress(plan: w.plan, rest: RestSettings(), unit: .lb, snapshot: w.snapshot, now: at(1_000))
        #expect(restored?.phase == .lifting)
    }

    @Test func restoringNearTheEndOfRestDoesntRepeatTheWarning() {
        var w = legs()
        w.logSet(now: t0)
        var restored = WorkoutProgress(plan: w.plan, rest: RestSettings(), unit: .lb, snapshot: w.snapshot, now: at(230))!
        let r18 = restored.tick(now: at(231))
        #expect(r18 == nil)
    }

    @Test func restoringKeepsTheOrderAndSwaps() {
        var w = legs()
        logAndGo(&w, times: 6)
        w.reorder(movable: [3, 2, 4, 5])
        let restored = WorkoutProgress(plan: w.plan, rest: RestSettings(), unit: .lb, snapshot: w.snapshot)!
        #expect(restored.order == w.order && restored.current?.exercise == Catalog.legCurl)
    }

    @Test func aFinishedSnapshotRestoresFinished() {
        var w = legs()
        w.finish(now: t0)
        #expect(WorkoutProgress(plan: w.plan, rest: RestSettings(), unit: .lb, snapshot: w.snapshot)?.phase == .finished)
    }

    @Test func aSnapshotForAnotherPlanIsRejected() {
        let w = legs()
        #expect(WorkoutProgress(plan: state.plan(.pushA), rest: RestSettings(), unit: .lb, snapshot: w.snapshot) == nil)
    }
}
