import Foundation
import SwiftData
import PPLCore

/// Swaps, variations, notes and other settings (PROGRAM 13, DESIGN 4.10).
extension AppStore {
    func pendingSwapsByIndex(for plan: WorkoutPlan) -> [Int: ExerciseID] {
        var swaps: [Int: ExerciseID] = [:]
        for (index, planned) in plan.exercises.enumerated() {
            if let id = pendingSwaps[planned.slot.key], id != planned.exercise.id { swaps[index] = id }
        }
        return swaps
    }

    /// A slot's options with the user's current variations (including any just added).
    func options(for slot: Slot) -> [Exercise] {
        let builtIn = slot.options.filter { !$0.id.rawValue.hasPrefix("custom_") }
        return builtIn + settings.variations(forSlot: slot.key)
    }

    /// The usual exercise for a slot: the user's chosen default, else the program's.
    func usual(for slot: Slot) -> Exercise {
        let options = options(for: slot)
        return settings.choice(forSlot: slot.key).flatMap { id in options.first { $0.id == id } } ?? slot.defaultExercise
    }

    /// Usual first, then most recently used, then the rest in program order.
    func orderedOptions(for slot: Slot) -> [Exercise] {
        let usual = usual(for: slot)
        let rest = options(for: slot).filter { $0.id != usual.id }
        let used = rest.compactMap { option in lastUsed(option.id).map { (option, $0) } }
            .sorted { $0.1 > $1.1 }.map(\.0)
        let unused = rest.filter { option in !used.contains { $0.id == option.id } }
        return [usual] + used + unused
    }

    /// When an exercise was last logged, if ever.
    func lastUsed(_ id: ExerciseID) -> Date? {
        sessions().last { $0.log.exercises.contains { $0.exerciseID == id && !$0.sets.isEmpty } }?.date
    }

    // MARK: "Make it your usual?" (PROGRAM 13)

    private static let nudgeKey = "usualNudgeDismissals"

    /// For each slot+exercise, the streak length when the user tapped "Not now".
    private var nudgeDismissals: [String: Int] {
        get { UserDefaults.standard.dictionary(forKey: Self.nudgeKey) as? [String: Int] ?? [:] }
        set { UserDefaults.standard.set(newValue, forKey: Self.nudgeKey) }
    }

    /// A swap made three times in a row in this workout type, unless the user
    /// waved it off recently: (slot key, the swapped-in exercise, the usual).
    func usualSuggestion(for log: SessionLog) -> (slot: String, exercise: Exercise, usual: Exercise)? {
        let template = Catalog.template(log.workout, settings: settings)
        let history = sessions()
        for slot in template.slots where slot.isSwappable {
            let usual = usual(for: slot)
            let optionIDs = Set(options(for: slot).map(\.id))
            guard let logged = log.exercises.first(where: { optionIDs.contains($0.exerciseID) && !$0.sets.isEmpty }),
                logged.exerciseID != usual.id,
                let exercise = settings.exercise(logged.exerciseID)
            else { continue }
            let streak = History.swapStreak(
                of: logged.exerciseID, slotKey: slot.key, workout: log.workout, previous: history, settings: settings)
            let key = "\(slot.key)|\(logged.exerciseID.rawValue)"
            let threshold = (nudgeDismissals[key] ?? 0) + 3
            if streak >= threshold { return (slot.key, exercise, usual) }
        }
        return nil
    }

    /// "Not now": ask again only after three more in a row.
    func dismissUsualSuggestion(slot: String, exercise: ExerciseID, streakNow: Int) {
        nudgeDismissals["\(slot)|\(exercise.rawValue)"] = streakNow
    }

    func currentStreak(slot key: String, exercise id: ExerciseID, workout: WorkoutID) -> Int {
        History.swapStreak(of: id, slotKey: key, workout: workout, previous: sessions(), settings: settings)
    }

    /// Builds a planned exercise for a swap, using that exercise's own weight.
    func planned(_ exercise: Exercise, in slot: Slot) -> PlannedExercise {
        state.planned(slot.with(exercise))
    }

    /// Makes an exercise the slot's default from now on.
    func setDefault(_ id: ExerciseID, forSlot key: String) {
        var updated = settings
        updated.slotChoices[key] = id
        if key == "pull.vertical", let pull = VerticalPull.allCases.first(where: { $0.exercise.id == id }) {
            updated.verticalPull = pull
        }
        setPendingSwap(nil, forSlot: key)
        updateSettings(updated)
    }

    /// Adds a variation to a slot and returns it as an exercise.
    func addVariation(_ variation: CustomExercise) -> Exercise? {
        var updated = settings
        updated.customExercises.append(variation)
        updateSettings(updated)
        return updated.exercise(variation.id)
    }

    /// Removes a variation. Its history stays; any default pointing to it
    /// goes back to the program's default.
    func deleteVariation(_ id: ExerciseID) {
        var updated = settings
        updated.customExercises.removeAll { $0.id == id }
        updated.slotChoices = updated.slotChoices.filter { $0.value != id }
        removePendingSwaps(to: id)
        updateSettings(updated)
    }

    func setNotes(_ text: String, for id: ExerciseID) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (settings.exerciseNotes[id] ?? "") != trimmed else { return }
        var updated = settings
        updated.exerciseNotes[id] = trimmed.isEmpty ? nil : trimmed
        updateSettings(updated)
    }

    func setGoal(_ goal: Goal) {
        guard goal != settings.goal else { return }
        var updated = settings
        updated.goal = goal
        updated.goalSince = .now
        updateSettings(updated)
    }

    func setAbWork(_ on: Bool) {
        var updated = settings
        updated.abWork = on
        updateSettings(updated)
    }

    /// Manual weight edit (DESIGN 4.10). Clears last reps and change flags, since
    /// they no longer describe this weight.
    func setWorkingWeight(_ weight: Double, for id: ExerciseID) {
        updateState { state in
            var lift = state.lifts[id] ?? LiftState(workingWeight: weight)
            lift.workingWeight = weight
            lift.lastReps = nil
            lift.lastChange = nil
            state.lifts[id] = lift
        }
    }
}
