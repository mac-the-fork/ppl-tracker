import Foundation

// Small identifiable wrappers that drive `.sheet(item:)` and
// `.navigationDestination(item:)`.

/// A slot key that can drive `.sheet(item:)`.
struct SlotItem: Identifiable {
    let id: String
}

/// Identifies a logged set for `.sheet(item:)`.
struct SetRef: Identifiable, Hashable {
    let exerciseIndex: Int
    let setIndex: Int
    var id: String { "\(exerciseIndex)-\(setIndex)" }
}

/// Wraps an index so it can drive `.sheet(item:)`.
struct IndexItem: Identifiable {
    let id: Int
}
