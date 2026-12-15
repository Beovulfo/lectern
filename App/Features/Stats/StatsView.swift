import Charts
import PlayerCore
import SwiftData
import SwiftUI

/// Listening time per day and per playlist, the current streak and chapters finished.
struct StatsView: View {
    @Query(sort: \ListeningDay.day) private var days: [ListeningDay]

    private var secondsByDay: [Date: TimeInterval] {
        Dictionary(days.map { ($0.day, $0.seconds) }, uniquingKeysWith: +)
    }

    private var today: ListeningDay? {
        days.first { Calendar.current.isDateInToday($0.day) }
    }

    private var week: [(day: Date, seconds: TimeInterval)] {
        ListeningStats.lastDays(7, from: secondsByDay, today: .now)
    }

    private var playlists: [(name: String, seconds: Double)] {
        var totals: [String: Double] = [:]
        for day in days {
            totals.merge(day.secondsByPlaylist, uniquingKeysWith: +)
        }
        return totals.map { (name: $0.key, seconds: $0.value) }.sorted { $0.seconds > $1.seconds }
    }

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // Three tiles side by side split their labels mid-word at the largest text sizes: stack them.
        let tiles = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
        List {
            Section {
                tiles {
                    tile(value: ListeningStats.formatted(today?.seconds ?? 0), label: "Today")
                    tile(value: "\(ListeningStats.streak(days: secondsByDay, today: .now))", label: "Day streak")
                    tile(value: "\(days.reduce(0) { $0 + $1.chaptersFinished })", label: "Chapters done")
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }

            Section("Last 7 days") {
                Chart(week, id: \.day) { entry in
                    BarMark(
                        x: .value("Day", entry.day, unit: .day),
                        y: .value("Minutes", entry.seconds / 60)
                    )
                    .foregroundStyle(Calendar.current.isDateInToday(entry.day) ? Theme.accent : Theme.inkSubtle)
                    .cornerRadius(3)
                }
                .chartXAxis {
                    AxisMarks(values: .stride(by: .day)) {
                        AxisValueLabel(format: .dateTime.weekday(.narrow))
                    }
                }
                .chartYAxisLabel("min")
                // At least 0–10 min, so a first short listen doesn't give axis labels like 0,05.
                .chartYScale(domain: 0...max(10, (week.map(\.seconds).max() ?? 0) / 60))
                .frame(height: 160)
                .padding(.vertical, 8)
                .accessibilityLabel("Minutes listened on each of the last 7 days")
            }
            .listRowBackground(Theme.panel)

            if days.isEmpty {
                Text("Time you spend listening shows up here, day by day.")
                    .font(.footnote)
                    .foregroundStyle(Theme.inkSubtle)
                    .frame(maxWidth: .infinity)
                    .multilineTextAlignment(.center)
                    .listRowBackground(Color.clear)
            }

            if !playlists.isEmpty {
                Section("By playlist") {
                    ForEach(playlists, id: \.name) { entry in
                        LabeledContent(entry.name, value: ListeningStats.formatted(entry.seconds))
                    }
                }
                .listRowBackground(Theme.panel)
            }
        }
        .scrollContentBackground(.hidden)
        .background { Theme.background }
        .navigationTitle("Stats")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func tile(value: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value)
                .font(.title3.weight(.semibold).monospacedDigit())
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label)
                .font(.caption)
                .foregroundStyle(Theme.inkSubtle)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: Theme.Radius.control).fill(Theme.panel))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.control).strokeBorder(Theme.hairline))
        .accessibilityElement(children: .combine)
    }
}
