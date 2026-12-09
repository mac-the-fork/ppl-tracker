import SwiftUI

/// The superset label (PROGRAM 7): the loop icon and a short caption in ink.
struct SupersetLabel: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Label(text, systemImage: "arrow.triangle.2.circlepath")
            .font(.caption)
            .foregroundStyle(Theme.ink)
    }
}

/// Starts a superset group in an accessory card (Today, done and coming-up
/// workouts). Labeled ahead of time so both stations can be set up.
struct SupersetHeader: View {
    var body: some View {
        SupersetLabel("Superset · back to back, no rest between")
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12)
            .padding(.top, 8)
    }
}

extension View {
    /// The ink bar down the left of a superset's rows in an accessory card.
    func supersetBar(_ isSuperset: Bool) -> some View {
        overlay(alignment: .leading) {
            if isSuperset { Rectangle().fill(Theme.ink).frame(width: 2).padding(.vertical, 6) }
        }
    }
}
