import Charts
import SwiftUI
import PPLCore

/// DESIGN 4.2, in the Paper and ink style.
struct TodayView: View {
    @Environment(AppStore.self) private var store
    @State private var editing: Exercise?
    @State private var workout: WorkoutSession?
    @State private var staleWorkout: WorkoutSnapshot?
    @State private var checkedSavedWorkout = false
    @State private var showingStartingWeights = false
    /// A main lift that needs its starting weight found.
    @State private var findingStart: Exercise?
    /// Start the workout as soon as the starting-weight sheet closes.
    @State private var startAfterSetup = false
    @State private var showingSettings = false
    @State private var guideSlot: SlotItem?
    @State private var swapSlot: SlotItem?
    /// The exercise whose ••• action sheet is showing.
    @State private var actionsFor: PlannedExercise?
    /// A rotation box that was tapped: how it went, or the plan.
    @State private var peek: WorkoutPeek?

    var body: some View {
        let plan = store.nextPlan
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(Date.now.formatted(.dateTime.weekday(.wide).month().day()))
                            .font(.caption)
                            .foregroundStyle(Theme.muted)
                        Text(plan.workout.rawValue).font(Theme.serif(34))
                    }

                    RotationTrack(next: store.state.next) { workout, isDone in
                        peek = WorkoutPeek(workout: workout, isDone: isDone)
                    }

