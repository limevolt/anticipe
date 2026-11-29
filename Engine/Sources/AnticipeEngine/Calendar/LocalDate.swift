/// Un jour du calendrier, sans heure ni fuseau horaire.
///
/// Le moteur raisonne en jours locaux : l'app convertit les dates d'EventKit
/// dans le fuseau de l'appareil avant de les lui donner.
public struct LocalDate: Hashable, Comparable, Sendable, Codable, CustomStringConvertible {
    public let year: Int
    public let month: Int
    public let day: Int

    /// Une date hors limites est ramenée au vrai jour : (2026, 2, 30) devient le 2 mars 2026.
    public init(_ year: Int, _ month: Int, _ day: Int) {
        let (y, m, d) = Self.civil(from: Self.number(year, month, day))
        self.year = y
        self.month = m
        self.day = d
    }

    public init(dayNumber: Int) {
        let (y, m, d) = Self.civil(from: dayNumber)
        self.year = y
        self.month = m
        self.day = d
    }

    /// Nombre de jours depuis le 1er janvier 1970.
    public var dayNumber: Int { Self.number(year, month, day) }

    /// Algorithme « days from civil ». Accepte un mois hors de 1...12.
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

    /// Algorithme « civil from days ».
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

    public func days(until other: LocalDate) -> Int {
        other.dayNumber - dayNumber
    }

    public var weekday: Weekday {
        // Le 1er janvier 1970 était un jeudi.
        let index = ((dayNumber % 7) + 7 + 3) % 7 // 0 = lundi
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

/// Jour de la semaine, lundi en premier.
public enum Weekday: Int, CaseIterable, Sendable, Codable {
    case monday = 1, tuesday, wednesday, thursday, friday, saturday, sunday

    public var isWeekend: Bool { self == .saturday || self == .sunday }

    public static let workweek: Set<Weekday> = [.monday, .tuesday, .wednesday, .thursday, .friday]
}

/// Une heure de la journée, à la minute près.
public struct TimeOfDay: Hashable, Comparable, Sendable, Codable, CustomStringConvertible {
    /// Minutes depuis minuit (0...1439).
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

    /// Format 24 h : « 16:30 ».
    public var description: String {
        "\(hour):\(minute < 10 ? "0" : "")\(minute)"
    }
}
