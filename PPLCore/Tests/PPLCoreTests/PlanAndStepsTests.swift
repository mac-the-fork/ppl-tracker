import Testing
@testable import PPLCore

@Suite("Planning")
struct PlanTests {
    @Test func planUsesWorkingWeightsAndFlagsMissingOnes() {
        let state = ProgramState(next: .pullA, lifts: [Catalog.deadlift.id: LiftState(workingWeight: 235, lastChange: .up)])
        let plan = state.nextPlan()
        #expect(plan.workout == .pullA)
        #expect(plan.mainLift?.sets.first?.weight == 235)
        #expect(plan.mainLift?.change == .up)
        #expect(plan.exercises[1].needsWeight)
    }

    @Test func accessoriesPrefillLastRepsOrBottomOfRange() {
        let state = ProgramState(lifts: [
            Catalog.latPulldown.id: LiftState(workingWeight: 120, lastReps: [12, 11, 10]),
            Catalog.seatedCableRow.id: LiftState(workingWeight: 115, lastChange: .up),
        ])
        let plan = state.plan(.pullA)
        #expect(plan.exercises[1].sets.map(\.prefillReps) == [12, 11, 10])
        #expect(plan.exercises[2].sets.map(\.prefillReps) == [8, 8, 8])
        #expect(plan.exercises[0].sets.map(\.prefillReps) == [5])
    }

    @Test func completingThenPlanningRoundTrips() {
        let state = ProgramState(next: .pullA, lifts: [Catalog.latPulldown.id: LiftState(workingWeight: 120)])
        let after = state.completing(SessionLog(workout: .pullA, exercises: [
            ExerciseLog(exerciseID: Catalog.latPulldown.id, sets: [12, 12, 12].map { LoggedSet(weight: 120, reps: $0) }),
        ])).state
        let nextPull = after.plan(.pullA).exercises[1]
        #expect(nextPull.sets.first?.weight == 125)
        #expect(nextPull.change == .up)
    }
}

@Suite("Steps and rest (PROGRAM 7, 10)")
struct StepsTests {
    private func plan(_ id: WorkoutID) -> WorkoutPlan { ProgramState().plan(id) }

    @Test func straightSetsRestByCategoryAndNotAfterTheLastSet() {
        let steps = plan(.legsA).steps()
        #expect(steps.count == 3 + 3 + 3 + 3 + 5 + 3) // + abs
        #expect(steps[0].restAfter == 240) // squat: main
        #expect(steps[3].restAfter == 120) // RDL: compound
        #expect(steps[9].restAfter == 90) // leg curl: isolation
        #expect(steps.last!.restAfter == 0)
    }

    @Test func supersetsAlternateWithRestOnlyAfterTheSecondHalf() {
        let p = plan(.pushA)
        let steps = p.steps()
        // Bench 5 + secondary 3 + incline 3 = 11 steps before the first superset.
        let superset = Array(steps[11..<17])
        #expect(superset.map(\.exerciseIndex) == [3, 4, 3, 4, 3, 4])
        #expect(superset.map(\.restAfter) == [0, 90, 0, 90, 0, 90])
        #expect(steps.count == 5 + 3 + 3 + 6 + 6)
        #expect(steps.last!.exerciseIndex == 6 && steps.last!.restAfter == 0)
    }

    @Test func restSettingsAndOverridesApply() {
        var rest = RestSettings(main: 180)
        rest.overrides[Catalog.romanianDeadlift.id] = 150
        let steps = plan(.legsA).steps(rest: rest)
        #expect(steps[0].restAfter == 180)
        #expect(steps[3].restAfter == 150)
    }
}

@Suite("Warm-ups and metrics (PROGRAM 8, 9, DESIGN 4.9)")
struct WarmupTests {
    @Test func matchesThePostsExample() {
        let ramp = Warmup.ramp(for: Catalog.bench, workingWeight: 200)
        #expect(ramp == [WarmupSet(weight: 45, reps: 10), WarmupSet(weight: 95, reps: 10),
                         WarmupSet(weight: 135, reps: 5), WarmupSet(weight: 185, reps: 3)])
    }

    @Test func deadliftStartsAt135() {
        let ramp = Warmup.ramp(for: Catalog.deadlift, workingWeight: 235)
        #expect(ramp.first == WarmupSet(weight: 135, reps: 5))
        #expect(ramp.map(\.weight) == [135, 160, 215])
    }

    @Test func lightWeightsSkipRampSetsAtOrBelowTheBar() {
        #expect(Warmup.ramp(for: Catalog.overheadPress, workingWeight: 65).map(\.weight) == [45, 60])
        #expect(Warmup.ramp(for: Catalog.overheadPress, workingWeight: 45).isEmpty)
    }

    @Test func accessoriesHaveNoRamp() {
        #expect(Warmup.ramp(for: Catalog.latPulldown, workingWeight: 120).isEmpty)
    }

    @Test func estimatedMaxIsEpley() {
        #expect(Metrics.estimatedMax(weight: 235, reps: 6) == 282)
        #expect(Metrics.estimatedMax(weight: 100, reps: 0) == 0)
    }

    @Test func startingWeightBacksOffFiveButNotBelowTheBar() {
        #expect(Metrics.startingWeight(barSlowedAt: 135) == 130)
        #expect(Metrics.startingWeight(barSlowedAt: 45) == 45)
    }
}