                    let unset = mainLifts.filter { store.state.lifts[$0.id] == nil }
                    if !unset.isEmpty {
                        Button { showingStartingWeights = true } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Set starting weights")
                                    Text("Find a start for each main lift").font(.caption).foregroundStyle(Theme.muted)
                                }
                                Spacer()
                                Text("\(mainLifts.count - unset.count) of \(mainLifts.count)").foregroundStyle(Theme.muted)
                                Image(systemName: "chevron.right").font(.caption).foregroundStyle(Theme.muted)
                            }
                            .paperCard()
                        }
                        .buttonStyle(.plain)
                    }

                    Button("Start workout") {
                        // Never silently replace an unfinished workout.
                        if let saved = store.savedWorkout() {
                            staleWorkout = saved
                        } else if let main = plan.mainLift, main.needsWeight {
                            // Find today's main-lift weight first, then start.
                            startAfterSetup = true
                            findingStart = main.exercise
                        } else {
                            workout = store.startWorkout()
                        }
                    }
                    .buttonStyle(InkButtonStyle())

                    if let main = plan.mainLift {
                        Button {
                            if main.needsWeight { findingStart = main.exercise } else { editing = main.exercise }
                        } label: {
                            MainLiftHero(planned: main)
                        }
                        .buttonStyle(.plain)
                        .overlay(alignment: .topTrailing) {
                            Button { actionsFor = main } label: { MoreDots() }
                                .buttonStyle(.plain)
                                .padding(6)
                        }
                    }

                    SectionLabel("Accessories")
                    VStack(spacing: 0) {
                        let accessories = plan.exercises.filter { $0.exercise.kind == .accessory }
                        ForEach(Array(accessories.enumerated()), id: \.element.exercise.id) { index, planned in
                            let group = planned.slot.supersetGroup
                            let startsGroup = group != nil && (index == 0 || accessories[index - 1].slot.supersetGroup != group)
                            if index > 0 { Divider().overlay(Theme.hairline) }
                            if startsGroup { SupersetHeader() }
                            let nextOnly = store.pendingSwaps[planned.slot.key] == planned.exercise.id
                            HStack(spacing: 0) {
                                Button { editing = planned.exercise } label: {
                                    AccessoryRow(planned: planned, nextOnly: nextOnly)
                                        // Swipe left is a shortcut for Swap; ••• always works too.
                                        // On the row content only: on the button it blocked the menus.
                                        .swipeLeft { swapSlot = SlotItem(id: planned.slot.key) }
                                }
                                .buttonStyle(.plain)
                                // A plain button + action sheet: Menus near the floating
                                // tab bar missed taps in testing; buttons don't.
                                Button { actionsFor = planned } label: { MoreDots() }
                                    .buttonStyle(.plain)
                                    .padding(.trailing, 4)
                            }
                            .background(nextOnly ? Theme.hairline.opacity(0.6) : .clear)
                            .supersetBar(group != nil)
                        }
                    }
                    .paperCard(padding: 0)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .background(Theme.paper)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Settings", systemImage: "gearshape") { showingSettings = true }
                }
            }
            .sheet(isPresented: $showingSettings) { SettingsView() }
            .navigationDestination(item: $peek) { peek in
                if peek.isDone {
                    PastWorkoutView(workout: peek.workout, record: store.latestSession(of: peek.workout))
                } else {
                    PlannedWorkoutView(plan: store.state.plan(peek.workout, settings: store.settings))
                }
            }
            .confirmationDialog(
                actionsFor?.exercise.name ?? "",
                isPresented: Binding(get: { actionsFor != nil }, set: { if !$0 { actionsFor = nil } }),
                titleVisibility: .visible,
                presenting: actionsFor
            ) { planned in
                if planned.slot.isSwappable {
                    Button("Swap") { swapSlot = SlotItem(id: planned.slot.key) }
                }
                Button("How to do it") { guideSlot = SlotItem(id: planned.slot.key) }
                Button("Set weight") {
                    if planned.needsWeight && planned.exercise.kind == .main { findingStart = planned.exercise } else { editing = planned.exercise }
                }
                if store.pendingSwaps[planned.slot.key] == planned.exercise.id {
                    Button("Undo swap") { store.setPendingSwap(nil, forSlot: planned.slot.key) }
                }
            }
            .sheet(item: $guideSlot) { item in
                if let planned = store.nextPlan.exercises.first(where: { $0.slot.key == item.id }) {
                    GuideSheet(exercise: planned.exercise, basedOn: planned.slot.defaultExercise)
                }
            }
            .sheet(item: $swapSlot) { item in
                if let planned = store.nextPlan.exercises.first(where: { $0.slot.key == item.id }) {
                    SwapSheet(slot: planned.slot, current: planned.exercise.id) { exercise in
                        let isUsual = exercise.id == store.usual(for: planned.slot).id
                        store.setPendingSwap(isUsual ? nil : exercise.id, forSlot: item.id)
                    }
                }
            }
            .sheet(item: $editing) { exercise in
                WeightEditor(
                    exercise: exercise,
                    initial: store.state.lifts[exercise.id]?.workingWeight
                ) { weight in
                    store.setWorkingWeight(weight, for: exercise.id)
                }
            }
            .sheet(isPresented: $showingStartingWeights) { StartingWeightsView() }
            .sheet(item: $findingStart, onDismiss: {
                // Only start if the weight was actually saved.
                if startAfterSetup, store.nextPlan.mainLift?.needsWeight == false {
                    workout = store.startWorkout()
                }
                startAfterSetup = false
            }) { lift in
                NavigationStack {
                    FindStartingWeight(lift: lift) { findingStart = nil }
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { findingStart = nil } }
                        }
                }
            }
            .fullScreenCover(item: $workout) { session in
                WorkoutView(session: session)
            }
            .alert(
                staleTitle,
                isPresented: Binding(get: { staleWorkout != nil }, set: { if !$0 { staleWorkout = nil } })
            ) {
                Button("Review and save") {
                    if let snapshot = staleWorkout { workout = store.resume(snapshot, finished: true) }
                    staleWorkout = nil
                }
                Button("Discard", role: .destructive) {
                    store.discardSavedWorkout()
                    staleWorkout = nil
                }
                Button("Decide later", role: .cancel) { staleWorkout = nil }
            } message: {
                Text("Review it to save what you logged, or discard it.")
            }
            .onAppear(perform: checkForSavedWorkout)
        }
    }
}

extension TodayView {
    /// On launch: resume a recent unfinished workout straight away, or ask
    /// about an old one.
    private func checkForSavedWorkout() {
        guard !checkedSavedWorkout else { return }
        checkedSavedWorkout = true
        guard let snapshot = store.savedWorkout() else { return }
        if snapshot.isStale() {
            staleWorkout = snapshot
        } else {
            workout = store.resume(snapshot)
        }
    }

    private var staleTitle: String {
        guard let snapshot = staleWorkout else { return "" }
        let day = snapshot.startedAt.formatted(.dateTime.weekday(.wide).month().day())
        return "You have an unfinished \(snapshot.workout.rawValue) from \(day)"
    }
}

/// The day's main lift, outlined in ink (DESIGN 4.2): weight, scheme, a small
/// trend, change from last time, and the best reps at this weight.
private struct MainLiftHero: View {
    @Environment(AppStore.self) private var store
    let planned: PlannedExercise

