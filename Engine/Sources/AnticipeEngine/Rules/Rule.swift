/// Niveau d'insistance d'un rappel.
public enum AlertLevel: String, Hashable, Sendable, Codable, CaseIterable, Comparable {
    /// Notification simple, une relance le lendemain si pas « Fait ».
    case normal
    /// Notification « Time Sensitive », relancée toutes les 10 minutes jusqu'à « Fait ».
    case urgent
    /// Alarme qui sonne même en silencieux.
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

/// Quand faire une étape, par rapport au premier jour de l'événement.
public enum Offset: Hashable, Sendable, Codable {
    /// N jours avant (0 = le jour même).
    case daysBefore(Int)
    /// Le dernier <jour de la semaine> strictement avant l'événement (« le lundi avant »).
    case weekdayBefore(Weekday)

    /// Nombre de jours avant l'événement, au plus.
    public var maxDays: Int {
        switch self {
        case let .daysBefore(n): max(n, 0)
        case .weekdayBefore: 7
        }
    }

    public func date(before event: LocalDate) -> LocalDate {
        switch self {
        case let .daysBefore(n):
            return event.adding(days: -max(n, 0))
        case let .weekdayBefore(weekday):
            var day = event.adding(days: -1)
            while day.weekday != weekday { day = day.adding(days: -1) }
            return day
        }
    }
}

/// Une chose à faire avant l'événement.
public struct RuleStep: Hashable, Sendable, Codable {
    public var action: String
    public var offset: Offset

    public init(_ action: String, _ offset: Offset) {
        self.action = action
        self.offset = offset
    }
}

/// Une règle : des mots-clés dans le titre déclenchent des étapes, à un niveau d'alerte donné.
public struct Rule: Hashable, Sendable, Codable, Identifiable {
    public var id: String
    /// Mots ou expressions à chercher dans le titre (casse et accents ignorés). Un seul suffit.
    public var keywords: [String]
    /// Ne s'applique qu'aux événements de plusieurs jours (séjour, week-end).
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
