import Charts
import SwiftUI
import PPLCore

/// Bodyweight trend (DESIGN 4.9): daily weigh-ins, 7-day average, and the
/// target pace for the chosen goal (PROGRAM 15).
struct BodyView: View {
    @Environment(AppStore.self) private var store
    @State private var addingWeighIn = false


    var body: some View {
        let trend = History.bodyTrend(store.weighIns())
        PaperList {
            if let latest = trend.last {
                Section {
                    HStack {
                        StatTile(title: "7-day average", value: Format.weight((latest.average * 10).rounded() / 10),
                                 changeText: "Latest \(Format.weight((latest.weight * 10).rounded() / 10))")
                        let weekly = History.weeklyTrend(trend, since: store.settings.goalSince)
                        StatTile(title: "4-week trend", value: weekly.map(weeklyText) ?? "–",
                                 changeText: weekly == nil ? pendingText(trend) : paceText(latest.average))
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .listRowInsets(EdgeInsets(top: 1, leading: 1, bottom: 1, trailing: 1))
                    .listRowBackground(Color.clear)
                }
                Section {
                    chart(trend).frame(height: 220).padding(.vertical, 8)
                    HStack(spacing: 14) {
                        LegendItem(text: "Daily", symbol: "circle.fill", color: Theme.muted.opacity(0.6))
                        LegendItem(text: "7-day average", symbol: "line.diagonal", color: Theme.ink)
                        LegendItem(text: targetLabel(trend), symbol: "square.fill", color: Theme.ink.opacity(0.15))
                    }
                }
            } else {
                ContentUnavailableView("No weigh-ins yet", systemImage: "scalemass",
                                       description: Text("Weigh in each morning. The 7-day average smooths out daily swings."))
            }
        }
        // In the top bar: buttons pinned just above the floating tab bar
        // missed taps in testing.
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Log weight", systemImage: "plus") { addingWeighIn = true }
            }
        }
        .sheet(isPresented: $addingWeighIn) {
            WeighInSheet(initial: trend.last.map { ($0.weight * 10).rounded() / 10 } ?? (Format.unit == .lb ? 170 : 77)) { store.addWeighIn($0, date: $1) }
        }
    }

    /// "+0.4 lb/wk".
    private func weeklyText(_ change: Double) -> String {
        "\(signed((change * 10).rounded() / 10))/wk"
    }

    /// Why there's no trend yet. A recently chosen goal starts the count over.
    private func pendingText(_ trend: [TrendPoint]) -> String {
        let needs = "Needs \(History.trendMinimumWeighIns) weigh-ins over \(History.trendMinimumDays / 7) weeks"
        let startedOver = History.weeklyTrend(trend) != nil
        return startedOver ? "\(needs) on \(store.settings.goal.name.lowercased())" : needs
    }

    private func paceText(_ average: Double) -> String {
        let pace = store.settings.goal.weeklyPace
        let low = signed((average * pace.lowerBound * 10).rounded() / 10)
        let high = signed((average * pace.upperBound * 10).rounded() / 10)
        return "\(store.settings.goal.name): \(low) to \(high)"
    }

    /// "+0.4 lb" / "−0.9 lb".
    private func signed(_ value: Double) -> String {
        value > 0 ? "+\(Format.weight(value))" : value < 0 ? "−\(Format.weight(-value))" : Format.weight(0)
    }

    /// "Target pace", or "Target since Nov 14" once the goal has been changed.
    private func targetLabel(_ trend: [TrendPoint]) -> String {
        guard let since = store.settings.goalSince, let first = trend.first, since > first.date else { return "Target pace" }
        return "Target since \(since.formatted(.dateTime.month(.abbreviated).day()))"
    }

    /// Target band (PROGRAM 15): starts from the 7-day average on the day the
    /// goal was chosen and widens at the goal's pace. It runs at least two
    /// weeks ahead, so a goal chosen today shows its direction right away.
    private func chart(_ trend: [TrendPoint]) -> some View {
        let anchor = History.goalAnchor(trend, since: store.settings.goalSince)!
        let pace = store.settings.goal.weeklyPace
        let end = max(trend.last!.date, anchor.date.addingTimeInterval(14 * 86_400))
        let bandDates = stride(from: 0.0, through: end.timeIntervalSince(anchor.date), by: 86_400)
            .map { anchor.date.addingTimeInterval($0) }
        return Chart {
            ForEach(bandDates, id: \.self) { date in
                let weeks = date.timeIntervalSince(anchor.date) / (7 * 86_400)
                AreaMark(
                    x: .value("Date", date),
                    yStart: .value("Low", anchor.average * (1 + pace.lowerBound * weeks)),
                    yEnd: .value("High", anchor.average * (1 + pace.upperBound * weeks)))
                    .foregroundStyle(Theme.ink.opacity(0.07))
            }
            ForEach(trend, id: \.date) { point in
                PointMark(x: .value("Date", point.date), y: .value("Weight", point.weight))
                    .symbolSize(12)
                    .foregroundStyle(Theme.muted.opacity(0.6))
                LineMark(x: .value("Date", point.date), y: .value("Average", point.average))
                    .interpolationMethod(.monotone)
                    .foregroundStyle(Theme.ink)
            }
        }
        .chartYScale(domain: .automatic(includesZero: false))
    }
}

/// Colored symbol with plain secondary text, so labels stay readable.
struct LegendItem: View {
    let text: String
    let symbol: String
    let color: Color

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: symbol).foregroundStyle(color).imageScale(.small)
            Text(text).foregroundStyle(Theme.muted).lineLimit(1)
        }
        .font(.caption)
    }
}

private struct WeighInSheet: View {
    let onSave: (Double, Date) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var weight: Double
    @State private var date = Date()

    init(initial: Double, onSave: @escaping (Double, Date) -> Void) {
        self.onSave = onSave
        _weight = State(initialValue: initial)
    }

    var body: some View {
        NavigationStack {
            PaperForm {
                Section {
                    HStack {
                        TextField("Weight", value: $weight, format: .number.precision(.fractionLength(0...1)))
                            .keyboardType(.decimalPad)
                            .font(Theme.serif(40))
                            .monospacedDigit()
                        Text(Format.unit.symbol).font(.title2).foregroundStyle(.secondary)
                    }
                    let nudge = Format.unit == .lb ? 0.2 : 0.1
                    Stepper("Adjust by \(nudge.formatted()) \(Format.unit.symbol)", value: $weight, step: nudge)
                }
                DatePicker("When", selection: $date, in: ...Date())
            }
            .navigationTitle("Log weight")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave((weight * 10).rounded() / 10, date)
                        dismiss()
                    }
                    .disabled(Format.unit == .lb ? (weight < 50 || weight > 500) : (weight < 23 || weight > 227))
                }
            }
        }
        .presentationDetents([.medium])
    }
}
