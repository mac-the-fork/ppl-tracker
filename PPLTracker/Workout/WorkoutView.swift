import Combine
import SwiftUI
import PPLCore

/// The workout flow: focused logging (DESIGN 4.3), rest (4.4), then finish (4.6).
struct WorkoutView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var session: WorkoutSession
    @State private var now = Date()
    @State private var confirmingEnd = false
    @State private var showingFullWorkout = false
    /// Sheets opened from the rest screen. Held here, not in RestView, so they
    /// stay open when the rest timer runs out.
    @State private var restGuide: IndexItem?
    @State private var restEdit: SetRef?
    @State private var cues = RestCuePlayer()

    private let ticker = Timer.publish(every: 0.25, on: .main, in: .common).autoconnect()

    var body: some View {
        NavigationStack {
            Group {
                switch session.phase {
                case .lifting:
                    LiftingView(session: session)
                case .resting(let endsAt, let total):
                    RestView(session: session, endsAt: endsAt, total: total, now: now,
                             showGuide: { restGuide = IndexItem(id: $0) }, editSet: { restEdit = $0 })
                case .finished:
                    FinishView(session: session) { dismiss() }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.paper)
            .toolbar {
                if session.phase != .finished {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("End") { confirmingEnd = true }
                    }
                    ToolbarItem(placement: .principal) {
                        // Opens the full workout, where the order can change (PROGRAM 12).
                        Button { showingFullWorkout = true } label: {
                            HStack(spacing: 4) {
                                Text("\(session.plan.workout.rawValue) · \(session.exerciseNumber) of \(session.plan.exercises.count)")
                                Image(systemName: "chevron.down").font(.caption2)
                            }
                            .font(.subheadline)
                            .foregroundStyle(Theme.muted)
                        }
                        .accessibilityHint("Shows the full workout")
                    }
                    ToolbarItem(placement: .primaryAction) {
                        Menu {
                            Button("Skip exercise", systemImage: "forward") { session.skipExercise() }
                        } label: {
                            Image(systemName: "ellipsis")
                        }
                        .accessibilityLabel("More")
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showingFullWorkout) { FullWorkoutSheet(session: session) }
            .sheet(item: $restGuide) { item in
                let planned = session.plan.exercises[item.id]
                GuideSheet(exercise: planned.exercise, basedOn: planned.slot.defaultExercise)
                    // Half height keeps the countdown in view; drag up for more.
                    .presentationDetents([.medium, .large])
            }
            .sheet(item: $restEdit) { ref in
                if session.logs[ref.exerciseIndex].indices.contains(ref.setIndex) {
                    SetEditor(
                        exercise: session.plan.exercises[ref.exerciseIndex].exercise, setNumber: ref.setIndex + 1,
                        set: session.logs[ref.exerciseIndex][ref.setIndex],
                        onSave: { session.editSet(exerciseIndex: ref.exerciseIndex, setIndex: ref.setIndex, weight: $0, reps: $1) },
                        onDelete: { session.deleteSet(exerciseIndex: ref.exerciseIndex, setIndex: ref.setIndex) })
                }
            }
            .confirmationDialog("End this workout?", isPresented: $confirmingEnd, titleVisibility: .visible) {
                Button("End and review") { session.finish() }
                Button("Keep going", role: .cancel) {}
            } message: {
                Text("Logged sets still count. Skipped exercises keep their weight.")
            }
        }
        .interactiveDismissDisabled()
        .onReceive(ticker) { date in
            now = date
            if let cue = session.tick(now: date) { cues.play(cue) }
        }
        .onChange(of: session.phase) { _, phase in
            if case .resting(let endsAt, _) = phase {
                RestNotifier.schedule(at: endsAt, body: upNextText)
            } else {
                RestNotifier.cancel()
            }
        }
        // Reordering, swapping or fixing a set during rest changes what's next
        // without changing the phase.
        .onChange(of: upNextText) { _, text in
            if case .resting(let endsAt, _) = session.phase {
                RestNotifier.schedule(at: endsAt, body: text)
            }
        }
        .task { await RestNotifier.requestPermission() }
    }

    private var upNextText: String {
        guard let planned = session.current, let step = session.currentStep else { return "Time for your next set." }
        return "Next: \(planned.exercise.name), set \(step.setIndex + 1) · \(Format.weight(session.weight, bodyweight: planned.exercise.isBodyweight))"
    }
}

// MARK: - Lifting

private struct LiftingView: View {
    @Environment(AppStore.self) private var store
    @Bindable var session: WorkoutSession
    @State private var showingWarmup = true
    @State private var showingGuide = false
    @State private var swapping = false

    var body: some View {
        if let planned = session.current, let set = session.currentSet, let step = session.currentStep {
            VStack(spacing: 20) {
                VStack(spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        let canSwap = session.canSwap(step.exerciseIndex)
                        // Tap the name to swap (PROGRAM 13), before the first set.
                        Button { swapping = true } label: {
                            HStack(alignment: .firstTextBaseline, spacing: 4) {
                                Text(planned.exercise.name)
                                    .font(Theme.serif(30))
                                    .multilineTextAlignment(.center)
                                if canSwap {
                                    Image(systemName: "chevron.down").font(.subheadline).foregroundStyle(Theme.muted)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                        .disabled(!canSwap)
                        .accessibilityHint(canSwap ? "Swap for a different exercise" : "")
                        Button { showingGuide = true } label: {
                            Image(systemName: "info.circle").font(.title3).foregroundStyle(Theme.muted)
                        }
                        .accessibilityLabel("How to do \(planned.exercise.name)")
                    }
                    Text(subtitle(planned: planned, isAMRAP: set.prescription.isAMRAP))
                        .font(.subheadline)
                        .foregroundStyle(Theme.muted)
                    if planned.slot.supersetGroup != nil {
                        let partner = session.supersetPartner(after: step.exerciseIndex)
                        SupersetLabel(partner.map { "Superset · next: \($0.exercise.name.lowercased()), no rest" } ?? "Superset · then rest")
                            .padding(.top, 2)
                    }
                    let usual = store.usual(for: planned.slot)
                    if planned.slot.isSwappable, planned.exercise.id != usual.id {
                        HStack(spacing: 4) {
                            Text("Swapped for today from \(usual.name.lowercased())")
                                .foregroundStyle(Theme.muted)
                            if session.canSwap(step.exerciseIndex) {
                                Text("·").foregroundStyle(Theme.muted)
                                Button("Undo") { session.swap(step.exerciseIndex, to: store.planned(usual, in: planned.slot), usual: usual.id) }
                                    .underline()
                                    .foregroundStyle(Theme.ink)
                            }
                        }
                        .font(.caption)
                        .padding(.top, 2)
                    }
                }
                .padding(.top, 8)

                if planned.exercise.kind == .accessory && planned.needsWeight && session.isFirstSetOfExercise {
                    Text(FirstUse.hint(for: planned.exercise, slot: planned.slot))
                        .font(.footnote)
                        .foregroundStyle(Theme.muted)
                        .multilineTextAlignment(.center)
                }

                if planned.exercise.kind == .main && session.isFirstSetOfExercise {
                    WarmupCard(exercise: planned.exercise, weight: session.weight, expanded: $showingWarmup)
                }

                if set.prescription.isAMRAP {
                    AMRAPEntry(session: session, exercise: planned.exercise)
                } else {
                    StandardEntry(session: session, exercise: planned.exercise)
                }

                SetDots(total: planned.sets.count, current: step.setIndex)

                if planned.exercise.kind == .accessory {
                    Text("\(planned.slot.repRange.upperBound) on every set and the weight goes up")
                        .font(.caption)
                        .foregroundStyle(Theme.muted)
                }

                Spacer(minLength: 0)

                Button {
                    dismissKeyboard()
                    session.logSet()
                } label: {
                    Text("Log set")
                }
                .buttonStyle(InkButtonStyle())
            }
            .padding()
            .sheet(isPresented: $swapping) {
                SwapSheet(slot: planned.slot, current: planned.exercise.id) { exercise in
                    session.swap(step.exerciseIndex, to: store.planned(exercise, in: planned.slot), usual: store.usual(for: planned.slot).id)
                }
            }
            .sheet(isPresented: $showingGuide) {
                GuideSheet(exercise: planned.exercise, basedOn: planned.slot.defaultExercise)
            }
        }
    }

    private func subtitle(planned: PlannedExercise, isAMRAP: Bool) -> String {
        guard isAMRAP else { return planned.slot.scheme }
        if planned.sets.count == 1 {
            return "One heavy set · the program keeps deadlift volume low"
        }
        return "Last set · as many clean reps as you can"
    }
}

private struct StandardEntry: View {
    @Bindable var session: WorkoutSession
    let exercise: Exercise

    var body: some View {
        VStack(spacing: 12) {
            let minimum = exercise.isBodyweight ? 0 : exercise.step
            Stepped(
                label: "weight",
                minus: { session.weight = max(minimum, session.weight - exercise.step) },
                plus: { session.weight += exercise.step }
            ) {
                TypeableWeight(weight: $session.weight, font: Theme.serif(52), bodyweight: exercise.isBodyweight, minimum: minimum)
            }
            Stepped(
                value: "× \(session.reps)",
                font: Theme.serif(36),
                label: "reps",
                minus: { session.reps = max(0, session.reps - 1) },
                plus: { session.reps += 1 })
        }
    }
}

private struct AMRAPEntry: View {
    @Environment(AppStore.self) private var store
    @Bindable var session: WorkoutSession
    let exercise: Exercise

    var body: some View {
        let best = store.bestReps(exercise.id, at: session.weight)
        VStack(spacing: 12) {
            Stepped(
                value: "\(session.reps)",
                font: Theme.serif(76),
                label: "reps",
                minus: { session.reps = max(0, session.reps - 1) },
                plus: { session.reps += 1 })
            Text(bestLine(best: best))
                .font(.subheadline)
                .foregroundStyle(best.map { session.reps > $0 } ?? false ? Theme.rust : Theme.muted)
                .multilineTextAlignment(.center)
            Text("Stop when the next rep would break form, not at failure.")
                .font(.caption)
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
            Stepped(
                label: "weight",
                minus: { session.weight = max(exercise.step, session.weight - exercise.step) },
                plus: { session.weight += exercise.step }
            ) {
                TypeableWeight(weight: $session.weight, font: Theme.serif(24), minimum: exercise.step)
            }
        }
    }

    private func bestLine(best: Int?) -> String {
        let weight = Format.weight(session.weight)
        guard let best else { return "Clean reps only · first time at \(weight)" }
        if session.reps > best { return "Clean reps only · new best at \(weight)" }
        return "Clean reps only · \(best + 1) beats your best at \(weight)"
    }
}

/// − [center] + row. The center is plain text for reps, or a typeable
/// weight.
private struct Stepped<Center: View>: View {
    let label: String
    let minus: () -> Void
    let plus: () -> Void
    let center: Center

    init(label: String, minus: @escaping () -> Void, plus: @escaping () -> Void, @ViewBuilder center: () -> Center) {
        self.label = label
        self.minus = minus
        self.plus = plus
        self.center = center()
    }

    var body: some View {
        HStack(spacing: 16) {
            stepButton("minus", action: minus, a11y: "Decrease \(label)")
            center.frame(maxWidth: .infinity)
            stepButton("plus", action: plus, a11y: "Increase \(label)")
        }
    }

    private func stepButton(_ symbol: String, action: @escaping () -> Void, a11y: String) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
        }
        .buttonStyle(StepButtonStyle())
        .accessibilityLabel(a11y)
    }
}

extension Stepped where Center == ValueText {
    init(value: String, font: Font, label: String, minus: @escaping () -> Void, plus: @escaping () -> Void) {
        self.init(label: label, minus: minus, plus: plus) { ValueText(value: value, font: font) }
    }
}

private struct ValueText: View {
    let value: String
    let font: Font

    var body: some View {
        Text(value).font(font).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
    }
}

private struct WarmupCard: View {
    let exercise: Exercise
    let weight: Double
    @Binding var expanded: Bool

    var body: some View {
        let ramp = Warmup.ramp(for: exercise, workingWeight: weight, unit: Format.unit)
        if !ramp.isEmpty {
            DisclosureGroup(isExpanded: $expanded) {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(ramp, id: \.weight) { set in
                        Text("\(Format.weight(set.weight)) × \(set.reps)").font(Theme.serif(17)).monospacedDigit()
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 6)
            } label: {
                Text("Warm-up").foregroundStyle(Theme.muted)
            }
            .tint(Theme.ink)
            .paperCard()
        }
    }
}

private struct SetDots: View {
    let total: Int
    let current: Int

    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<total, id: \.self) { i in
                Circle()
                    .fill(i < current ? Theme.ink : Color.clear)
                    .strokeBorder(i <= current ? Theme.ink : Theme.rule, lineWidth: 1.5)
                    .frame(width: 10, height: 10)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Set \(current + 1) of \(total)")
    }
}
