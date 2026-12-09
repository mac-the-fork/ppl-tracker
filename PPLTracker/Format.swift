import Foundation
import SwiftUI
import PPLCore

/// How weights, durations and times are written across the app.
@MainActor
enum Format {
    /// The unit everything displays in. Kept in sync with settings by AppStore.
    static var unit: WeightUnit = .lb

    static func weight(_ value: Double, bodyweight: Bool = false) -> String {
        let number = value.formatted(.number.precision(.fractionLength(0...(unit == .kg ? 2 : 1))))
        if bodyweight { return value == 0 ? "Bodyweight" : "BW + \(number) \(unit.symbol)" }
        return "\(number) \(unit.symbol)"
    }

    /// "10, 9 · then 95 lb × 8": reps at the first weight, then any change.
    static func repsText(_ sets: [LoggedSet], bodyweight: Bool = false) -> String {
        var groups: [(weight: Double, reps: [Int])] = []
        for set in sets {
            if let last = groups.last, last.weight == set.weight {
                groups[groups.count - 1].reps.append(set.reps)
            } else {
                groups.append((set.weight, [set.reps]))
            }
        }
        return groups.enumerated().map { index, group in
            let reps = group.reps.map(String.init).joined(separator: ", ")
            return index == 0 ? reps : "then \(weight(group.weight, bodyweight: bodyweight)) × \(reps)"
        }.joined(separator: " · ")
    }

    static func duration(_ seconds: TimeInterval) -> String {
        let s = Int(seconds.rounded(.up))
        return "\(s / 60):\(String(format: "%02d", s % 60))"
    }

    /// Workout length, e.g. "52 min" or "1 h 5 min".
    static func minutes(_ seconds: TimeInterval) -> String {
        let total = max(1, Int((seconds / 60).rounded()))
        return total < 60 ? "\(total) min" : "\(total / 60) h \(total % 60) min"
    }
}

extension Exercise {
    /// One weight step for this exercise in the current unit (PROGRAM 14).
    @MainActor var step: Double { Format.unit.increment(for: self) }
}

/// A weight, or "Set weight" when there isn't one yet.
struct WeightText: View {
    let exercise: Exercise
    let weight: Double?

    var body: some View {
        if let weight {
            Text(Format.weight(weight, bodyweight: exercise.isBodyweight)).monospacedDigit()
        } else {
            Text("Set weight").foregroundStyle(Theme.muted)
        }
    }
}
