import AnticipeEngine

/// Dates as shown in the interface ("Tuesday 1 Dec.").
enum DateText {
    private static let weekdays: [Weekday: String] = [
        .monday: String(localized: "Monday"), .tuesday: String(localized: "Tuesday"),
        .wednesday: String(localized: "Wednesday"), .thursday: String(localized: "Thursday"),
        .friday: String(localized: "Friday"), .saturday: String(localized: "Saturday"),
        .sunday: String(localized: "Sunday"),
    ]
    private static let months = [
        "", String(localized: "Jan."), String(localized: "Feb."), String(localized: "Mar."),
        String(localized: "Apr."), String(localized: "May"), String(localized: "Jun."),
        String(localized: "Jul."), String(localized: "Aug."), String(localized: "Sep."),
        String(localized: "Oct."), String(localized: "Nov."), String(localized: "Dec."),
    ]

    static func weekday(_ date: LocalDate) -> String { weekdays[date.weekday] ?? "" }

    static func long(_ date: LocalDate) -> String { "\(weekday(date)) \(date.day) \(months[date.month])" }

    static func short(_ date: LocalDate) -> String { weekday(date).lowercased() }
}

extension DateText {
    /// "Tue. 1 Dec.": day headers and event references.
    static func compact(_ date: LocalDate) -> String {
        "\(String(weekday(date).prefix(3))). \(date.day) \(months[date.month])"
    }

    /// Today, tomorrow, or the compact date.
    static func relative(_ date: LocalDate, today: LocalDate) -> String {
        switch today.days(until: date) {
        case 0: String(localized: "today")
        case 1: String(localized: "tomorrow")
        default: compact(date)
        }
    }
}

extension Offset {
    /// "the day before", "3 days before", "the Monday before".
    var text: String {
        switch self {
        case .daysBefore(0): String(localized: "the same day")
        case .daysBefore(1): String(localized: "the day before")
        case let .daysBefore(n) where n % 7 == 0: String(localized: "\(n / 7) weeks before")
        case let .daysBefore(n): String(localized: "\(n) days before")
        case let .weekdayBefore(day): String(localized: "the \(DateText.weekday(LocalDate.next(day)).lowercased()) before")
        case let .monthsBefore(n): String(localized: "\(n) months before")
        }
    }
}

private extension LocalDate {
    /// Any date falling on that weekday, only to name it.
    static func next(_ weekday: Weekday) -> LocalDate {
        var day = LocalDate(2026, 1, 5)
        while day.weekday != weekday { day = day.adding(days: 1) }
        return day
    }
}
