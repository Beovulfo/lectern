import Foundation
import Testing
@testable import PlayerCore

@Suite("Listening stats")
struct ListeningStatsTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Madrid")!
        return calendar
    }

    private func day(_ offset: Int, from today: Date) -> Date {
        calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: today))!
    }

    private let today = Date(timeIntervalSince1970: 1_797_000_000)

    @Test func streakCountsConsecutiveDaysEndingToday() {
        let days = [day(0, from: today): 600.0, day(-1, from: today): 300, day(-2, from: today): 120, day(-4, from: today): 900]
        #expect(ListeningStats.streak(days: days, today: today, calendar: calendar) == 3)
    }

    @Test func streakSurvivesUntilTodaysFirstSession() {
        let days = [day(-1, from: today): 600.0, day(-2, from: today): 600]
        #expect(ListeningStats.streak(days: days, today: today, calendar: calendar) == 2)
    }

    @Test func shortListensDoNotCount() {
        let days = [day(0, from: today): 30.0]
        #expect(ListeningStats.streak(days: days, today: today, calendar: calendar) == 0)
    }

    @Test func lastDaysFillsGaps() {
        let days = [day(0, from: today): 60.0, day(-2, from: today): 120]
        let week = ListeningStats.lastDays(3, from: days, today: today, calendar: calendar)
        #expect(week.map(\.seconds) == [120, 0, 60])
    }

    @Test func formatsDurations() {
        #expect(ListeningStats.formatted(125 * 60) == "2 h 05 min")
        #expect(ListeningStats.formatted(12 * 60 + 30) == "12 min")
    }
}
