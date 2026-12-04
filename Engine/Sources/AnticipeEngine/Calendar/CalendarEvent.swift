/// A calendar event, as the app reads it (read-only) from the iOS Calendar.
public struct CalendarEvent: Hashable, Sendable, Codable, Identifiable {
    /// Stable identifier provided by the Calendar.
    public let id: String
    public let title: String
    /// First day of the event.
    public let start: LocalDate
    /// Last day of the event (inclusive). Equal to `start` for a one-day event.
    public let end: LocalDate
    /// Start time, or `nil` for an all-day event.
    public let startTime: TimeOfDay?
    /// End time (on the `end` day), or `nil` for an all-day event.
    public let endTime: TimeOfDay?
    /// Name of the source calendar.
    public let calendar: String?

    public init(
        id: String,
        title: String,
        start: LocalDate,
        end: LocalDate? = nil,
        startTime: TimeOfDay? = nil,
        endTime: TimeOfDay? = nil,
        calendar: String? = nil
    ) {
        self.id = id
        self.title = title
        self.start = start
        self.end = max(end ?? start, start)
        self.startTime = startTime
        self.endTime = endTime
        self.calendar = calendar
    }

    public var isMultiDay: Bool { end > start }

    public func covers(_ date: LocalDate) -> Bool {
        start <= date && date <= end
    }
}
