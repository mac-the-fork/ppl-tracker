import SwiftUI
import PPLCore

/// Six cells, Pull Push Legs Pull Push Legs, showing where the next workout
/// sits in the cycle (DESIGN 4.2).
struct RotationTrack: View {
    let next: WorkoutID
    /// Called with a done or later workout when its box is tapped; `isDone`
    /// says which. The next workout is already shown on Today, so it isn't tappable.
    var onSelect: (WorkoutID, _ isDone: Bool) -> Void = { _, _ in }

    var body: some View {
        let all = WorkoutID.allCases
        let nextIndex = all.firstIndex(of: next) ?? 0
        HStack(spacing: 4) {
            ForEach(Array(all.enumerated()), id: \.element) { index, workout in
                let isNext = index == nextIndex
                let isDone = index < nextIndex
                let cell = VStack(spacing: 4) {
                    Text(workout.rawValue.components(separatedBy: " ").first ?? "")
                        .font(.caption)
                        .frame(maxWidth: .infinity, minHeight: 30)
                        .background(RoundedRectangle(cornerRadius: 8).fill(isNext ? Theme.ink : .clear))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .strokeBorder(isNext ? .clear : Theme.rule, style: StrokeStyle(lineWidth: 1, dash: isDone ? [] : [3, 3])))
                        .foregroundStyle(isNext ? Theme.onInk : isDone ? Theme.ink : Theme.muted)
                    Text(isNext ? "Next" : isDone ? "Done" : " ")
                        .font(.caption2)
                        .foregroundStyle(isNext ? Theme.ink : Theme.muted)
                }
                .contentShape(Rectangle())
                .accessibilityElement(children: .combine)
                .accessibilityLabel("\(workout.rawValue), \(isNext ? "next" : isDone ? "done this cycle" : "later")")
                if isNext {
                    cell
                } else {
                    Button { onSelect(workout, isDone) } label: { cell }
                        .buttonStyle(.plain)
                        .accessibilityHint(isDone ? "Shows how it went" : "Shows the plan")
                }
            }
        }
    }
}
