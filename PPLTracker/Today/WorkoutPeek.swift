import SwiftUI
import PPLCore

/// A rotation box that was tapped on Today (DESIGN 4.2).
struct WorkoutPeek: Hashable {
    let workout: WorkoutID
    let isDone: Bool
}

// Done and coming-up workouts share one layout, matching Today's cards: a
// main lift card, then one accessory card with superset bars. Only the line
// under each lift differs: that day's reps, or the plan.

/// One lift as shown in a peek.
private struct PeekLift {
    let name: String
    /// The working weight: planned, or lifted that day.
    let weight: Double?
    let isBodyweight: Bool
    /// The grey line: a scheme ("3 × 8–12") or that day's reps ("10, 9, 9").
    let detail: String
    /// The colored line, if any, and whether it's good news.
    var note: (text: String, good: Bool)?
    var supersetGroup: Int?
}

/// How a saved workout went, read-only.
struct PastWorkoutView: View {
    @Environment(AppStore.self) private var store
    let workout: WorkoutID
    let record: SessionRecord?

    var body: some View {
        if let record, let log = record.log(in: store.settings.unit) {
            let lifts = self.lifts(log, date: record.date)
            PeekLayout(
                label: "Done · " + record.date.formatted(.dateTime.weekday(.wide).month().day())
                    + (record.endedEarly ? " · ended early" : ""),
                title: workout.rawValue, main: lifts.main, accessories: lifts.accessories,
                note: record.note.isEmpty ? nil : record.note, footer: nil)
        } else {
            Text("Nothing saved for this workout yet.")
                .foregroundStyle(Theme.muted)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Theme.paper)
        }
    }

    private func lifts(_ log: SessionLog, date: Date) -> (main: PeekLift?, accessories: [PeekLift]) {
        let template = Catalog.template(log.workout, settings: store.settings)
        let sessions = store.sessions()
        var main: PeekLift?
        var accessories: [PeekLift] = []
        for entry in log.exercises where !entry.sets.isEmpty {
            let exercise = store.settings.exercise(entry.exerciseID)
            let slot = template.slots.first { $0.options.contains { $0.id == entry.exerciseID } }
            let isMain = exercise?.kind == .main
            let bodyweight = exercise?.isBodyweight ?? false
            // As the program counts it: a main lift's first set; an accessory's lowest weight.
            let worked = isMain ? entry.sets[0].weight : entry.sets.map(\.weight).min()!
            var lift = PeekLift(
                name: exercise?.name ?? "Removed exercise", weight: entry.sets[0].weight, isBodyweight: bodyweight,
                detail: Format.repsText(entry.sets, bodyweight: bodyweight), supersetGroup: slot?.supersetGroup)

            var parts: [String] = []
            var good = false
            if isMain, History.liftPoints(entry.exerciseID, sessions: sessions).first(where: { $0.date == date })?.isRepBest == true {
                parts.append("Best at this weight")
                good = true
            }
            if let next = nextWeight(entry.exerciseID, after: date, sessions: sessions), next != worked {
                parts.append("then \(next > worked ? "up" : "down") to \(Format.weight(next, bodyweight: bodyweight))")
                good = good || next > worked
            } else if isMain, let next = nextWeight(entry.exerciseID, after: date, sessions: sessions) {
                parts.append("then stayed at \(Format.weight(next, bodyweight: bodyweight))")
            }
            if !parts.isEmpty {
                let text = parts.joined(separator: " · ")
                lift.note = (text.prefix(1).uppercased() + text.dropFirst(), good)
            }
            if isMain { main = lift } else { accessories.append(lift) }
        }
        return (main, accessories)
    }

    /// The working weight the next time this lift was done, or today's if it
    /// hasn't been done since.
    private func nextWeight(_ id: ExerciseID, after date: Date, sessions: [(date: Date, log: SessionLog)]) -> Double? {
        if let later = sessions.first(where: { $0.date > date && $0.log.exercises.contains { $0.exerciseID == id && !$0.sets.isEmpty } }),
            let entry = later.log.exercises.first(where: { $0.exerciseID == id })
        {
            return store.settings.exercise(id)?.kind == .main ? entry.sets[0].weight : entry.sets.map(\.weight).min()
        }
        return store.state.lifts[id]?.workingWeight
    }
}

