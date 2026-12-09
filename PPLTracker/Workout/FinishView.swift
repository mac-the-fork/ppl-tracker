import SwiftUI
import PPLCore

/// Review before saving (DESIGN 4.6): miss decisions, what changes next time,
/// bests today, and a free-text note. Nothing is saved until "Save workout".
struct FinishView: View {
    @Environment(AppStore.self) private var store
    let session: WorkoutSession
    let onDone: () -> Void

    @State private var counted: [ExerciseID: Bool] = [:]
    @State private var note = ""
    @State private var confirmingDiscard = false
    @State private var bests: [String] = []
    /// Computed once on appear, before this workout is saved.
    @State private var suggestion: (slot: String, exercise: Exercise, usual: Exercise)?
    @State private var suggestionAnswered = false
    @State private var editing: SetRef?

    var body: some View {
        let log = session.sessionLog(missCounted: counted)
        let misses = ProgramState.mainLiftMisses(in: log)
        let preview = store.state.completing(log, settings: store.settings)
        let order = session.plan.exercises.map(\.exercise)

        Form {
            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Text(session.endedEarly ? "Workout ended early" : "\(session.plan.workout.rawValue) done")
                        .font(Theme.serif(26))
                    Text("\(session.loggedSetCount) set\(session.loggedSetCount == 1 ? "" : "s") logged · \(Format.minutes(session.duration))")
                        .foregroundStyle(Theme.muted)
                }
            }
            .listRowBackground(Theme.raised)

