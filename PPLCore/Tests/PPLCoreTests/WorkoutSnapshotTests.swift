import Foundation
import Testing
@testable import PPLCore

@Suite("Workout snapshot")
struct WorkoutSnapshotTests {
    let plan = ProgramState().plan(.pullA)

    private func snapshot(savedAt: Date = .now) -> WorkoutSnapshot {
        var logs = Array(repeating: [LoggedSet](), count: plan.exercises.count)
        logs[0] = [LoggedSet(weight: 235, reps: 6)]
        logs[1] = [LoggedSet(weight: 120, reps: 12)]
        return WorkoutSnapshot(
            workout: .pullA, startedAt: savedAt.addingTimeInterval(-600), savedAt: savedAt,
            stepIndex: 2, logs: logs, skipped: [4],
            restEndsAt: savedAt.addingTimeInterval(90), restTotal: 120)
    }

    @Test func roundTripsThroughJSON() throws {
        let original = snapshot()
        let data = try JSONEncoder().encode(original)
        #expect(try JSONDecoder().decode(WorkoutSnapshot.self, from: data) == original)
    }

    @Test func staleAfterTheResumeWindow() {
        let now = Date()
        #expect(!snapshot(savedAt: now.addingTimeInterval(-60)).isStale(now: now))
        #expect(!snapshot(savedAt: now.addingTimeInterval(-WorkoutSnapshot.resumeWindow + 1)).isStale(now: now))
        #expect(snapshot(savedAt: now.addingTimeInterval(-WorkoutSnapshot.resumeWindow - 1)).isStale(now: now))
    }

    @Test func fitsItsOwnPlan() {
        #expect(snapshot().fits(plan))
    }

    @Test func rejectsADifferentWorkoutOrShape() {
        #expect(!snapshot().fits(ProgramState().plan(.pushA)))
        var tooMany = snapshot()
        tooMany.logs[0] = Array(repeating: LoggedSet(weight: 235, reps: 5), count: 3)
        #expect(!tooMany.fits(plan))
        var badIndex = snapshot()
        badIndex.stepIndex = 999
        #expect(!badIndex.fits(plan))
    }
}
