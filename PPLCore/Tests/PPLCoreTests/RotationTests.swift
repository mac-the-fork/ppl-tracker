import Testing
@testable import PPLCore

@Suite("Rotation")
struct RotationTests {
    @Test func rotationHasSixWorkoutsStartingWithPull() {
        #expect(WorkoutID.allCases.count == 6)
        #expect(WorkoutID.allCases.first == .pullA)
    }

    @Test func nextFollowsSpecOrderAndWraps() {
        #expect(WorkoutID.pullA.next == .pushA)
        #expect(WorkoutID.legsA.next == .pullB)
        #expect(WorkoutID.legsB.next == .pullA)
    }
}