    var body: some View {
        let lift = planned.exercise
        let weight = planned.sets.first?.weight
        let points = History.liftPoints(lift.id, sessions: store.sessions()).suffix(8)
        let strikes = store.state.lifts[lift.id]?.strikes ?? 0
        VStack(alignment: .leading, spacing: 6) {
            Text("Main lift · \(planned.slot.scheme)").font(.caption).foregroundStyle(Theme.muted)
            HStack(alignment: .firstTextBaseline) {
                Text(lift.name).font(Theme.serif(26))
                Spacer()
                if let weight {
                    Text(Format.weight(weight)).font(Theme.serif(30)).monospacedDigit()
                } else {
                    Text("Set weight").font(Theme.serif(22)).foregroundStyle(Theme.muted)
                }
            }
            if points.count > 1 {
                Chart(Array(points), id: \.date) {
                    LineMark(x: .value("Date", $0.date), y: .value("Weight", $0.weight))
                        .foregroundStyle(Theme.muted)
                        .lineStyle(StrokeStyle(lineWidth: 1.5))
                }
                .chartXAxis(.hidden)
                .chartYAxis(.hidden)
                .chartYScale(domain: .automatic(includesZero: false))
                .frame(height: 28)
                .accessibilityHidden(true)
            }
            HStack {
                ChangeLabel(change: planned.change)
                Spacer()
                if let weight, let best = store.bestReps(lift.id, at: weight) {
                    Text("Best at \(Format.weight(weight)): \(best)").font(.caption).foregroundStyle(Theme.muted)
                }
            }
            if strikes > 0 {
                Label("\(strikes) miss\(strikes == 1 ? "" : "es") of 3 before a deload", systemImage: "exclamationmark.circle")
                    .font(.caption)
                    .foregroundStyle(Theme.muted)
            }
        }
        .paperCard(padding: 14, emphasized: true)
    }
}

private struct AccessoryRow: View {
    let planned: PlannedExercise
    /// Swapped in for the next workout only.
    var nextOnly = false

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(planned.exercise.name)
                Text(nextOnly ? "\(planned.slot.scheme) · swapped for next workout" : planned.slot.scheme)
                    .font(.caption)
                    .foregroundStyle(Theme.muted)
                ChangeLabel(change: planned.change)
            }
            Spacer()
            WeightText(exercise: planned.exercise, weight: planned.sets.first?.weight)
                .font(Theme.serif(17))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }
}

private struct ChangeLabel: View {
    let change: WeightChange?

    var body: some View {
        switch change {
        case .up:
            Label("Weight goes up today", systemImage: "arrow.up").font(.caption).foregroundStyle(Theme.rust)
        case .down:
            Label("Weight goes down today", systemImage: "arrow.down").font(.caption).foregroundStyle(Theme.muted)
        case .deload:
            Label("Deload today", systemImage: "arrow.uturn.down").font(.caption).foregroundStyle(Theme.muted)
        case nil:
            EmptyView()
        }
    }
}

#if DEBUG
#Preview {
    TodayView()
        .environment(AppStore.preview)
}
#endif

/// The ••• button on Today's rows.
private struct MoreDots: View {
    var body: some View {
        Image(systemName: "ellipsis")
            .foregroundStyle(Theme.muted)
            .frame(width: 36, height: 44)
            .contentShape(Rectangle())
            .accessibilityLabel("More")
    }
}

private struct SwipeLeft: ViewModifier {
    let action: () -> Void
    @State private var offset: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .offset(x: offset)
            .simultaneousGesture(
                DragGesture(minimumDistance: 24)
                    .onChanged { value in
                        // Only clearly horizontal, leftward drags; vertical scrolling stays untouched.
                        guard abs(value.translation.width) > abs(value.translation.height) * 2 else { return }
                        offset = min(0, max(-60, value.translation.width / 2))
                    }
                    .onEnded { value in
                        let horizontal = abs(value.translation.width) > abs(value.translation.height) * 2
                        if horizontal && value.translation.width < -70 { action() }
                        withAnimation(.snappy) { offset = 0 }
                    })
    }
}

extension View {
    func swipeLeft(perform action: @escaping () -> Void) -> some View {
        modifier(SwipeLeft(action: action))
    }
}
