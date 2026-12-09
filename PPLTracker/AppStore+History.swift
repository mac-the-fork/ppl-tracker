import Foundation
import SwiftData
import PPLCore

/// Saved workouts, weigh-ins and units (PROGRAM 14, DESIGN 4.9, 6).
extension AppStore {
    // MARK: History and weigh-ins

    /// The most recent saved workout of a type, for the rotation track.
    func latestSession(of workout: WorkoutID) -> SessionRecord? {
        _ = revision
        let raw = workout.rawValue
        var descriptor = FetchDescriptor<SessionRecord>(
            predicate: #Predicate { $0.workoutRaw == raw }, sortBy: [SortDescriptor(\.date, order: .reverse)])
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }


    // MARK: Export (DESIGN 4.10)

    /// How many saved workouts and weigh-ins an export would include.
    func exportCounts() -> (workouts: Int, weighIns: Int) {
        _ = revision
        return ((try? context.fetchCount(FetchDescriptor<SessionRecord>())) ?? 0,
                (try? context.fetchCount(FetchDescriptor<BodyweightEntry>())) ?? 0)
    }

    /// Writes the workouts and weigh-ins CSVs to a temporary folder and
    /// returns them. Records are read raw, in the unit they were entered in.
    func exportFiles(now: Date = .now) throws -> [URL] {
        let unit = settings.unit
        let records = (try? context.fetch(FetchDescriptor<SessionRecord>(sortBy: [SortDescriptor(\.date)]))) ?? []
        let sessions = records.compactMap { record -> ExportedSession? in
            let recordUnit = record.unitRaw.flatMap(WeightUnit.init) ?? unit
            guard let log = record.log(in: recordUnit) else { return nil }
            return ExportedSession(date: record.date, log: log, unit: recordUnit, note: record.note, endedEarly: record.endedEarly)
        }
        let entries = ((try? context.fetch(FetchDescriptor<BodyweightEntry>(sortBy: [SortDescriptor(\.date)]))) ?? []).map {
            ExportedWeighIn(date: $0.date, weight: $0.weight, unit: $0.unitRaw.flatMap(WeightUnit.init) ?? unit)
        }
        let workoutsCSV = HistoryExport.workoutsCSV(sessions) { [settings] id in settings.exercise(id)?.name ?? id.rawValue }
        let weighInsCSV = HistoryExport.weighInsCSV(entries)

        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("Export", isDirectory: true)
        try? FileManager.default.removeItem(at: folder)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let day = now.formatted(.iso8601.year().month().day())
        let files = [("PPL workouts \(day).csv", workoutsCSV), ("PPL weigh-ins \(day).csv", weighInsCSV)]
        return try files.map { name, text in
            let url = folder.appendingPathComponent(name)
            // A byte-order mark so Excel reads accents and emoji as UTF-8.
            try ("\u{FEFF}" + text).write(to: url, atomically: true, encoding: .utf8)
            return url
        }
    }

    /// Whether a workout was saved today (for skipping today's reminder).
    func liftedToday() -> Bool {
        sessions().contains { Calendar.current.isDateInToday($0.date) }
    }

    /// Switches lb/kg (PROGRAM 14). Working weights round to the new unit's
    /// plate step, and any workout in progress converts. Saved workouts and
    /// weigh-ins aren't touched: they keep the unit they were entered in and
    /// are converted when read.
    func setUnit(_ new: WeightUnit) {
        let old = settings.unit
        guard old != new else { return }
        if var snapshot = savedWorkout() {
            snapshot.logs = snapshot.logs.map { sets in
                sets.map { LoggedSet(weight: old.convert($0.weight, to: new), reps: $0.reps) }
            }
            try? JSONEncoder().encode(snapshot).write(to: Self.snapshotURL, options: .atomic)
        }

        var updated = settings
        updated.unit = new
        updateState { $0 = $0.converted(from: old, to: new) }
        updateSettings(updated)
    }

    /// Records which unit older saved workouts and weigh-ins were in. Before
    /// units were recorded, switching units rewrote them, so they're all in
    /// the current unit. Runs once; later launches find nothing to do.
    func recordUnitsOnOldEntries() {
        let unit = settings.unit.rawValue
        let records = (try? context.fetch(FetchDescriptor<SessionRecord>(predicate: #Predicate { $0.unitRaw == nil }))) ?? []
        let entries = (try? context.fetch(FetchDescriptor<BodyweightEntry>(predicate: #Predicate { $0.unitRaw == nil }))) ?? []
        guard !records.isEmpty || !entries.isEmpty else { return }
        for record in records { record.unitRaw = unit }
        for entry in entries { entry.unitRaw = unit }
        try? context.save()
    }

    func addWeighIn(_ weight: Double, date: Date = .now) {
        context.insert(BodyweightEntry(date: date, weight: weight, unit: settings.unit))
        save()
    }

    /// Most reps ever logged for this exercise at this weight, if any.
    func bestReps(_ id: ExerciseID, at weight: Double) -> Int? {
        sessions().map(\.log)
            .flatMap(\.exercises)
            .filter { $0.exerciseID == id }
            .flatMap(\.sets)
            .filter { $0.weight == weight }
            .map(\.reps)
            .max()
    }
}
