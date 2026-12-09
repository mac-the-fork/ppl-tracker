import SwiftUI
import PPLCore

/// The five main lifts that need a starting weight before their first session.
let mainLifts: [Exercise] = [
    Catalog.squat, Catalog.deadlift, Catalog.bench, Catalog.overheadPress, Catalog.barbellRow,
]

/// First-use guidance for accessories (PROGRAM 9): aim a little under the top
/// of the range so there's room to progress.
enum FirstUse {
    static func hint(for exercise: Exercise, slot: Slot? = nil) -> String {
        let slot = slot ?? Catalog.allWorkoutSlots.first { $0.options.contains { $0.id == exercise.id } }
        let range = slot?.repRange ?? 8...12
        if exercise.isBodyweight {
            return "First time: start with bodyweight. Add weight once you hit \(range.upperBound) on every set."
        }
        let reps = range.upperBound >= 20 ? 17 : 10
        let hint = "First time: pick a weight you could do about \(reps) times with good form."
        // Recap totals count both dumbbells (DESIGN 4.11). A weighted variation of
        // a bodyweight exercise isn't necessarily done with dumbbells.
        let usesDumbbells = exercise.equipment == .dumbbell && slot?.defaultExercise.isBodyweight != true
        return usesDumbbells ? "\(hint) Enter the weight of one dumbbell." : hint
    }
}

extension Catalog {
    static var allWorkoutSlots: [Slot] {
        WorkoutID.allCases.flatMap { template($0).slots }
    }
}

/// PROGRAM 9: set starting weights for the main lifts, one lift at a time.
struct StartingWeightsView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            PaperList {
                // Asked once during setup; changeable in Settings (PROGRAM 15).
                Section {
                    Picker("Goal", selection: Binding(get: { store.settings.goal }, set: { store.setGoal($0) })) {
                        ForEach(Goal.allCases, id: \.self) { Text($0.name).tag($0) }
                    }
                    .pickerStyle(.segmented)
                } header: {
                    Text("Your goal")
                } footer: {
                    Text("Sets a weekly bodyweight target on Progress, starting from your first weigh-in. If you change it later in Settings, the target restarts from that day.")
                }

                Section {
                    ForEach(mainLifts) { lift in
                        NavigationLink {
                            FindStartingWeight(lift: lift)
                        } label: {
                            LabeledContent(lift.name) {
                                if let weight = store.state.lifts[lift.id]?.workingWeight {
                                    Text(Format.weight(weight)).monospacedDigit()
                                } else {
                                    Text("Not set").foregroundStyle(Theme.muted)
                                }
                            }
                        }
                    }
                } footer: {
                    Text("Set each one before its first session, or right before you lift it. Accessories ask for a weight the first time you do them.")
                }
            }
            .navigationTitle("Starting weights")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }
}

/// Finds one lift's starting weight the way the post describes: sets of 5,
/// adding weight until the bar slows down, then back off one step. Or enter a
/// known weight directly.
struct FindStartingWeight: View {
    enum Mode: String, CaseIterable { case find = "Find it", known = "I know it" }

    let lift: Exercise
    /// Called after saving, e.g. to dismiss a sheet.
    var onSaved: (() -> Void)?

    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var mode: Mode = .find
    @State private var weight: Double
    @State private var step: Double
    @State private var completed: [Double] = []
    @State private var result: Double?
    @State private var known: Double

    init(lift: Exercise, onSaved: (() -> Void)? = nil) {
        self.lift = lift
        self.onSaved = onSaved
        let unit = Format.unit
        let start = lift.id == Catalog.deadlift.id ? unit.deadliftStart : unit.bar
        _weight = State(initialValue: start)
        _step = State(initialValue: (lift.id == Catalog.deadlift.id ? 4 : 2) * unit.step)
        _known = State(initialValue: start)
    }

    var body: some View {
        PaperForm {
            Section {
                Picker("How", selection: $mode) {
                    ForEach(Mode.allCases, id: \.self) { Text($0.rawValue) }
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }

            switch mode {
            case .find: findSections
            case .known: knownSection
            }
        }
        .navigationTitle(lift.name)
        .navigationBarTitleDisplayMode(.inline)
        .animation(.default, value: completed)
        .animation(.default, value: result)
    }

    // MARK: Find it

    @ViewBuilder private var findSections: some View {
        if let result {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Start at").foregroundStyle(.secondary)
                    Text(Format.weight(result)).font(Theme.serif(48)).monospacedDigit()
                    Text("\(Format.weight(Format.unit.step)) under where the bar slowed (\(Format.weight(weight))), as the program recommends.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
                Button("Save starting weight") { save(result) }
                Button("Keep going instead") { self.result = nil }
            }
        } else {
            Section {
                Text("Do sets of 5 with good form, adding weight each set. Stop when the bar slows down. Rest a minute or two between sets.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                HStack {
                    stepButton("minus") { weight = max(Format.unit.bar, weight - Format.unit.step) }
                    TypeableWeight(weight: $weight, font: Theme.serif(44), minimum: Format.unit.bar)
                        .frame(maxWidth: .infinity)
                    stepButton("plus") { weight += Format.unit.step }
                }
                .buttonStyle(.borderless)
                Picker("Add each set", selection: $step) {
                    ForEach([1.0, 2, 4].map { $0 * Format.unit.step }, id: \.self) { Text("+\(Format.weight($0))") }
                }
            } header: {
                Text(completed.isEmpty ? "First set" : "Set \(completed.count + 1)")
            }

            Section {
                Button("5 clean reps · add \(Format.weight(step))") {
                    completed.append(weight)
                    weight += step
                }
                Button("The bar slowed down") {
                    result = Metrics.startingWeight(barSlowedAt: weight, unit: Format.unit)
                }
            }

            if !completed.isEmpty {
                Section("Done so far") {
                    ForEach(Array(completed.enumerated()), id: \.offset) { index, done in
                        LabeledContent("Set \(index + 1)", value: "\(Format.weight(done)) × 5")
                    }
                }
            }
        }
    }

    // MARK: I know it

    private var knownSection: some View {
        Section {
            HStack {
                stepButton("minus") { known = max(Format.unit.bar, known - Format.unit.step) }
                TypeableWeight(weight: $known, font: Theme.serif(44), minimum: Format.unit.bar)
                    .frame(maxWidth: .infinity)
                stepButton("plus") { known += Format.unit.step }
            }
            .buttonStyle(.borderless)
            Button("Save starting weight") { save(known) }
        } footer: {
            Text("Use a weight you can do for 5 clean reps on every set of \(Catalog.template(templateFor(lift)).slots[0].scheme).")
        }
    }

    // MARK: Helpers

    private func stepButton(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
        }
        .buttonStyle(StepButtonStyle(size: 44))
        .accessibilityLabel(symbol == "plus" ? "Add \(Format.weight(Format.unit.step))" : "Remove \(Format.weight(Format.unit.step))")
    }

    private func save(_ value: Double) {
        store.setWorkingWeight(value, for: lift.id)
        if let onSaved { onSaved() } else { dismiss() }
    }

    private func templateFor(_ lift: Exercise) -> WorkoutID {
        switch lift.id {
        case Catalog.deadlift.id: .pullA
        case Catalog.barbellRow.id: .pullB
        case Catalog.bench.id: .pushA
        case Catalog.overheadPress.id: .pushB
        default: .legsA
        }
    }
}
