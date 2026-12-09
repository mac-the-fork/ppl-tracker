import SwiftUI
import PPLCore

/// Settings (DESIGN 4.10): units, goal, reminder, rest times, ab work, your
/// variations, export and starting weights.
struct SettingsView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @AppStorage(ReminderPrefs.enabledKey) private var reminderEnabled = true
    @AppStorage(ReminderPrefs.minutesKey) private var reminderMinutes = ReminderPrefs.defaultMinutes
    @State private var nextReminder: Date?
    @State private var showingStartingWeights = false
    @State private var pendingUnit: WeightUnit?
    @State private var exported: ExportedFiles?
    @State private var exportFailed = false

    var body: some View {
        NavigationStack {
            PaperForm {
                Section {
                    Picker("Units", selection: Binding(get: { store.settings.unit }, set: { pendingUnit = $0 })) {
                        Text("lb").tag(WeightUnit.lb)
                        Text("kg").tag(WeightUnit.kg)
                    }
                    .pickerStyle(.segmented)
                } header: {
                    Text("Units")
                } footer: {
                    Text(store.settings.unit == .lb ? "Weights go up 5 lb a session (10 lb for deadlift)." : "Weights go up 2.5 kg a session (5 kg for deadlift).")
                }

                Section {
                    Picker("Goal", selection: Binding(get: { store.settings.goal }, set: { store.setGoal($0) })) {
                        ForEach(Goal.allCases, id: \.self) { Text($0.name).tag($0) }
                    }
                } header: {
                    Text("Goal")
                } footer: {
                    Text(goalFooter)
                }

                Section {
                    Toggle("Remind me to lift", isOn: $reminderEnabled)
                    if reminderEnabled {
                        DatePicker("Time", selection: reminderTime, displayedComponents: .hourAndMinute)
                        if let nextReminder {
                            LabeledContent("Next", value: Self.describe(nextReminder))
                        }
                    }
                } header: {
                    Text("Workout reminder")
                } footer: {
                    Text("Fires only if you haven't lifted that day, and names your next workout. Starting a workout cancels it. Tap and hold the notification for \"Rest day today\".")
                }

                Section {
                    restStepper("Main lift", \.main)
                    restStepper("Compound accessories", \.compound)
                    restStepper("Isolation", \.isolation)
                } header: {
                    Text("Rest timer")
                } footer: {
                    Text("The program suggests 3–5 min for the main lift and 1–3 min for everything else.")
                }

                Section {
                    Toggle("Ab work", isOn: Binding(get: { store.settings.abWork }, set: { store.setAbWork($0) }))
                } header: {
                    Text("Exercises")
                } footer: {
                    Text("Ab work adds 3 sets to deadlift and squat days, as the program suggests. To swap an accessory (including pull-ups for pulldowns), tap its name during a workout or use ••• on Today.")
                }

                if !store.settings.customExercises.isEmpty {
                    Section {
                        ForEach(store.settings.customExercises) { variation in
                            LabeledContent(variation.name) {
                                Text(Catalog.defaultExercise(forSlot: variation.slotKey).map { "of \($0.name.lowercased())" } ?? "")
                                    .font(.caption)
                            }
                        }
                        .onDelete { offsets in
                            let ids = offsets.map { store.settings.customExercises[$0].id }
                            ids.forEach(store.deleteVariation)
                        }
                    } header: {
                        Text("Your variations")
                    } footer: {
                        Text("Swipe to delete. Logged history is kept.")
                    }
                }

                Section {
                    Button("Export history") {
                        do { exported = ExportedFiles(urls: try store.exportFiles()) } catch { exportFailed = true }
                    }
                } header: {
                    Text("Your data")
                } footer: {
                    Text(exportFooter)
                }

                Section {
                    Button("Starting weights") { showingStartingWeights = true }
                }
            }
            .confirmationDialog(
                "Switch to \(pendingUnit?.symbol ?? "")?",
                isPresented: Binding(get: { pendingUnit != nil }, set: { if !$0 { pendingUnit = nil } }),
                titleVisibility: .visible
            ) {
                Button("Switch to \(pendingUnit?.symbol ?? "")") {
                    if let unit = pendingUnit { store.setUnit(unit) }
                    pendingUnit = nil
                }
                Button("Cancel", role: .cancel) { pendingUnit = nil }
            } message: {
                Text(pendingUnit == .kg
                     ? "Working weights round to the nearest 2.5 kg. Your history and weigh-ins stay as you entered them and are shown in kg."
                     : "Working weights round to the nearest 5 lb. Your history and weigh-ins stay as you entered them and are shown in lb.")
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .sheet(isPresented: $showingStartingWeights) { StartingWeightsView() }
            .sheet(item: $exported) { files in
                ShareSheet(items: files.urls).ignoresSafeArea().presentationDetents([.medium, .large])
            }
            .alert("Couldn't export", isPresented: $exportFailed) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Try again. If it keeps failing, restart the app.")
            }
            .task(id: "\(reminderEnabled)-\(reminderMinutes)") {
                if reminderEnabled { await ReminderScheduler.requestPermission() }
                await ReminderScheduler.reschedule(store: store)
                nextReminder = await ReminderScheduler.nextReminder()
            }
        }
    }

    /// "24 workouts and 31 weigh-ins, as CSV files for a spreadsheet or another app."
    private var exportFooter: String {
        let counts = store.exportCounts()
        if counts.workouts == 0 && counts.weighIns == 0 { return "Nothing saved yet." }
        let workouts = counts.workouts == 1 ? "1 workout" : "\(counts.workouts) workouts"
        let weighIns = counts.weighIns == 1 ? "1 weigh-in" : "\(counts.weighIns) weigh-ins"
        return "\(workouts) and \(weighIns), as CSV files for a spreadsheet or another app."
    }

    /// "Today 4:00 PM", "Tomorrow 4:00 PM", or "Friday 4:00 PM".
    static func describe(_ date: Date) -> String {
        let time = date.formatted(date: .omitted, time: .shortened)
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "Today \(time)" }
        if calendar.isDateInTomorrow(date) { return "Tomorrow \(time)" }
        return "\(date.formatted(.dateTime.weekday(.wide))) \(time)"
    }

    private var goalFooter: String {
        let pace = switch store.settings.goal {
        case .leanBulk: "Gain 0.25–0.5% of bodyweight a week."
        case .maintain: "Stay within 0.25% of bodyweight a week."
        case .cut: "Lose 0.5–1% of bodyweight a week."
        }
        return "\(pace) Progress → Body shows this as a target band that starts from your weight on the day you pick a goal."
    }

    private var reminderTime: Binding<Date> {
        Binding {
            Calendar.current.date(bySettingHour: reminderMinutes / 60, minute: reminderMinutes % 60, second: 0, of: .now) ?? .now
        } set: { date in
            let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
            reminderMinutes = (parts.hour ?? 16) * 60 + (parts.minute ?? 0)
        }
    }

    private func restStepper(_ title: String, _ keyPath: WritableKeyPath<RestSettings, Int>) -> some View {
        let binding = Binding<Int> {
            store.settings.rest[keyPath: keyPath]
        } set: { value in
            var settings = store.settings
            settings.rest[keyPath: keyPath] = value
            store.updateSettings(settings)
        }
        return Stepper(value: binding, in: 30...600, step: 15) {
            LabeledContent(title, value: Format.duration(TimeInterval(binding.wrappedValue)))
        }
    }
}

/// The files from one export, shown in the share sheet.
private struct ExportedFiles: Identifiable {
    let id = UUID()
    let urls: [URL]
}

/// The system share sheet: Save to Files, AirDrop, Mail and so on.
private struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
