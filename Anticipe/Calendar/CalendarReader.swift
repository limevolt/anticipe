@preconcurrency import EventKit
import AnticipeEngine
import Foundation

/// Reads the iOS Calendar, read-only. Nothing is written and nothing leaves the phone.
@MainActor
final class CalendarReader {
    enum Access {
        case notDetermined
        case granted
        case denied
    }

    /// A calendar the user can choose from.
    struct CalendarInfo: Identifiable, Hashable {
        let id: String
        let title: String
        /// The account holding it (iCloud, a Gmail address, "On My iPhone"), to tell two "Home" apart.
        let account: String
    }

    /// What the Calendar really knows about one event, for the diagnostics screen.
    struct RawEvent: Identifiable {
        let event: CalendarEvent
        let calendarTitle: String
        let account: String
        /// Organizer name or address; often missing for an event without guests.
        let organizer: String?
        let attendees: Int
        var id: String { event.id }
    }

    private let store = EKEventStore()

    /// For Apple's event sheet only.
    var eventStore: EKEventStore { store }

    var access: Access {
        switch EKEventStore.authorizationStatus(for: .event) {
        case .fullAccess: .granted
        case .notDetermined: .notDetermined
        default: .denied
        }
    }

    /// Asks for full read access (the system prompt only shows once).
    func requestAccess() async -> Access {
        // The async form: a completion handler would run on a background queue, which Swift 6
        // traps when the closure was formed on the main actor.
        let granted = (try? await store.requestFullAccessToEvents()) ?? false
        // A store created before access was granted can keep seeing an empty calendar.
        if granted { store.reset() }
        return granted ? .granted : .denied
    }

    var calendars: [CalendarInfo] {
        guard access == .granted else { return [] }
        return store.calendars(for: .event)
            .map { CalendarInfo(id: $0.calendarIdentifier, title: $0.title, account: $0.source?.title ?? "") }
            .sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
    }

    /// Events of all calendars between two days (inclusive), converted to the engine's local days.
    /// - Parameter only: calendar identifiers to read; empty reads them all.
    func events(
        from first: LocalDate,
        through last: LocalDate,
        only: Set<String> = [],
        calendar: Calendar = .current
    ) -> [CalendarEvent] {
        guard access == .granted,
              let start = calendar.date(from: first.components),
              let end = calendar.date(from: last.adding(days: 1).components)
        else { return [] }
        let chosen = only.isEmpty ? nil : store.calendars(for: .event).filter { only.contains($0.calendarIdentifier) }
        if let chosen, chosen.isEmpty { return [] }
        let predicate = store.predicateForEvents(withStart: start, end: end, calendars: chosen)
        return store.events(matching: predicate).map { Self.convert($0, calendar: calendar) }
    }

    /// The Calendar's own event behind an engine event, to show Apple's event sheet.
    func ekEvent(for event: CalendarEvent) -> EKEvent? {
        guard access == .granted else { return nil }
        let identifier = String(event.id.split(separator: "@").first ?? "")
        guard let first = store.event(withIdentifier: identifier) else { return nil }
        // A recurring event: find the occurrence on the event's day.
        guard first.hasRecurrenceRules,
              let day = Calendar.current.date(from: event.start.components),
              let next = Calendar.current.date(byAdding: .day, value: 1, to: day)
        else { return first }
        let predicate = store.predicateForEvents(withStart: day, end: next, calendars: [first.calendar])
        return store.events(matching: predicate).first { $0.eventIdentifier == identifier } ?? first
    }

    /// Calendar title for an identifier, to say where an event comes from.
    func calendarTitle(_ identifier: String?) -> String? {
        guard let identifier, access == .granted else { return nil }
        return store.calendar(withIdentifier: identifier).map { cal in
            let account = cal.source?.title ?? ""
            return account.isEmpty ? cal.title : "\(cal.title) (\(account))"
        }
    }

    /// Every event between two days with what the Calendar knows about it (diagnostics only).
    func rawEvents(from first: LocalDate, through last: LocalDate, calendar: Calendar = .current) -> [RawEvent] {
        guard access == .granted,
              let start = calendar.date(from: first.components),
              let end = calendar.date(from: last.adding(days: 1).components)
        else { return [] }
        let predicate = store.predicateForEvents(withStart: start, end: end, calendars: nil)
        return store.events(matching: predicate).map { event in
            let organizer = event.organizer.map { $0.name ?? $0.url.absoluteString.replacingOccurrences(of: "mailto:", with: "") }
            return RawEvent(
                event: Self.convert(event, calendar: calendar),
                calendarTitle: event.calendar?.title ?? "",
                account: event.calendar?.source?.title ?? "",
                organizer: organizer,
                attendees: event.attendees?.count ?? 0
            )
        }
    }

    /// Calls `onChange` whenever the Calendar database changes (a new shift, a moved event…).
    func observeChanges(_ onChange: @escaping @MainActor () -> Void) -> NSObjectProtocol {
        NotificationCenter.default.addObserver(forName: .EKEventStoreChanged, object: store, queue: .main) { _ in
            MainActor.assumeIsolated { onChange() }
        }
    }

    private static func convert(_ event: EKEvent, calendar: Calendar) -> CalendarEvent {
        let startDate: Date = event.startDate
        // An event ending exactly at midnight belongs to the previous day.
        let endDate: Date = max(startDate, event.endDate.addingTimeInterval(-1))
        let startTime: TimeOfDay? = event.isAllDay ? nil : {
            let c = calendar.dateComponents([.hour, .minute], from: startDate)
            return TimeOfDay(c.hour ?? 0, c.minute ?? 0)
        }()
        // The real end (not shifted to the previous day): "Work" 18:00 to 08:00 the next day.
        let endTime: TimeOfDay? = event.isAllDay ? nil : {
            let c = calendar.dateComponents([.hour, .minute], from: event.endDate)
            return TimeOfDay(c.hour ?? 0, c.minute ?? 0)
        }()
        // A recurring event shares one identifier across occurrences: add the occurrence start
        // so each occurrence keeps its own tasks and "done" state, stable across refreshes.
        let occurrence = Int(startDate.timeIntervalSince1970)
        return CalendarEvent(
            id: "\(event.eventIdentifier ?? event.calendarItemIdentifier)@\(occurrence)",
            title: event.title ?? "",
            start: LocalDate(startDate, calendar: calendar),
            end: LocalDate(endDate, calendar: calendar),
            startTime: startTime,
            endTime: endTime,
            calendar: event.calendar?.calendarIdentifier
        )
    }
}

extension LocalDate {
    /// The local day of a date, in the given calendar (the iPhone's time zone by default).
    init(_ date: Date, calendar: Calendar = .current) {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        self.init(c.year ?? 2000, c.month ?? 1, c.day ?? 1)
    }

    static func today(calendar: Calendar = .current) -> LocalDate {
        LocalDate(Date(), calendar: calendar)
    }

    var components: DateComponents {
        DateComponents(year: year, month: month, day: day)
    }
}
