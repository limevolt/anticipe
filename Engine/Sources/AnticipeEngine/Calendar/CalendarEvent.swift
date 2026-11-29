/// Un événement d'agenda, tel que l'app le lit (en lecture seule) dans le Calendrier iOS.
public struct CalendarEvent: Hashable, Sendable, Codable, Identifiable {
    /// Identifiant stable fourni par le Calendrier.
    public let id: String
    public let title: String
    /// Premier jour de l'événement.
    public let start: LocalDate
    /// Dernier jour de l'événement (inclus). Égal à `start` pour un événement d'un jour.
    public let end: LocalDate
    /// Heure de début, ou `nil` pour un événement « toute la journée ».
    public let startTime: TimeOfDay?
    /// Nom de l'agenda d'origine.
    public let calendar: String?

    public init(
        id: String,
        title: String,
        start: LocalDate,
        end: LocalDate? = nil,
        startTime: TimeOfDay? = nil,
        calendar: String? = nil
    ) {
        self.id = id
        self.title = title
        self.start = start
        self.end = max(end ?? start, start)
        self.startTime = startTime
        self.calendar = calendar
    }

    public var isMultiDay: Bool { end > start }

    public func covers(_ date: LocalDate) -> Bool {
        start <= date && date <= end
    }
}
