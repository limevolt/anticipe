import Foundation
import Observation
import AnticipeEngine

/// Holds what the screens show: calendar access and the forecast computed from the real calendar.
@MainActor
@Observable
final class AppModel {
    private(set) var access: CalendarReader.Access
    private(set) var today = LocalDate.today()
    private(set) var forecast: Forecast?

    @ObservationIgnored let reader = CalendarReader()
    @ObservationIgnored private var observer: NSObjectProtocol?

    /// Days shown, and how far back events are read (night shifts, overdue preparations).
    private let days = 14
    private let lookBack = 7

    init() {
        access = reader.access
    }

    func requestAccess() async {
        access = await reader.requestAccess()
        refresh()
    }

    /// Re-reads the calendar and recomputes the forecast. Called on launch, on a new day,
    /// when the app comes back, and whenever the Calendar changes.
    func refresh() {
        access = reader.access
        today = LocalDate.today()
        guard access == .granted else {
            forecast = nil
            return
        }
        if observer == nil {
            observer = reader.observeChanges { [weak self] in self?.refresh() }
        }
        let schedule = Preferences.scheduleSettings()
        let rules = schedule.vocabulary.defaultRules
        let lookAhead = rules.flatMap(\.steps).map(\.offset.maxDays).max() ?? 0
        let events = reader.events(
            from: today.adding(days: -lookBack),
            through: today.adding(days: days + lookAhead)
        )
        forecast = Planner(schedule: schedule, rules: rules).forecast(today: today, days: days, events: events)
    }

    /// Events of the coming two weeks with how the engine reads each one (diagnostics screen).
    func diagnostics() -> [(raw: CalendarReader.RawEvent, reading: EventReading)] {
        let schedule = Preferences.scheduleSettings()
        let parser = ShiftParser(remotePrefixes: schedule.remotePrefixes)
        let rules = schedule.vocabulary.defaultRules
        return reader.rawEvents(from: today, through: today.adding(days: days)).map { raw in
            let reading: EventReading
            if parser.parse(raw.event.title) != nil {
                reading = raw.event.calendar == schedule.partnerCalendar ? .shift : .shiftElsewhere
            } else if rules.contains(where: { $0.matches(raw.event) }) {
                reading = .rule
            } else {
                reading = .toSort
            }
            return (raw, reading)
        }
    }

    /// Number of shifts found per calendar over the coming month, to help pick the right one.
    /// One read of the Calendar for all calendars.
    func shiftCounts() -> [String: Int] {
        let parser = ShiftParser(remotePrefixes: Preferences.scheduleSettings().remotePrefixes)
        var counts: [String: Int] = [:]
        for event in reader.events(from: today, through: today.adding(days: 30)) where parser.parse(event.title) != nil {
            if let calendar = event.calendar { counts[calendar, default: 0] += 1 }
        }
        return counts
    }
}

/// How the engine reads one calendar event (diagnostics screen).
enum EventReading {
    case shift, shiftElsewhere, rule, toSort
}
