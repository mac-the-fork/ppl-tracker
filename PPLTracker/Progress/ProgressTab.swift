import Charts
import SwiftUI
import PPLCore

/// DESIGN 4.9: lift trends and bodyweight, browsable outside workouts.
struct ProgressTab: View {
    enum Section: String, CaseIterable { case lifts = "Lifts", body = "Body" }
    @State private var section: Section = .lifts

    var body: some View {
        NavigationStack {
            Group {
                switch section {
                case .lifts: LiftsList()
                case .body: BodyView()
                }
            }
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Picker("Section", selection: $section) {
                        ForEach(Section.allCases, id: \.self) { Text($0.rawValue) }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 220)
                }
            }
            .navigationTitle("Progress")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

// MARK: - Lifts

private struct LiftsList: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        let sessions = store.sessions()
        PaperList {
            Section {
                ForEach(mainLifts) { lift in
                    let points = History.liftPoints(lift.id, sessions: sessions)
                    NavigationLink {
                        LiftDetail(lift: lift, points: points, current: store.state.lifts[lift.id]?.workingWeight)
                    } label: {
                        LiftRow(lift: lift, points: points, current: store.state.lifts[lift.id]?.workingWeight)
                    }
                }
            } footer: {
                if sessions.isEmpty { Text("Charts fill in as you log workouts.") }
            }
        }
    }
}

private struct LiftRow: View {
    let lift: Exercise
    let points: [LiftPoint]
    let current: Double?

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(lift.name)
                if let first = points.first, let last = points.last, points.count > 1 {
                    let gain = last.weight - first.weight
                    Text("\(gain >= 0 ? "+" : "")\(Format.weight(gain)) since \(first.date.formatted(.dateTime.month(.abbreviated).day()))")
                        .font(.caption)
                        .foregroundStyle(gain > 0 ? Theme.rust : Theme.muted)
                } else {
                    Text(points.isEmpty ? "No sessions yet" : "1 session").font(.caption).foregroundStyle(Theme.muted)
                }
            }
            Spacer()
            if points.count > 1 {
                Chart(points, id: \.date) {
                    LineMark(x: .value("Date", $0.date), y: .value("Weight", $0.weight)).foregroundStyle(Theme.ink)
                }
                    .chartXAxis(.hidden)
                    .chartYAxis(.hidden)
                    .chartYScale(domain: .automatic(includesZero: false))
                    .frame(width: 72, height: 28)
                    .accessibilityHidden(true)
            }
            Text(current.map { Format.weight($0) } ?? "–")
                .font(Theme.serif(17))
                .monospacedDigit()
                .frame(minWidth: 64, alignment: .trailing)
        }
    }
}

struct LiftDetail: View {
    enum Metric: String, CaseIterable { case weight = "Working weight", max = "Estimated max" }

    let lift: Exercise
    let points: [LiftPoint]
    /// The program's working weight for next session, which can differ from
    /// the last session (e.g. right after a deload).
    let current: Double?
    @State private var metric: Metric = .weight
    @State private var selected: Date?

