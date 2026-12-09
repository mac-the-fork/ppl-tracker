import Foundation
import Observation
import SwiftData
import PPLCore

/// App-wide state: wraps the engine and persists every change. Split by
/// area into AppStore+Swaps, +Workout, +History and +Seed. Stored state lives
/// here and changes only through `updateState`, `updateSettings` and the
/// pending-swap methods, which all save.
@MainActor
@Observable
final class AppStore {
    /// Shared with the AppStore+ files, which read and insert records.
    let context: ModelContext
    private let record: ProgramRecord

    private(set) var state: ProgramState
    private(set) var settings: ProgramSettings

    init(context: ModelContext) {
        self.context = context
        let existing = try? context.fetch(FetchDescriptor<ProgramRecord>()).first
        if let existing {
            record = existing
        } else {
            record = ProgramRecord(state: ProgramState(), settings: ProgramSettings())
            context.insert(record)
        }
        state = record.state
        settings = record.settings
        Format.unit = settings.unit
        recordUnitsOnOldEntries()

        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-seedDemo") { seedDemo() }
        if ProcessInfo.processInfo.arguments.contains("-seedHistory") { seedHistory() }
        #endif
    }

    /// The next workout, with any "just next workout" swaps applied.
    var nextPlan: WorkoutPlan {
        let base = state.nextPlan(settings: settings)
        return base.applying(pendingSwapsByIndex(for: base), state: state)
    }

    // MARK: Pending swaps (PROGRAM 13)

    private static let pendingKey = "pendingSwaps"

    /// "Just next workout" swaps chosen on Today, by slot key. Applied when
    /// the workout starts and cleared once it's saved or discarded.
    private(set) var pendingSwaps: [String: ExerciseID] =
        (UserDefaults.standard.data(forKey: AppStore.pendingKey))
            .flatMap { try? JSONDecoder().decode([String: ExerciseID].self, from: $0) } ?? [:]

    func setPendingSwap(_ id: ExerciseID?, forSlot key: String) {
        pendingSwaps[key] = id
        UserDefaults.standard.set(try? JSONEncoder().encode(pendingSwaps), forKey: Self.pendingKey)
    }

    func clearPendingSwaps() {
        pendingSwaps = [:]
        UserDefaults.standard.removeObject(forKey: Self.pendingKey)
    }

    /// Forgets pending swaps to an exercise, e.g. one that was deleted.
    func removePendingSwaps(to id: ExerciseID) {
        guard pendingSwaps.values.contains(id) else { return }
        pendingSwaps = pendingSwaps.filter { $0.value != id }
        UserDefaults.standard.set(try? JSONEncoder().encode(pendingSwaps), forKey: Self.pendingKey)
    }

    // MARK: History cache

    /// Bumped on every write so views that read history refresh.
    private(set) var revision = 0

    /// History decoded once and kept until the next write. Every write goes
    /// through `save()`, which clears these. Not observed: `revision` is.
    @ObservationIgnored private var sessionsCache: [(date: Date, log: SessionLog)]?
    @ObservationIgnored private var weighInsCache: [WeighIn]?

    /// All saved workouts as (date, log), oldest first, in the current unit.
    func sessions() -> [(date: Date, log: SessionLog)] {
        _ = revision
        if let sessionsCache { return sessionsCache }
        let records = (try? context.fetch(FetchDescriptor<SessionRecord>(sortBy: [SortDescriptor(\.date)]))) ?? []
        let loaded = records.compactMap { record in record.log(in: settings.unit).map { (record.date, $0) } }
        sessionsCache = loaded
        return loaded
    }


    func weighIns() -> [WeighIn] {
        _ = revision
        if let weighInsCache { return weighInsCache }
        let entries = (try? context.fetch(FetchDescriptor<BodyweightEntry>(sortBy: [SortDescriptor(\.date)]))) ?? []
        let loaded = entries.map { WeighIn(date: $0.date, weight: $0.weight(in: settings.unit)) }
        weighInsCache = loaded
        return loaded
    }

    // MARK: Saving

    func updateSettings(_ newValue: ProgramSettings) {
        settings = newValue
        Format.unit = newValue.unit
        save()
    }

    /// Changes program state and saves it.
    func updateState(_ change: (inout ProgramState) -> Void) {
        change(&state)
        save()
    }

    /// Writes everything and refreshes history. Every write ends here.
    func save() {
        record.state = state
        record.settings = settings
        try? context.save()
        // History may have changed, or the unit it's shown in.
        sessionsCache = nil
        weighInsCache = nil
        revision += 1
        Task { await ReminderScheduler.reschedule(store: self) }
    }
}
