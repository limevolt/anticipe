/// A calendar day, with no time and no time zone.
///
/// The engine reasons in local days: the app converts EventKit dates to the device time zone
/// before handing them over.
public struct LocalDate: Hashable, Comparable, Sendable, Codable, CustomStringConvertible {
    public let year: Int
    public let month: Int
    public let day: Int

    /// An out-of-range date is normalized to the real day: (2026, 2, 30) becomes March 2, 2026.
    public init(_ year: Int, _ month: Int, _ day: Int) {
        let (y, m, d) = Self.civil(from: Self.number(year, month, day))
        self.year = y
        self.month = m
        self.day = d
    }

    /// Reads "2026-12-01" (the `description` format). `nil` for anything else.
    public init?(text: String) {
        let parts = text.split(separator: "-").map { Int($0) }
        guard parts.count == 3, let y = parts[0], let m = parts[1], let d = parts[2],
              (1...12).contains(m), (1...31).contains(d) else { return nil }
        self.init(y, m, d)
        guard self.month == m, self.day == d else { return nil }
    }

    public init(dayNumber: Int) {
        let (y, m, d) = Self.civil(from: dayNumber)
        self.year = y
        self.month = m
        self.day = d
    }

    /// Days since January 1, 1970.
    public var dayNumber: Int { Self.number(year, month, day) }

    /// "Days from civil" algorithm. Accepts a month outside 1...12.
    private static func number(_ year: Int, _ month: Int, _ day: Int) -> Int {
        let shift = (month - 1 >= 0 ? (month - 1) / 12 : (month - 12) / 12)
        let year = year + shift
        let month = month - shift * 12
        let y = month <= 2 ? year - 1 : year
        let era = (y >= 0 ? y : y - 399) / 400
        let yoe = y - era * 400
        let mp = (month + 9) % 12
        let doy = (153 * mp + 2) / 5 + day - 1
        let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
        return era * 146_097 + doe - 719_468
    }

    /// "Civil from days" algorithm.
    private static func civil(from z0: Int) -> (Int, Int, Int) {
        let z = z0 + 719_468
        let era = (z >= 0 ? z : z - 146_096) / 146_097
        let doe = z - era * 146_097
        let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146_096) / 365
        let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
        let mp = (5 * doy + 2) / 153
        let d = doy - (153 * mp + 2) / 5 + 1
        let m = mp < 10 ? mp + 3 : mp - 9
        return (yoe + era * 400 + (m <= 2 ? 1 : 0), m, d)
    }

    public func adding(days: Int) -> LocalDate {
        LocalDate(dayNumber: dayNumber + days)
    }

    /// Same day N months later (or earlier), kept within the month: 31 March - 1 month = 28/29 February.
    public func adding(months: Int) -> LocalDate {
        let total = year * 12 + (month - 1) + months
        let y = total >= 0 ? total / 12 : (total - 11) / 12
        let m = total - y * 12 + 1
        let firstOfNext = LocalDate(dayNumber: Self.number(y, m + 1, 1))
        let lastDay = firstOfNext.adding(days: -1).day
        return LocalDate(y, m, Swift.min(day, lastDay))
    }

    public func days(until other: LocalDate) -> Int {
        other.dayNumber - dayNumber
    }

    public var weekday: Weekday {
        // January 1, 1970 was a Thursday.
        let index = ((dayNumber % 7) + 7 + 3) % 7 // 0 = Monday
        return Weekday.allCases[index]
    }

    public static func < (lhs: LocalDate, rhs: LocalDate) -> Bool {
        lhs.dayNumber < rhs.dayNumber
    }

    public var description: String {
        func pad(_ n: Int) -> String { n < 10 ? "0\(n)" : "\(n)" }
        return "\(year)-\(pad(month))-\(pad(day))"
    }
}

/// Day of the week, Monday first.
public enum Weekday: Int, CaseIterable, Sendable, Codable {
    case monday = 1, tuesday, wednesday, thursday, friday, saturday, sunday

    public var isWeekend: Bool { self == .saturday || self == .sunday }

    public static let workweek: Set<Weekday> = [.monday, .tuesday, .wednesday, .thursday, .friday]
}

/// A time of day, to the minute.
public struct TimeOfDay: Hashable, Comparable, Sendable, Codable, CustomStringConvertible {
    /// Minutes since midnight (0...1439).
    public let minutes: Int

    public init(_ hour: Int, _ minute: Int = 0) {
        self.minutes = ((hour * 60 + minute) % 1440 + 1440) % 1440
    }

    public init(minutes: Int) {
        self.minutes = (minutes % 1440 + 1440) % 1440
    }

    public var hour: Int { minutes / 60 }
    public var minute: Int { minutes % 60 }

    public func adding(minutes delta: Int) -> TimeOfDay {
        TimeOfDay(minutes: minutes + delta)
    }

    public static func < (lhs: TimeOfDay, rhs: TimeOfDay) -> Bool {
        lhs.minutes < rhs.minutes
    }

    /// 24-hour format: "16:30".
    public var description: String {
        "\(hour):\(minute < 10 ? "0" : "")\(minute)"
    }
}