/// A later workout in the rotation, with current weights.
struct PlannedWorkoutView: View {
    let plan: WorkoutPlan

    var body: some View {
        let lifts = plan.exercises.map { planned in
            PeekLift(
                name: planned.exercise.name, weight: planned.sets.first?.weight, isBodyweight: planned.exercise.isBodyweight,
                detail: planned.slot.scheme, note: changeNote(planned.change), supersetGroup: planned.slot.supersetGroup)
        }
        let mainIndex = plan.exercises.firstIndex { $0.exercise.kind == .main }
        PeekLayout(
            label: "Coming up · current weights", title: plan.workout.rawValue,
            main: mainIndex.map { lifts[$0] },
            accessories: lifts.indices.filter { $0 != mainIndex }.map { lifts[$0] },
            note: nil, footer: "Weights may go up before you get there.")
    }

    private func changeNote(_ change: WeightChange?) -> (String, Bool)? {
        switch change {
        case .up: ("Weight goes up", true)
        case .down: ("Weight goes down", false)
        case .deload: ("Deload", false)
        case nil: nil
        }
    }
}

/// The shared layout.
private struct PeekLayout: View {
    let label: String
    let title: String
    let main: PeekLift?
    let accessories: [PeekLift]
    let note: String?
    let footer: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(label).font(.caption).foregroundStyle(Theme.muted)
                    Text(title).font(Theme.serif(34))
                }

                if let main {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Main lift").font(.caption).foregroundStyle(Theme.muted)
                        HStack(alignment: .firstTextBaseline) {
                            Text(main.name).font(Theme.serif(26))
                            Spacer()
                            weight(main).font(Theme.serif(30))
                        }
                        Text(main.detail).font(.subheadline).foregroundStyle(Theme.muted).monospacedDigit()
                        noteLine(main)
                    }
                    .paperCard(padding: 14, emphasized: true)
                }

                if !accessories.isEmpty {
                    SectionLabel("Accessories")
                    VStack(spacing: 0) {
                        ForEach(Array(accessories.enumerated()), id: \.offset) { index, lift in
                            let group = lift.supersetGroup
                            if index > 0 { Divider().overlay(Theme.hairline) }
                            if group != nil && (index == 0 || accessories[index - 1].supersetGroup != group) {
                                SupersetHeader()
                            }
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(lift.name)
                                    Text(lift.detail).font(.caption).foregroundStyle(Theme.muted).monospacedDigit()
                                    noteLine(lift)
                                }
                                Spacer()
                                weight(lift).font(Theme.serif(17))
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .supersetBar(group != nil)
                        }
                    }
                    .paperCard(padding: 0)
                }

                if let note {
                    SectionLabel("Note")
                    Text(note).frame(maxWidth: .infinity, alignment: .leading).paperCard()
                }

                if let footer {
                    Text(footer).font(.footnote).foregroundStyle(Theme.muted).padding(.leading, 4)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 90)
        }
        .background(Theme.paper)
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder private func weight(_ lift: PeekLift) -> some View {
        if let weight = lift.weight {
            Text(Format.weight(weight, bodyweight: lift.isBodyweight)).monospacedDigit()
        } else {
            Text("Set weight").foregroundStyle(Theme.muted)
        }
    }

    @ViewBuilder private func noteLine(_ lift: PeekLift) -> some View {
        if let note = lift.note {
            Text(note.text).font(.caption).foregroundStyle(note.good ? Theme.rust : Theme.muted)
        }
    }
}
