import SwiftUI
import PPLCore

/// The whole workout at a glance, opened from the title (PROGRAM 12). Drag
/// ≡ to change the order, e.g. when a machine is taken.
struct FullWorkoutSheet: View {
    let session: WorkoutSession
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let blocks = Dictionary(uniqueKeysWithValues: session.plan.blocks().map { ($0[0], $0) })
        let fixed = session.order.filter { !session.canMove(block: $0) && !isSkipped(blocks[$0]!) }
        let movable = session.order.filter { session.canMove(block: $0) }
        let skippedBlocks = session.order.filter { !session.canMove(block: $0) && isSkipped(blocks[$0]!) }

        NavigationStack {
            List {
                Section {
                    ForEach(fixed, id: \.self) { start in row(blocks[start]!) }
                }
                Section {
                    ForEach(movable, id: \.self) { start in row(blocks[start]!) }
                        .onMove { from, to in
                            var items = movable
                            items.move(fromOffsets: from, toOffset: to)
                            session.reorder(movable: items)
                        }
                } footer: {
                    if movable.count > 1 {
                        Text("Drag ≡ to change the order, e.g. if a machine is taken.")
                    }
                }
                if !skippedBlocks.isEmpty {
                    Section {
                        ForEach(skippedBlocks, id: \.self) { start in row(blocks[start]!) }
                    }
                }
            }
            // Rebuilt after each move: List otherwise drops a divider.
            .id(session.order)
            // Always in edit mode so the ≡ handles show without an Edit button.
            .environment(\.editMode, .constant(.active))
            .listRowBackground(Theme.raised)
            .paperBackground()
            .tint(Theme.ink)
            .navigationTitle(session.plan.workout.rawValue)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }

    private func isSkipped(_ block: [Int]) -> Bool {
        block.allSatisfy { session.skipped.contains($0) }
    }

    private func isFinished(_ index: Int) -> Bool {
        session.logs[index].count >= session.plan.exercises[index].sets.count
    }

    private func row(_ block: [Int]) -> some View {
        let isNow = session.phase != .finished && session.currentStep.map { block.contains($0.exerciseIndex) } == true
        let done = block.allSatisfy(isFinished)
        return HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 6) {
                if isNow {
                    Text("Now").font(.caption).foregroundStyle(Theme.muted)
                }
                if block.count > 1 {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.triangle.2.circlepath")
                        Text("Superset")
                    }
                    .font(.caption)
                    .foregroundStyle(Theme.ink)
                }
                ForEach(block, id: \.self) { index in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(session.plan.exercises[index].exercise.name).font(Theme.serif(17))
                        Text(detail(index)).font(.caption).foregroundStyle(Theme.muted).monospacedDigit()
                    }
                }
            }
            .opacity(isSkipped(block) ? 0.5 : 1)
            Spacer(minLength: 0)
            if done {
                Image(systemName: "checkmark").font(.subheadline).foregroundStyle(Theme.muted)
            }
        }
        .padding(.vertical, 4)
        .overlay(alignment: .leading) {
            if block.count > 1 {
                Rectangle().fill(Theme.ink).frame(width: 2).padding(.vertical, 4).offset(x: -10)
            }
        }
        .listRowBackground(Theme.raised)
        .moveDisabled(!session.canMove(block: block[0]))
    }

    /// "100 kg · 5, 5, 5, 5, 8", "3 × 8–12 · 35 kg" or "Skipped".
    private func detail(_ index: Int) -> String {
        let planned = session.plan.exercises[index]
        let bodyweight = planned.exercise.isBodyweight
        let logs = session.logs[index]
        if session.skipped.contains(index) {
            return logs.isEmpty ? "Skipped" : "Skipped after \(logs.count) of \(planned.sets.count) sets"
        }
        if let first = logs.first {
            var text = "\(Format.weight(first.weight, bodyweight: bodyweight)) · \(logs.map { "\($0.reps)" }.joined(separator: ", "))"
            if logs.count < planned.sets.count { text += " · \(logs.count) of \(planned.sets.count) sets" }
            return text
        }
        if let weight = planned.sets.first?.weight {
            return "\(planned.slot.scheme) · \(Format.weight(weight, bodyweight: bodyweight))"
        }
        return planned.slot.scheme
    }
}
