import SwiftUI
import PPLCore

/// A look back every four rotations (DESIGN 4.11). Newest first.
struct RecapsTab: View {
    @Environment(AppStore.self) private var store
    /// The latest recap opened, to mark newer ones "New".
    @AppStorage("lastRecapSeen") private var lastSeen = 0

    var body: some View {
        let sessions = store.sessions()
        let recaps = Recap.all(sessions: sessions, settings: store.settings)
        let progress = Recap.progress(sessions: sessions)
        NavigationStack {
            PaperList {
                Text("Rotation Recaps")
                    .font(Theme.serif(34))
                    .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                    .listRowBackground(Color.clear)
                    .accessibilityAddTraits(.isHeader)
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Recap \(progress.nextNumber)").font(Theme.serif(20))
                        RotationBar(workoutsDone: progress.workoutsDone)
                        Text(untilText(progress))
                            .font(.subheadline)
                            .foregroundStyle(Theme.muted)
                            .monospacedDigit()
                    }
                    .padding(.vertical, 4)
                } footer: {
                    if recaps.isEmpty { Text("A look back at your lifting, every \(Recap.rotations) rotations.") }
                }
                if !recaps.isEmpty {
                    Section {
                        ForEach(recaps.reversed()) { recap in
                            NavigationLink {
                                RecapDetail(recap: recap)
                                    .onAppear { lastSeen = max(lastSeen, recap.number) }
                            } label: {
                                RecapRow(recap: recap, isNew: recap == recaps.last && recap.number > lastSeen)
                            }
                        }
                    }
                }
            }
            // The title is the serif header above, like Today.
            .navigationTitle("Rotation Recaps")
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    /// "10 workouts until next recap".
    private func untilText(_ progress: RecapProgress) -> String {
        let left = max(1, RecapProgress.workoutsNeeded - progress.workoutsDone)
        return "\(left) \(left == 1 ? "workout" : "workouts") until \(progress.nextNumber == 1 ? "first" : "next") recap"
    }
}

/// One part per rotation.
private struct RotationBar: View {
    let workoutsDone: Int

    var body: some View {
        let each = WorkoutID.allCases.count
        HStack(spacing: 4) {
            ForEach(0..<Recap.rotations, id: \.self) { rotation in
                ProgressView(value: Double(min(each, max(0, workoutsDone - rotation * each))), total: Double(each))
                    .tint(Theme.ink)
            }
        }
        .accessibilityHidden(true)
    }
}

private struct RecapRow: View {
    let recap: Recap
    let isNew: Bool

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Recap \(recap.number)").font(Theme.serif(18))
                Text(recap.dates).font(.caption).foregroundStyle(Theme.muted)
            }
            Spacer()
            if isNew { Text("New").font(.caption).foregroundStyle(Theme.rust) }
        }
    }
}

struct RecapDetail: View {
    let recap: Recap

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Rotation Recap \(recap.number)").font(Theme.serif(30))
                    Text("Rotations \(recap.rotationRange.lowerBound)–\(recap.rotationRange.upperBound) · \(recap.dates)")
                        .font(.subheadline)
                        .foregroundStyle(Theme.muted)
                }

                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("You lifted").font(.subheadline).foregroundStyle(Theme.muted)
                        Text(Format.weight(recap.total.rounded()))
                            .font(Theme.serif(34))
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    Spacer(minLength: 16)
                    if recap.totals.count > 1 { TotalBars(totals: recap.totals) }
                }

                VStack(alignment: .leading, spacing: 0) {
                    Text(recap.number == 1 ? "Since you started" : "Since last recap")
                        .font(Theme.serif(20))
                        .padding(.bottom, 8)
                    ForEach(recap.lifts) { lift in
                        Divider().overlay(Theme.hairline)
                        LiftChangeRow(lift: lift)
                    }
                }

                if let top = recap.topSet { TopSetCard(top: top) }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Theme.paper)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Totals of the latest recaps, the current one darkest. Starts at zero, so
/// small differences look small. No labels: each recap has its own page.
private struct TotalBars: View {
    let totals: [Double]
    private let height: CGFloat = 40

    var body: some View {
        let most = max(totals.max() ?? 0, 1)
        HStack(alignment: .bottom, spacing: 4) {
            ForEach(Array(totals.enumerated()), id: \.offset) { index, total in
                UnevenRoundedRectangle(topLeadingRadius: 2, topTrailingRadius: 2)
                    .fill(index == totals.count - 1 ? Theme.ink : Theme.rule)
                    .frame(width: 8, height: max(1, height * total / most))
            }
        }
        .padding(.bottom, 6)
        .accessibilityElement()
        .accessibilityLabel("Last \(totals.count) recaps: " + totals.map { Format.weight($0.rounded()) }.joined(separator: ", "))
    }
}

private struct LiftChangeRow: View {
    let lift: Recap.LiftChange

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(Catalog.exercise(lift.exerciseID)?.name ?? "")
            Spacer()
            switch lift.result {
            case .weights(let from, let to, let deloaded):
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(number(from)) → \(Format.weight(to))").monospacedDigit()
                    if deloaded { Text("Deload").font(.caption).foregroundStyle(Theme.muted) }
                }
            case .skipped:
                Text("Skipped").foregroundStyle(Theme.muted)
            }
        }
        .padding(.vertical, 10)
    }

    private func number(_ weight: Double) -> String {
        weight.formatted(.number.precision(.fractionLength(0...1)))
    }
}

private struct TopSetCard: View {
    let top: Recap.TopSet

    var body: some View {
        VStack(spacing: 4) {
            Text("Top set").font(.subheadline).foregroundStyle(Theme.muted)
            Text(Catalog.exercise(top.exerciseID)?.name ?? "").font(Theme.serif(20))
            Text("\(Format.weight(top.weight)) × \(top.reps)").font(Theme.serif(30)).monospacedDigit()
            Text("\(top.extraReps) \(top.extraReps == 1 ? "rep" : "reps") past the 5 you needed\(top.isNewBest ? ", a new best" : "")")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .paperCard(padding: 18, emphasized: true)
        .accessibilityElement(children: .combine)
    }
}

extension Recap {
    /// "Oct 24–Nov 22", with years once they differ.
    var dates: String { (start..<max(end, start)).formatted(.interval.day().month(.abbreviated)) }
}