            if let suggestion, !suggestionAnswered {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("You've done \(plural(suggestion.exercise.name)) the last 3 times")
                            .font(Theme.serif(20))
                        Text("Make it your usual instead of \(plural(suggestion.usual.name))? \(suggestion.usual.name) keeps its weight and history.")
                            .font(.subheadline)
                            .foregroundStyle(Theme.muted)
                        HStack(spacing: 10) {
                            Button("Make it my usual") {
                                store.setDefault(suggestion.exercise.id, forSlot: suggestion.slot)
                                suggestionAnswered = true
                            }
                            .buttonStyle(InkButtonStyle())
                            Button("Not now") {
                                let streak = store.currentStreak(
                                    slot: suggestion.slot, exercise: suggestion.exercise.id, workout: session.plan.workout)
                                store.dismissUsualSuggestion(slot: suggestion.slot, exercise: suggestion.exercise.id, streakNow: streak)
                                suggestionAnswered = true
                            }
                            .buttonStyle(OutlineButtonStyle())
                        }
                        .padding(.top, 4)
                    }
                    .padding(.vertical, 4)
                }
                .listRowBackground(Theme.raised)
            }

            ForEach(misses, id: \.self) { id in
                Section {
                    Picker("Count this miss?", selection: binding(for: id)) {
                        Text("Count it").tag(true)
                        Text("Bad day").tag(false)
                    }
                    .pickerStyle(.segmented)
                } header: {
                    Text("\(name(id)) missed")
                } footer: {
                    Text("Count it if it was a genuine strength miss: three in a row triggers a 10% deload. Choose Bad day if sleep, food or recovery were off: no strike, same weight next time.")
                }
                .listRowBackground(Theme.raised)
            }

            // Check and fix every logged set before saving (DESIGN 4.5).
            let logged = session.plan.exercises.indices.filter { !session.logs[$0].isEmpty }
            if !logged.isEmpty {
                Section {
                    ForEach(logged, id: \.self) { exerciseIndex in
                        let exercise = session.plan.exercises[exerciseIndex].exercise
                        DisclosureGroup {
                            ForEach(Array(session.logs[exerciseIndex].enumerated()), id: \.offset) { setIndex, set in
                                Button {
                                    editing = SetRef(exerciseIndex: exerciseIndex, setIndex: setIndex)
                                } label: {
                                    HStack {
                                        Text("Set \(setIndex + 1)").foregroundStyle(Theme.muted)
                                        Spacer()
                                        Text("\(Format.weight(set.weight, bodyweight: exercise.isBodyweight)) × \(set.reps)")
                                            .monospacedDigit()
                                            .foregroundStyle(Theme.ink)
                                        Image(systemName: "pencil").font(.caption).foregroundStyle(Theme.muted)
                                    }
                                }
                            }
                        } label: {
                            LabeledContent(exercise.name) {
                                Text(session.logs[exerciseIndex].map { "\($0.reps)" }.joined(separator: ", "))
                                    .monospacedDigit()
                            }
                        }
                    }
                } header: {
                    Text("Your sets")
                } footer: {
                    Text("Tap a set to fix a typo before saving.")
                }
                .listRowBackground(Theme.raised)
            }

            if !bests.isEmpty {
                Section("Bests today") {
                    ForEach(bests, id: \.self) { Text($0).foregroundStyle(Theme.rust) }
                }
                .listRowBackground(Theme.raised)
            }

            let changes = order.compactMap { exercise -> (String, String)? in
                guard let outcome = preview.outcomes[exercise.id] else { return nil }
                // Accessory weight lowered partway through: next time starts at
                // the lower weight (PROGRAM 5), so say why.
                if exercise.kind == .accessory,
                    let entry = log.exercises.first(where: { $0.exerciseID == exercise.id }),
                    ProgramState.droppedMidExercise(entry),
                    let next = preview.state.lifts[exercise.id]?.workingWeight
                {
                    let verb = next < (entry.sets.first?.weight ?? next) ? "Down to" : "Stays at"
                    return (exercise.name, "\(verb) \(Format.weight(next, bodyweight: exercise.isBodyweight)) · you dropped weight mid-exercise")
                }
                return describe(outcome, exercise: exercise).map { (exercise.name, $0) }
            }
            if !changes.isEmpty {
                Section("Next time") {
                    ForEach(changes, id: \.0) { name, text in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(name)
                            Text(text).font(.subheadline).foregroundStyle(text.hasPrefix("Up") ? Theme.rust : Theme.muted)
                        }
                    }
                }
                .listRowBackground(Theme.raised)
            }

            Section("Note") {
                TextField("How it felt, anything else you did…", text: $note, axis: .vertical)
                    .lineLimit(2...5)
            }
            .listRowBackground(Theme.raised)

            Section {
                LabeledContent("Next workout", value: preview.state.next.rawValue)
                Button("Save workout") {
                    store.complete(log, note: note, endedEarly: session.endedEarly, date: session.startedAt)
                    onDone()
                }
                .frame(maxWidth: .infinity)
                Button("Discard workout", role: .destructive) { confirmingDiscard = true }
                    .frame(maxWidth: .infinity)
            }
            .listRowBackground(Theme.raised)
        }
        .paperBackground()
        .tint(Theme.ink)
        .confirmationDialog("Discard this workout?", isPresented: $confirmingDiscard, titleVisibility: .visible) {
            Button("Discard", role: .destructive) {
                store.discardSavedWorkout()
                onDone()
            }
        } message: {
            Text("Nothing from this session will be saved, and the rotation won't advance.")
        }
        .navigationTitle("Review")
        .sheet(item: $editing) { ref in
            if session.logs[ref.exerciseIndex].indices.contains(ref.setIndex) {
                SetEditor(
                    exercise: session.plan.exercises[ref.exerciseIndex].exercise, setNumber: ref.setIndex + 1,
                    set: session.logs[ref.exerciseIndex][ref.setIndex],
                    onSave: { session.editSet(exerciseIndex: ref.exerciseIndex, setIndex: ref.setIndex, weight: $0, reps: $1) },
                    onDelete: { session.deleteSet(exerciseIndex: ref.exerciseIndex, setIndex: ref.setIndex) })
            }
        }
        .onAppear {
            bests = computeBests()
            suggestion = store.usualSuggestion(for: session.sessionLog())
        }
    }

    private func binding(for id: ExerciseID) -> Binding<Bool> {
        Binding(get: { counted[id] ?? true }, set: { counted[id] = $0 })
    }

    /// "decline curls", "hanging leg raises": lowercase plural for a sentence.
    private func plural(_ name: String) -> String {
        let lower = name.prefix(1).lowercased() + name.dropFirst()
        return lower.hasSuffix("s") ? lower : lower + "s"
    }

    private func name(_ id: ExerciseID) -> String { store.settings.exercise(id)?.name ?? id.rawValue }

    /// AMRAP sets that beat the previous best at that weight. Computed once,
    /// before saving, so this session doesn't compare against itself.
    private func computeBests() -> [String] {
        session.plan.exercises.enumerated().compactMap { index, planned in
            guard planned.exercise.kind == .main, let amrap = session.logs[index].last,
                session.logs[index].count == planned.sets.count
            else { return nil }
            let previous = store.bestReps(planned.exercise.id, at: amrap.weight)
            guard previous.map({ amrap.reps > $0 }) ?? false else { return nil }
            return "\(planned.exercise.name): \(amrap.reps) reps at \(Format.weight(amrap.weight))"
        }
    }

    private func describe(_ outcome: Outcome, exercise: Exercise) -> String? {
        let bw = exercise.isBodyweight
        switch outcome {
        case .increased(_, let to): return "Up to \(Format.weight(to, bodyweight: bw))"
        case .decreased(_, let to): return "Down to \(Format.weight(to, bodyweight: bw))"
        case .deloaded(_, let to): return "Deload to \(Format.weight(to))"
        case .missed(let strikes): return "Same weight · miss \(strikes) of 3"
        case .missNotCounted: return "Same weight · not counted"
        case .held, .skipped: return nil
        }
    }
}
