import Foundation
import Testing
@testable import PPLCore

@Suite("Changing the order (PROGRAM 12)")
struct ReorderTests {
    private func plan(_ id: WorkoutID) -> WorkoutPlan { ProgramState().plan(id) }

    @Test func blocksKeepSupersetsTogether() {
        let p = plan(.pushA)
        #expect(p.blocks() == [[0], [1], [2], [3, 4], [5, 6]])
        #expect(p.defaultOrder == [0, 1, 2, 3, 5])
        #expect(plan(.legsA).blocks().allSatisfy { $0.count == 1 })
    }

    @Test func reorderedStepsKeepEverySetOnce() {
        let p = plan(.legsA)
        // Leg curl (3) before leg press (2).
        let steps = p.steps(order: [0, 1, 3, 2, 4, 5])
        #expect(steps.count == p.steps().count)
        #expect(Set(steps.map { "\($0.exerciseIndex)-\($0.setIndex)" }).count == steps.count)
        #expect(steps[6].exerciseIndex == 3 && steps[6].setIndex == 0)
        #expect(steps[9].exerciseIndex == 2)
        #expect(steps.last!.restAfter == 0)
        // The set that used to be last now rests normally.
        #expect(steps.filter { $0.restAfter == 0 }.count == 1)
    }

    @Test func movedSupersetStaysAlternating() {
        let p = plan(.pushA)
        let steps = p.steps(order: [0, 3, 1, 2, 5])
        #expect(Array(steps[5..<11]).map(\.exerciseIndex) == [3, 4, 3, 4, 3, 4])
        #expect(Array(steps[5..<11]).map(\.restAfter) == [0, 90, 0, 90, 0, 90])
    }

    @Test func invalidOrderFallsBackToPlanOrder() {
        let p = plan(.legsA)
        #expect(p.steps(order: [0, 1, 2]) == p.steps())
        #expect(p.steps(order: [0, 1, 2, 3, 4, 4]) == p.steps())
        #expect(!p.isValidOrder([0, 1, 2, 3, 4, 7]))
    }

    @Test func snapshotOrderIsOptionalAndChecked() throws {
        let p = plan(.legsA)
        var snapshot = WorkoutSnapshot(
            workout: .legsA, startedAt: .now, stepIndex: 0,
            logs: Array(repeating: [], count: p.exercises.count))
        let data = try JSONEncoder().encode(snapshot)
        let decoded = try JSONDecoder().decode(WorkoutSnapshot.self, from: data)
        #expect(decoded.order == nil && decoded.fits(p))
        snapshot.order = [0, 1, 3, 2, 4, 5]
        #expect(snapshot.fits(p))
        snapshot.order = [0, 1, 2]
        #expect(!snapshot.fits(p))
    }
}
