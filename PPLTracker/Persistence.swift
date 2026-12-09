import Foundation
import SwiftData
import PPLCore

/// The single row holding program state and settings. Engine types are
/// Codable, so they're stored as JSON rather than mirrored field by field.
@Model
final class ProgramRecord {
    var stateData: Data
    var settingsData: Data

    init(state: ProgramState, settings: ProgramSettings) {
        stateData = (try? JSONEncoder().encode(state)) ?? Data()
        settingsData = (try? JSONEncoder().encode(settings)) ?? Data()
    }

    var state: ProgramState {
        get { (try? JSONDecoder().decode(ProgramState.self, from: stateData)) ?? ProgramState() }
        set { stateData = (try? JSONEncoder().encode(newValue)) ?? stateData }
    }

    var settings: ProgramSettings {
        get { (try? JSONDecoder().decode(ProgramSettings.self, from: settingsData)) ?? ProgramSettings() }
        set { settingsData = (try? JSONEncoder().encode(newValue)) ?? settingsData }
    }
}

/// One bodyweight reading (DESIGN 6). `source` is "manual".
@Model
final class BodyweightEntry {
    var date: Date
    /// In `unit`. Stored as "pounds" from before kilograms existed.
    @Attribute(originalName: "pounds") var weight: Double
    var source: String
    /// The unit it was entered in (PROGRAM 14). Nil only for entries saved
    /// before units were recorded; AppStore fills those in at launch.
    var unitRaw: String?

    init(date: Date, weight: Double, unit: WeightUnit, source: String = "manual") {
        self.date = date
        self.weight = weight
        self.unitRaw = unit.rawValue
        self.source = source
    }

    /// The reading in another unit, unrounded.
    func weight(in target: WeightUnit) -> Double {
        (unitRaw.flatMap(WeightUnit.init) ?? target).convert(weight, to: target)
    }
}

/// One completed (or ended-early) workout.
@Model
final class SessionRecord {
    var date: Date
    var workoutRaw: String
    var logData: Data
    var note: String
    var endedEarly: Bool
    /// The unit the weights were logged in (PROGRAM 14). Nil only for workouts
    /// saved before units were recorded; AppStore fills those in at launch.
    var unitRaw: String?

    init(date: Date, log: SessionLog, unit: WeightUnit, note: String, endedEarly: Bool) {
        self.date = date
        self.workoutRaw = log.workout.rawValue
        self.logData = (try? JSONEncoder().encode(log)) ?? Data()
        self.unitRaw = unit.rawValue
        self.note = note
        self.endedEarly = endedEarly
    }

    /// The log with weights in `target`. Never written back, so switching
    /// units can't change what was saved.
    func log(in target: WeightUnit) -> SessionLog? {
        guard let log = try? JSONDecoder().decode(SessionLog.self, from: logData) else { return nil }
        return log.converted(from: unitRaw.flatMap(WeightUnit.init) ?? target, to: target)
    }
}
