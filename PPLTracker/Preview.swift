#if DEBUG
import SwiftData
import PPLCore

extension AppStore {
    /// In-memory store for SwiftUI previews.
    @MainActor static var preview: AppStore {
        let container = try! ModelContainer(
            for: ProgramRecord.self, SessionRecord.self, BodyweightEntry.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let store = AppStore(context: container.mainContext)
        store.setWorkingWeight(235, for: Catalog.deadlift.id)
        store.setWorkingWeight(120, for: Catalog.latPulldown.id)
        return store
    }
}
#endif
