/// The six-workout rotation from PROGRAM.md section 1.
/// The app always serves the next workout in this order.
public enum WorkoutID: String, CaseIterable, Codable, Sendable {
    case pullA = "Pull A"
    case pushA = "Push A"
    case legsA = "Legs A"
    case pullB = "Pull B"
    case pushB = "Push B"
    case legsB = "Legs B"

    /// The workout that follows this one in the rotation.
    public var next: WorkoutID {
        let all = Self.allCases
        let index = all.firstIndex(of: self)!
        return all[(index + 1) % all.count]
    }
}
