import Foundation

/// A saved workout as it goes into an export: weights in the unit they were
/// entered in, never converted.
public struct ExportedSession: Sendable {
    public let date: Date
    public let log: SessionLog
    public let unit: WeightUnit
    public let note: String
    public let endedEarly: Bool

    public init(date: Date, log: SessionLog, unit: WeightUnit, note: String, endedEarly: Bool) {
        self.date = date
        self.log = log
        self.unit = unit
        self.note = note
        self.endedEarly = endedEarly
    }
}

/// A weigh-in as it goes into an export, in the unit it was entered in.
public struct ExportedWeighIn: Sendable {
    public let date: Date
    public let weight: Double
    public let unit: WeightUnit

    public init(date: Date, weight: Double, unit: WeightUnit) {
        self.date = date
        self.weight = weight
        self.unit = unit
    }
}

/// History as CSV files for a spreadsheet or another app (DESIGN 4.10).
/// Standard CSV: fields with a comma, quote or line break are quoted, and
/// quotes inside are doubled. Rows end with CRLF.
public enum HistoryExport {
    /// One row per logged set, oldest workout first. Skipped exercises have
    /// no sets, so no rows. `name` gives an exercise's display name.
    public static func workoutsCSV(
        _ sessions: [ExportedSession], name: (ExerciseID) -> String, timeZone: TimeZone = .current
    ) -> String {
        var rows = [["Date", "Workout", "Exercise", "Set", "Weight", "Unit", "Reps", "Ended early", "Note"]]
        for session in sessions.sorted(by: { $0.date < $1.date }) {
            let date = format(session.date, timeZone: timeZone)
            for exercise in session.log.exercises {
                for (index, set) in exercise.sets.enumerated() {
                    rows.append([
                        date, session.log.workout.rawValue, name(exercise.exerciseID), String(index + 1),
                        number(set.weight), session.unit.symbol, String(set.reps),
                        session.endedEarly ? "yes" : "", session.note,
                    ])
                }
            }
        }
        return csv(rows)
    }

    /// One row per weigh-in, oldest first.
    public static func weighInsCSV(_ entries: [ExportedWeighIn], timeZone: TimeZone = .current) -> String {
        var rows = [["Date", "Weight", "Unit"]]
        for entry in entries.sorted(by: { $0.date < $1.date }) {
            rows.append([format(entry.date, timeZone: timeZone), number(entry.weight), entry.unit.symbol])
        }
        return csv(rows)
    }

    /// "135", "102.5", "61.23": up to two decimals, no trailing zeros, and a
    /// dot for the decimal point whatever the phone's region.
    static func number(_ value: Double) -> String {
        let rounded = (value * 100).rounded() / 100
        var text = String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), rounded)
        while text.hasSuffix("0") { text.removeLast() }
        if text.hasSuffix(".") { text.removeLast() }
        return text == "-0" ? "0" : text
    }

    /// A field, quoted only when it needs to be.
    static func field(_ value: String) -> String {
        guard value.contains(where: { $0 == "," || $0 == "\"" || $0 == "\n" || $0 == "\r" }) else { return value }
        return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    private static func csv(_ rows: [[String]]) -> String {
        rows.map { $0.map(field).joined(separator: ",") }.joined(separator: "\r\n") + "\r\n"
    }

    /// "2026-12-08 18:05", sortable and the same in every region.
    private static func format(_ date: Date, timeZone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = timeZone
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter.string(from: date)
    }
}
