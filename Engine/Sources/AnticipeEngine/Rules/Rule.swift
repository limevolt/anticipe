/// How insistent a reminder is.
public enum AlertLevel: String, Hashable, Sendable, Codable, CaseIterable, Comparable {
    /// Plain notification, one follow-up the next day if not done.
    case normal
    /// Time Sensitive notification, repeated every 10 minutes until done.
    case urgent
    /// Alarm that rings even in silent mode.
    case alarm

    private var rank: Int {
        switch self {
        case .normal: 0
        case .urgent: 1
        case .alarm: 2
        }
    }

    public static func < (lhs: AlertLevel, rhs: AlertLevel) -> Bool { lhs.rank < rhs.rank }
}

/// When to do a step, relative to the first day of the event.
public enum Offset: Hashable, Sendable, Codable {
    /// N days before (0 = the same day).
    case daysBefore(Int)
    /// The last <weekday> strictly before the event ("the Monday before").
    case weekdayBefore(Weekday)
    /// N calendar months before, same day of the month.
    case monthsBefore(Int)

    /// Number of days before the event, at most.
    public var maxDays: Int {
        switch self {
        case let .daysBefore(n): max(n, 0)
        case .weekdayBefore: 7
        case let .monthsBefore(n): max(n, 0) * 31
        }
    }

    public func date(before event: LocalDate) -> LocalDate {
        switch self {
        case let .daysBefore(n):
            return event.adding(days: -max(n, 0))
        case let .monthsBefore(n):
            return event.adding(months: -max(n, 0))
        case let .weekdayBefore(weekday):
            var day = event.adding(days: -1)
            while day.weekday != weekday { day = day.adding(days: -1) }
            return day
        }
    }
}

/// One thing to do before the event.
public struct RuleStep: Hashable, Sendable, Codable {
    public var action: String
    public var offset: Offset

    public init(_ action: String, _ offset: Offset) {
        self.action = action
        self.offset = offset
    }
}

/// A rule: keywords in the title trigger steps, at a given alert level.
public struct Rule: Hashable, Sendable, Codable, Identifiable {
    public var id: String
    /// Words or phrases to look for in the title (case and accents ignored). One is enough.
    public var keywords: [String]
    /// Only applies to multi-day events (trip, weekend).
    public var multiDayOnly: Bool
    public var steps: [RuleStep]
    public var level: AlertLevel
    public var isEnabled: Bool

    public init(
        id: String,
        keywords: [String],
        multiDayOnly: Bool = false,
        steps: [RuleStep],
        level: AlertLevel = .normal,
        isEnabled: Bool = true
    ) {
        self.id = id
        self.keywords = keywords
        self.multiDayOnly = multiDayOnly
        self.steps = steps
        self.level = level
        self.isEnabled = isEnabled
    }

    public func matches(_ event: CalendarEvent) -> Bool {
        guard isEnabled else { return false }
        if multiDayOnly, !event.isMultiDay { return false }
        return keywords.contains { TextNormalizer.contains(event.title, phrase: $0) }
    }
}
