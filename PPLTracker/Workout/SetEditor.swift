import SwiftUI
import PPLCore

/// Fix a logged set: weight, reps, or delete it (DESIGN 4.5). Used from the
/// rest screen (the set just logged) and from Review.
struct SetEditor: View {
    let exercise: Exercise
    let setNumber: Int
    let onSave: (Double, Int) -> Void
    let onDelete: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var weight: Double
    @State private var reps: Int

    init(exercise: Exercise, setNumber: Int, set: LoggedSet,
         onSave: @escaping (Double, Int) -> Void, onDelete: @escaping () -> Void) {
        self.exercise = exercise
        self.setNumber = setNumber
        self.onSave = onSave
        self.onDelete = onDelete
        _weight = State(initialValue: set.weight)
        _reps = State(initialValue: set.reps)
    }

    var body: some View {
        let minimum = exercise.isBodyweight ? 0 : exercise.step
        NavigationStack {
            VStack(spacing: 18) {
                HStack(spacing: 16) {
                    stepButton("minus") { weight = max(minimum, weight - exercise.step) }
                    TypeableWeight(weight: $weight, font: Theme.serif(44), bodyweight: exercise.isBodyweight, minimum: minimum)
                        .frame(maxWidth: .infinity)
                    stepButton("plus") { weight += exercise.step }
                }
                HStack(spacing: 16) {
                    stepButton("minus") { reps = max(0, reps - 1) }
                    Text("× \(reps)").font(Theme.serif(34)).monospacedDigit().frame(maxWidth: .infinity)
                    stepButton("plus") { reps += 1 }
                }
                Spacer(minLength: 0)
                Button("Delete this set", role: .destructive) {
                    dismissKeyboard()
                    onDelete()
                    dismiss()
                }
                .font(.subheadline)
            }
            .padding()
            .padding(.top, 8)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.paper)
            .tint(Theme.ink)
            .navigationTitle("\(exercise.name), set \(setNumber)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        dismissKeyboard()
                        onSave(weight, reps)
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.medium])
    }

    private func stepButton(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: symbol) }
            .buttonStyle(StepButtonStyle())
            .accessibilityLabel(symbol == "plus" ? "Increase" : "Decrease")
    }
}