    var body: some View {
        PaperList {
            if let first = points.first, let last = points.last {
                Section {
                    HStack {
                        let next = current ?? last.weight
                        StatTile(
                            title: "Next session", value: Format.weight(next),
                            changeText: next < last.weight
                                ? "Deload from \(Format.weight(last.weight))"
                                : "\(next - first.weight >= 0 ? "+" : "")\(Format.weight(next - first.weight)) since start")
                        StatTile(title: "Estimated max", value: Format.weight(last.estimatedMax.rounded()), change: (last.estimatedMax - first.estimatedMax).rounded())
                    }
                    .listRowInsets(EdgeInsets(top: 1, leading: 1, bottom: 1, trailing: 1))
                    .listRowBackground(Color.clear)
                }

                Section {
                    Picker("Metric", selection: $metric) {
                        ForEach(Metric.allCases, id: \.self) { Text($0.rawValue) }
                    }
                    .pickerStyle(.segmented)
                    chart
                        .frame(height: 220)
                        .padding(.vertical, 8)
                    HStack(spacing: 16) {
                        if points.contains(where: \.isRepBest) {
                            LegendItem(text: "Rep best", symbol: "circle.fill", color: Theme.rust)
                        }
                        if points.contains(where: \.isDeload) {
                            LegendItem(text: "Deload", symbol: "line.diagonal", color: Theme.muted)
                        }
                    }
                }

                // Every session, newest first (DESIGN 4.9). Bests and
                // deloads are marked here, as on the chart.
                Section {
                    ForEach(points.reversed(), id: \.date) { point in
                        HistoryRow(point: point)
                    }
                } header: {
                    Text("History")
                } footer: {
                    if points.contains(where: \.isRepBest) {
                        Text(Image(systemName: "circle.fill")).font(.system(size: 7)).foregroundStyle(Theme.rust)
                            + Text("  Rep best at that weight")
                    }
                }
            } else {
                ContentUnavailableView("No \(lift.name.lowercased()) sessions yet", systemImage: "chart.xyaxis.line",
                                       description: Text("Log a workout with \(lift.name.lowercased()) to start the chart."))
            }
        }
        .navigationTitle(lift.name)
    }

    private func value(_ point: LiftPoint) -> Double {
        metric == .weight ? point.weight : point.estimatedMax
    }

    private var chart: some View {
        Chart {
            ForEach(points, id: \.date) { point in
                LineMark(x: .value("Date", point.date), y: .value(metric.rawValue, value(point)))
                    .interpolationMethod(.monotone)
                    .foregroundStyle(Theme.ink)
                if point.isRepBest {
                    PointMark(x: .value("Date", point.date), y: .value(metric.rawValue, value(point)))
                        .symbolSize(50)
                        .foregroundStyle(Theme.rust)
                }
                if point.isDeload {
                    RuleMark(x: .value("Date", point.date))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                        .foregroundStyle(.secondary)
                }
            }
            if let selected, let point = nearest(to: selected) {
                RuleMark(x: .value("Date", point.date))
                    .foregroundStyle(.secondary.opacity(0.5))
                    .annotation(position: .top, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                        Text("\(point.date.formatted(.dateTime.month(.abbreviated).day())) · \(Format.weight(point.weight)) × \(point.reps)")
                            .font(.caption)
                            .padding(6)
                            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 6))
                    }
            }
        }
        .chartYScale(domain: .automatic(includesZero: false))
        .chartXSelection(value: $selected)
    }

    private func nearest(to date: Date) -> LiftPoint? {
        points.min { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) }
    }
}

/// One session in a lift's history: "Dec 8 · 255 lb · 5, 5, 7".
private struct HistoryRow: View {
    let point: LiftPoint

    var body: some View {
        let first = point.sets.first?.weight ?? point.weight
        HStack(alignment: .firstTextBaseline) {
            Text(point.date.formatted(.dateTime.month(.abbreviated).day()))
            Spacer()
            Text(Format.weight(first)).font(Theme.serif(17))
            Text("· \(Format.repsText(point.sets))\(point.isDeload ? " · deload" : "")")
                .foregroundStyle(Theme.muted)
            if point.isRepBest {
                Image(systemName: "circle.fill").font(.system(size: 7)).foregroundStyle(Theme.rust)
                    .accessibilityLabel("Rep best")
            }
        }
        .monospacedDigit()
    }
}

struct StatTile: View {
    let title: String
    let value: String
    var change: Double?
    var changeText: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(Theme.muted)
            Text(value).font(Theme.serif(26)).monospacedDigit()
            if let text = changeText ?? change.map({ "\($0 >= 0 ? "+" : "")\(Format.weight($0))" }) {
                Text(text).font(.caption).foregroundStyle(Theme.muted)
            }
        }
        // Tiles side by side match heights when one wraps.
        .frame(maxHeight: .infinity, alignment: .top)
        .paperCard()
    }
}
