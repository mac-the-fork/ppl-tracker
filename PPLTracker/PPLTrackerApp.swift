import SwiftData
import SwiftUI

@main
struct PPLTrackerApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @Environment(\.scenePhase) private var scenePhase
    private let container: ModelContainer
    @State private var store: AppStore
    /// Shown once per launch, then cleared.
    @State private var splashQuote: Quote?
    /// The one-time welcome (DESIGN 4.12), on a fresh install only.
    @State private var showingWelcome: Bool
    @State private var showingStartingWeights = false
    @AppStorage("welcomeDone") private var welcomeDone = false

    init() {
        let container: ModelContainer
        do {
            container = try ModelContainer(for: ProgramRecord.self, SessionRecord.self, BodyweightEntry.self)
        } catch {
            fatalError("Couldn't open the database: \(error)")
        }
        self.container = container
        let store = AppStore(context: container.mainContext)
        _store = State(initialValue: store)
        // Welcome only a fresh install: anyone with weights or history has
        // already set up. Existing installs are marked done without seeing it.
        let fresh = store.state.lifts.isEmpty && store.sessions().isEmpty && store.weighIns().isEmpty
        let welcome = fresh && !UserDefaults.standard.bool(forKey: "welcomeDone")
        if !fresh { UserDefaults.standard.set(true, forKey: "welcomeDone") }
        _showingWelcome = State(initialValue: welcome)
        // The quote for the next workout in the rotation. Not on first launch:
        // the welcome comes first.
        let skip = welcome || ProcessInfo.processInfo.arguments.contains("-noSplash")
        _splashQuote = State(initialValue: skip ? nil : Quotes.for(store.state.next))
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                RootView()
                    .environment(store)
                    .sheet(isPresented: $showingStartingWeights) {
                        StartingWeightsView().environment(store)
                    }
                if showingWelcome {
                    WelcomeView { unit in
                        store.setUnit(unit)
                        welcomeDone = true
                        withAnimation(.easeOut(duration: 0.35)) { showingWelcome = false }
                        showingStartingWeights = true
                    }
                    .transition(.opacity)
                    .zIndex(2)
                }
                if let splashQuote {
                    SplashView(quote: splashQuote) {
                        withAnimation(.easeOut(duration: 0.35)) { self.splashQuote = nil }
                    }
                    .transition(.opacity)
                    .zIndex(1)
                }
            }
        }
        // Refresh reminders when the app comes forward (new day, new state).
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await ReminderScheduler.reschedule(store: store) } }
        }
        .modelContainer(container)
    }
}
