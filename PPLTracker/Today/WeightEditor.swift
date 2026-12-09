import SwiftUI
import PPLCore

/// Sets an exercise's working weight by hand (DESIGN 4.10), e.g. to correct a
/// mistake.
struct WeightEditor: View {
    let exercise: Exercise
    let onSave: (Double) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var weight: Double
    private let isFirstTime: Bool

    init(exercise: Exercise, initial: Double?, onSave: @escaping (Double) -> Void) {
        self.exercise = exercise
        self.onSave = onSave
        self.isFirstTime = initial == nil
        let fallback: Double = exercise.isBodyweight ? 0 : exercise.kind == .main ? 45 : 20
        _weight = State(initialValue: initial ?? fallback)
    }

    private var minimum: Double { exercise.isBodyweight ? 0 : exercise.step }

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                TypeableWeight(weight: $weight, font: Theme.serif(52), bodyweight: exercise.isBodyweight, minimum: minimum)
                HStack(spacing: 32) {
                    stepButton("minus", delta: -exercise.step)
                    stepButton("plus", delta: exercise.step)
                }
                Text("Tap the number to type it, or use \(Format.weight(exercise.step)) steps")
                    .font(.footnote)
                    .foregroundStyle(Theme.muted)
                if isFirstTime {
                    Text(FirstUse.hint(for: exercise))
                        .font(.footnote)
                        .foregroundStyle(Theme.muted)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                }
                Spacer()
            }
            .padding(.top, 32)
            .frame(maxWidth: .infinity)
            .background(Theme.paper)
            .tint(Theme.ink)
            .navigationTitle(exercise.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(weight)
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.medium])
    }

    private func stepButton(_ symbol: String, delta: Double) -> some View {
        Button {
            withAnimation { weight = max(minimum, weight + delta) }
        } label: {
            Image(systemName: symbol)
        }
        .buttonStyle(StepButtonStyle(size: 60))
        .accessibilityLabel(delta > 0 ? "Add \(Format.weight(delta))" : "Remove \(Format.weight(-delta))")
    }
}
