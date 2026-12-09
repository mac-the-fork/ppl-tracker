import Testing
@testable import PPLCore

@Suite("Catalog (PROGRAM 2)")
struct CatalogTests {
    private func names(_ id: WorkoutID, _ pull: VerticalPull = .latPulldown) -> [String] {
        Catalog.template(id, settings: ProgramSettings(verticalPull: pull)).slots.map(\.exercise.name)
    }

    @Test func pullDaysAlternateDeadliftAndRow() {
        let a = Catalog.template(.pullA).slots[0]
        let b = Catalog.template(.pullB).slots[0]
        #expect(a.exercise == Catalog.deadlift)
        #expect(a.sets.count == 1 && a.sets[0].isAMRAP)
        #expect(b.exercise == Catalog.barbellRow)
        #expect(b.sets.count == 5 && b.sets.last!.isAMRAP && !b.sets[0].isAMRAP)
        #expect(names(.pullA).dropFirst() == ["Lat pulldown", "Seated cable row", "Face pull", "Hammer curl", "Dumbbell curl", "Decline crunch"])
    }

    @Test func pushDaysAlternateBenchAndPressWithOppositeSecondary() {
        let a = Catalog.template(.pushA).slots
        let b = Catalog.template(.pushB).slots
        #expect(a[0].exercise == Catalog.bench && a[1].exercise == Catalog.overheadPressSecondary)
        #expect(b[0].exercise == Catalog.overheadPress && b[1].exercise == Catalog.benchSecondary)
        #expect(a[0].sets.count == 5)
    }

    @Test func pushSupersetsPairTricepsWithSeparateLateralEntries() {
        let slots = Catalog.template(.pushA).slots
        #expect(slots[3].supersetGroup == 1 && slots[4].supersetGroup == 1)
        #expect(slots[5].supersetGroup == 2 && slots[6].supersetGroup == 2)
        #expect(slots[4].exercise.id != slots[6].exercise.id)
        #expect(slots[4].repRange == 15...20)
    }

    @Test func legsIsSameBothDays() {
        #expect(names(.legsA) == names(.legsB))
        let squat = Catalog.template(.legsA).slots[0]
        #expect(squat.sets.count == 3 && squat.sets.last!.isAMRAP)
        #expect(Catalog.template(.legsA).slots[4].sets.count == 5)
    }

    @Test func verticalPullFollowsSetting() {
        #expect(names(.pullA, .chinUp)[1] == "Chin-up")
        #expect(Catalog.pullUp.isBodyweight)
    }

    @Test func incrementsMatchSpec() {
        #expect(Catalog.deadlift.increment == 10)
        for lift in [Catalog.squat, Catalog.bench, Catalog.overheadPress, Catalog.barbellRow] {
            #expect(lift.increment == 5)
        }
    }

    @Test func schemeTextMatchesThePost() {
        #expect(Catalog.template(.pullA).slots[0].scheme == "1 × 5+")
        #expect(Catalog.template(.pullB).slots[0].scheme == "4 × 5, 1 × 5+")
        #expect(Catalog.template(.legsA).slots[0].scheme == "2 × 5, 1 × 5+")
        #expect(Catalog.template(.pullA).slots[3].scheme == "5 × 15–20")
    }

    @Test func calfRaiseCanBeDoneWithDumbbells() {
        let slot = Catalog.template(.legsA).slots.first { $0.key == "legs.calf" }!
        #expect(slot.exercise == Catalog.calfRaise)
        #expect(slot.options.map(\.id) == [Catalog.calfRaise.id, Catalog.seatedCalfRaise.id, Catalog.dumbbellCalfRaise.id])
        #expect(Catalog.exercise(Catalog.dumbbellCalfRaise.id) != nil)
    }

    @Test func exerciseIDsAreUnique() {
        let ids = Catalog.allExercises.map(\.id)
        #expect(Set(ids).count == ids.count)
    }
}
