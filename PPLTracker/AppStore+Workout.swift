import Foundation
import SwiftData
import PPLCore

/// The workout in progress and completing it (DESIGN 4.3–4.7).
extension AppStore {
    // MARK: In-progress workout

    static let snapshotURL = URL.applicationSupportDirectory.appending(path: "active-workout.json")

    /// Starts a workout and saves its first snapshot right away.
    func startWorkout() -> WorkoutSession {
        let base = state.nextPlan(settings: settings)
        let swaps = pendingSwapsByIndex(for: base)
        let session = WorkoutSession(plan: base.applying(swaps, state: state), rest: settings.rest, swaps: swaps)
        attach(session)
        // Starting a workout cancels today's reminder (DESIGN 5).
        Task { await ReminderScheduler.reschedule(store: self) }
        return session
    }

    /// The saved in-progress workout, if there is one.
    func savedWorkout() -> WorkoutSnapshot? {
        guard let data = try? Data(contentsOf: Self.snapshotURL) else { return nil }
        return try? JSONDecoder().decode(WorkoutSnapshot.self, from: data)
    }

    /// Rebuilds a session from a snapshot. Clears the snapshot if it can't be
    /// restored, so a broken one never blocks the app.
    func resume(_ snapshot: WorkoutSnapshot, finished: Bool = false) -> WorkoutSession? {
        let plan = state.plan(snapshot.workout, settings: settings).applying(snapshot.swaps ?? [:], state: state)
        guard let session = WorkoutSession(plan: plan, rest: settings.rest, snapshot: snapshot) else {
            discardSavedWorkout()
            return nil
        }
        attach(session)
        if finished { session.finish(recordActivity: false) }
        return session
    }

    func discardSavedWorkout() {
        try? FileManager.default.removeItem(at: Self.snapshotURL)
    }

    private func attach(_ session: WorkoutSession) {
        session.persist = { snapshot in
            try? FileManager.default.createDirectory(
                at: .applicationSupportDirectory, withIntermediateDirectories: true)
            try? JSONEncoder().encode(snapshot).write(to: Self.snapshotURL, options: .atomic)
        }
        session.persist?(session.snapshot)
    }

    // MARK: Completing

    @discardableResult
    func complete(_ log: SessionLog, note: String, endedEarly: Bool, date: Date = .now)
        -> CompletionResult
    {
        let result = state.completing(log, settings: settings)
        context.insert(SessionRecord(date: date, log: log, unit: settings.unit, note: note, endedEarly: endedEarly))
        clearPendingSwaps()
        updateState { $0 = result.state }
        discardSavedWorkout()
        return result
    }
}
