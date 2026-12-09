/// Body-weight goal (PROGRAM 15). Sets the target weekly pace on the Body
/// chart.
public enum Goal: String, Codable, CaseIterable, Sendable {
    case leanBulk, maintain, cut

    public var name: String {
        switch self {
        case .leanBulk: "Lean bulk"
        case .maintain: "Maintain"
        case .cut: "Cut"
        }
    }

    /// Target change per week as a fraction of bodyweight.
    public var weeklyPace: ClosedRange<Double> {
        switch self {
        case .leanBulk: 0.0025...0.005
        case .maintain: -0.0025...0.0025
        case .cut: -0.01 ... -0.005
        }
    }

    /// The target band in weight units for a given bodyweight, e.g. +0.4…+0.9.
    public func weeklyRange(at bodyweight: Double) -> ClosedRange<Double> {
        (bodyweight * weeklyPace.lowerBound)...(bodyweight * weeklyPace.upperBound)
    }
}
