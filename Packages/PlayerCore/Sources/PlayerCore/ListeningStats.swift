import Foundation

/// Pure calculations for the listening stats screen.
public enum ListeningStats {
    /// Consecutive days with listening, ending today (or yesterday, so a streak isn't lost before today's session).
    /// - Parameter days: seconds listened, keyed by the start of each day.
    public static func streak(days: [Date: TimeInterval], today: Date, calendar: Calendar = .current) -> Int {
        let listened = Set(days.filter { $0.value >= minimumSeconds }.keys.map { calendar.startOfDay(for: $0) })
        var day = calendar.startOfDay(for: today)
        if !listened.contains(day) {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: day), listened.contains(yesterday)
            else { return 0 }
            day = yesterday
        }
        var count = 0
        while listened.contains(day) {
            count += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return count
    }

    /// The last `count` days, oldest first, with seconds listened (0 for days without listening).
    public static func lastDays(_ count: Int, from days: [Date: TimeInterval], today: Date,
                                calendar: Calendar = .current) -> [(day: Date, seconds: TimeInterval)] {
        let byDay = Dictionary(days.map { (calendar.startOfDay(for: $0.key), $0.value) }, uniquingKeysWith: +)
        let start = calendar.startOfDay(for: today)
        return (0..<count).reversed().compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: start) else { return nil }
            return (day, byDay[day] ?? 0)
        }
    }

    /// "2 h 05 min", "12 min", "0 min"
    public static func formatted(_ seconds: TimeInterval) -> String {
        let minutes = Int(seconds / 60)
        return minutes >= 60 ? String(format: "%d h %02d min", minutes / 60, minutes % 60) : "\(minutes) min"
    }

    /// A day counts towards the streak after this much listening.
    public static let minimumSeconds: TimeInterval = 60
}
