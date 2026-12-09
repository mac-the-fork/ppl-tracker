import SwiftUI
import PPLCore

/// Pick a different exercise for a slot (PROGRAM 13). Tapping an option uses
/// it for today (or the next workout, from Today) and closes the sheet.
/// Making one the usual is an explicit action in each option's ••• menu.
struct SwapSheet: View {
    let slot: Slot
    /// The exercise currently in the slot for this workout.
    let current: ExerciseID
    let onChoose: (Exercise) -> Void

    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var addingVariation = false
    @State private var guideFor: Exercise?
    @State private var actionsFor: Exercise?

    var body: some View {
        let usual = store.usual(for: slot)
        NavigationStack {
            PaperList {
                Section {
                    ForEach(store.orderedOptions(for: slot)) { option in
                        // Plain buttons only: a Menu inside a list row swallowed
                        // the row's taps in testing.
                        HStack(spacing: 8) {
                            row(option, isUsual: option.id == usual.id)
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    onChoose(option)
                                    dismiss()
                                }
                            Image(systemName: "ellipsis")
                                .foregroundStyle(Theme.muted)
                                .frame(width: 36, height: 36)
                                .contentShape(Rectangle())
                                .onTapGesture { actionsFor = option }
                                .accessibilityAddTraits(.isButton)
                                .accessibilityLabel("More for \(option.name)")
                        }
                        .accessibilityElement(children: .contain)
                    }
                } footer: {
                    Text("Each one keeps its own weight and progress.")
                }
                Section {
                    Button("Add a variation", systemImage: "plus") { addingVariation = true }
                }
            }
            .navigationTitle("Swap \(slot.defaultExercise.name.lowercased())")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
            // Pushed inside this sheet: a second stacked sheet didn't take input.
            .navigationDestination(isPresented: $addingVariation) {
                AddVariationForm(slot: slot) { added in
                    onChoose(added)
                    dismiss()
                }
            }
            .confirmationDialog(
                actionsFor?.name ?? "",
                isPresented: Binding(get: { actionsFor != nil }, set: { if !$0 { actionsFor = nil } }),
                titleVisibility: .visible,
                presenting: actionsFor
            ) { option in
                if option.id != usual.id {
                    Button("Make it my usual") { store.setDefault(option.id, forSlot: slot.key) }
                }
                Button("How to do it") { guideFor = option }
            }
            .navigationDestination(item: $guideFor) { exercise in
                GuideSheet(exercise: exercise, basedOn: slot.defaultExercise, embedded: true)
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func row(_ option: Exercise, isUsual: Bool) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(option.name)
                if let detail = detail(option, isUsual: isUsual) {
                    Text(detail).font(.caption).foregroundStyle(Theme.muted)
                }
            }
            Spacer()
            if let weight = store.state.lifts[option.id]?.workingWeight {
                Text(Format.weight(weight, bodyweight: option.isBodyweight)).font(Theme.serif(16)).monospacedDigit()
            } else {
                Text("New").font(.caption).foregroundStyle(Theme.muted)
            }
            if option.id == current {
                Image(systemName: "checkmark").foregroundStyle(Theme.ink)
            }
        }
        .contentShape(Rectangle())
    }

    private func detail(_ option: Exercise, isUsual: Bool) -> String? {
        if isUsual { return "Your usual" }
        let variation = option.id.rawValue.hasPrefix("custom_")
        if let last = store.lastUsed(option.id) {
            let when = last.formatted(.relative(presentation: .named))
            return variation ? "Your variation · \(when)" : "Last done \(when)"
        }
        return variation ? "Your variation" : nil
    }
}

/// Name a variation of a slot's exercise, e.g. "Decline curl".
private struct AddVariationForm: View {
    let slot: Slot
    let onAdded: (Exercise) -> Void

    @Environment(AppStore.self) private var store
    @State private var name = ""
    @State private var bodyweight: Bool

    init(slot: Slot, onAdded: @escaping (Exercise) -> Void) {
        self.slot = slot
        self.onAdded = onAdded
        _bodyweight = State(initialValue: slot.defaultExercise.isBodyweight)
    }

    var body: some View {
        PaperForm {
            Section {
                TextField("Decline curl", text: $name)
                    .textInputAutocapitalization(.sentences)
            } header: {
                Text("Name")
            } footer: {
                Text("A variation of \(slot.defaultExercise.name.lowercased()). Same sets and reps (\(slot.scheme)), with its own weight and progress. Add your own cues in its guide.")
            }
            Section {
                Toggle("Bodyweight exercise", isOn: $bodyweight)
            } footer: {
                Text(bodyweight ? "Logged as bodyweight plus any added weight." : "Logged with a weight, like the original.")
            }
        }
        .navigationTitle("New variation")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Add") {
                    let variation = CustomExercise(
                        name: name.trimmingCharacters(in: .whitespaces), slotKey: slot.key, isBodyweight: bodyweight)
                    if let exercise = store.addVariation(variation) { onAdded(exercise) }
                }
                .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }
}
