import SwiftUI

/// The three tabs from DESIGN.md section 4.1.
struct RootView: View {
    var body: some View {
        TabView {
            TodayView()
                .tabItem { Label("Today", systemImage: "dumbbell") }
            ProgressTab()
                .tabItem { Label("Progress", systemImage: "chart.xyaxis.line") }
            RecapsTab()
                .tabItem { Label("Recaps", systemImage: "calendar") }
        }
        .tint(Theme.ink)
    }
}
