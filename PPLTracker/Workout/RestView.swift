import SwiftUI
import PPLCore

/// DESIGN 4.4: countdown, adjustments, what was just logged, and what's next.
struct RestView: View {
    @Environment(AppStore.self) private var store
    let session: WorkoutSession
    let endsAt: Date
    let total: TimeInterval
    let now: Date
    /// Opens the guide for an exercise index (DESIGN 4.4).
    let showGuide: (Int) -> Void
    /// Opens the editor for a logged set (DESIGN 4.5).
    let editSet: (SetRef) -> Void

    var body: some View {
        let remaining = max(0, endsAt.timeIntervalSince(now))
        VStack(spacing: 24) {
            VStack(spacing: 8) {
                Text("Rest").foregroundStyle(Theme.muted)
                Text(Format.duration(remaining))
                    .font(Theme.serif(84))
                    .monospacedDigit()
                    .contentTransition(.numericText(countsDown: true))
                ProgressView(value: total - remaining, total: total)
                    .tint(Theme.ink)
                HStack(spacing: 10) {
                    Button("−15 s") { session.adjustRest(by: -15) }
                    Button("+15 s") { session.adjustRest(by: 15) }
                    Button("Skip rest") { session.endRest() }
                }
                .buttonStyle(OutlineButtonStyle())
                Label("Chime at 0:15 and 0:00", systemImage: "headphones")
                    .font(.footnote)
                    .foregroundStyle(Theme.muted)
            }
            .padding(.top, 24)

            if let last = session.lastLogged {
                let exercise = session.plan.exercises[last.exerciseIndex]
                VStack(spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("Logged \(Format.weight(last.set.weight, bodyweight: exercise.exercise.isBodyweight)) × \(last.set.reps)")
                            .font(Theme.serif(19))
                        // Fix a typo right after logging (DESIGN 4.5).
                        Button("Edit") {
                            editSet(SetRef(exerciseIndex: last.exerciseIndex, setIndex: session.logs[last.exerciseIndex].count - 1))
                        }
                        .font(.subheadline)
                        .underline()
                        .foregroundStyle(Theme.ink)
                    }
                    let note = context(for: exercise, set: last.set)
                    Text(note)
                        .font(.subheadline)
                        .foregroundStyle(note == "Top of the range" ? Theme.rust : Theme.muted)
                        .multilineTextAlignment(.center)
                }
            }

            Spacer(minLength: 0)

            if let next = session.current, let step = session.currentStep,
                step.setIndex == 0, session.logs[step.exerciseIndex].isEmpty,
                let partner = session.supersetPartner(after: step.exerciseIndex)
            {
                // A superset is next: set up both stations now (PROGRAM 7).
                VStack(alignment: .leading, spacing: 4) {
                    SupersetLabel("Superset next · set up both")
                    ForEach([step.exerciseIndex, step.exerciseIndex + 1], id: \.self) { index in
                        let planned = index == step.exerciseIndex ? next : partner
                        Button { showGuide(index) } label: {
                            HStack(alignment: .firstTextBaseline) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(planned.exercise.name).font(Theme.serif(18))
                                        .multilineTextAlignment(.leading)
                                    let weight = planned.sets.first?.weight.map { Format.weight($0, bodyweight: planned.exercise.isBodyweight) } ?? "Set weight"
                                    Text("\(weight) · \(planned.slot.scheme)")
                                        .font(.subheadline)
                                        .monospacedDigit()
                                        .foregroundStyle(Theme.muted)
                                }
                                Spacer()
                                Image(systemName: "info.circle").foregroundStyle(Theme.muted)
                            }
                            .padding(.vertical, 2)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("Shows how to do it")
                    }
                    Text("No rest between, rest after both")
                        .font(.caption)
                        .foregroundStyle(Theme.muted)
                }
                .paperCard(padding: 14, emphasized: true)
            } else if let next = session.current, let step = session.currentStep {
                let isNewExercise = step.setIndex == 0 && session.logs[step.exerciseIndex].isEmpty
                Button { showGuide(step.exerciseIndex) } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Up next").font(.caption).foregroundStyle(Theme.muted)
                        HStack(alignment: .firstTextBaseline) {
                            Text(isNewExercise ? next.exercise.name : "\(next.exercise.name), set \(step.setIndex + 1)")
                                .font(Theme.serif(20))
                                .multilineTextAlignment(.leading)
                            Spacer()
                            Image(systemName: "info.circle").foregroundStyle(Theme.muted)
                        }
                        Text(isNewExercise
                             ? "Load \(Format.weight(session.weight, bodyweight: next.exercise.isBodyweight)) · \(next.slot.scheme)"
                             : "\(Format.weight(session.weight, bodyweight: next.exercise.isBodyweight)) × \(session.reps)")
                            .foregroundStyle(Theme.muted)
                    }
                    .paperCard(padding: 14)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Shows how to do it")
            }
        }
        .padding()
    }

    /// One line of context about the set just logged.
    private func context(for planned: PlannedExercise, set: LoggedSet) -> String {
        if planned.exercise.kind == .main {
            if set.reps < 5 { return "Under 5 reps. You'll be asked if this miss counts." }
            return "On track"
        }
        let range = planned.slot.repRange
        if set.reps >= range.upperBound { return "Top of the range" }
        if set.reps < range.lowerBound { return "Below the range" }
        let short = range.upperBound - set.reps
        return "\(short) short of the top of the range"
    }
}
