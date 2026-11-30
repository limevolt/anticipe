import Foundation
import Observation
import UserNotifications
import AnticipeEngine

/// Holds what the screens show: calendar access and the forecast computed from the real calendar.
@MainActor
@Observable
final class AppModel {
    /// One model for the screens, the notification buttons and the background refresh.
    static let shared = AppModel()

    private(set) var access: CalendarReader.Access
    private(set) var today = LocalDate.today()
    private(set) var forecast: Forecast?
    /// Events read, from a week ago to the end of the longest rule delay.
    private(set) var events: [CalendarEvent] = []
    /// Rules applied: shipped ones and the user's own.
    private(set) var rules: [Rule] = []

    @ObservationIgnored let reader = CalendarReader()
    @ObservationIgnored private var observer: NSObjectProtocol?
    @ObservationIgnored private var scheduling: Task<Void, Never>?
    /// The event to show, opened from a notification.
    var openedEvent: CalendarEvent?
    /// A leg to decide, opened from a notification.
    var pendingDecision: LegDecision?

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
            // Stop a batch being added, then clear: nothing from the calendar stays scheduled.
            let previous = scheduling
            previous?.cancel()
            scheduling = Task {
                await previous?.value
                Notifications.removeAll()
            }
            return
        }
        if observer == nil {
            observer = reader.observeChanges { [weak self] in self?.refresh() }
        }
        let schedule = Preferences.scheduleSettings()
        let rules = UserData.rules(vocabulary: schedule.vocabulary)
        self.rules = rules
        let lookAhead = rules.flatMap(\.steps).map(\.offset.maxDays).max() ?? 0
        let events = reader.events(
            from: today.adding(days: -lookBack),
            through: today.adding(days: days + lookAhead),
            only: watchedCalendars(schedule)
        )
        self.events = events
        rememberShifts(in: events, schedule: schedule)
        let result = Planner(schedule: schedule, rules: rules).forecast(
            today: today, days: days, events: events, overrides: UserData.overrides
        )
        let ignored = UserData.ignoredEventIDs
        let forecast = Forecast(
            days: result.days,
            overdue: result.overdue,
            unsorted: result.unsorted.filter { !ignored.contains($0.id) },
            later: result.later
        )
        self.forecast = forecast
        scheduleNotifications(forecast)
    }

    /// Re-reads the calendar and waits until the notifications are scheduled (background refresh).
    func refreshNow() async {
        refresh()
        await notificationsScheduled()
    }

    /// Waits for the latest scheduling, including one started by a calendar change meanwhile.
    private func notificationsScheduled() async {
        while let task = scheduling {
            await task.value
            if scheduling == task { return }
        }
    }

    // MARK: Notifications

    /// Works out every reminder from the forecast and replaces the pending notifications.
    private func scheduleNotifications(_ forecast: Forecast) {
        let now = Moment.now()
        var snoozes = UserData.snoozes
        snoozes = snoozes.filter { $0.value > now }
        if snoozes.count != UserData.snoozes.count { UserData.snoozes = snoozes }
        let done = Store.doneTaskIDs()
        // The limit applies after empty recaps are dropped, so later reminders fill their places.
        var settings = Preferences.reminderSettings()
        let limit = settings.limit
        settings.limit = Int.max
        let planner = ReminderPlanner(settings: settings)
        let reminders = planner.reminders(for: forecast, now: now, done: done, snoozed: snoozes)
        var batch: [UNNotificationRequest] = []
        for reminder in reminders where batch.count < limit {
            if let content = notificationContent(for: reminder, done: done) {
                batch.append(Notifications.request(for: reminder, content: content))
            }
        }
        let requests = batch
        let previous = scheduling
        previous?.cancel()
        scheduling = Task {
            await previous?.value
            await Notifications.schedule(requests)
        }
        BackgroundRefresh.submit()
    }

    /// Marks a task done (or not) from a screen or a notification; its reminders stop.
    func setDone(_ done: Bool, taskID: String) {
        record(done, taskID: taskID)
        if done { Task { await Notifications.clearDelivered(taskID: taskID) } }
        refresh()
    }

    /// Stores the state of a task; a done task forgets its snooze.
    private func record(_ done: Bool, taskID: String) {
        Store.setDone(done, taskID: taskID)
        if done { UserData.snoozes[taskID] = nil }
    }

    /// A button or a tap on a notification. Returns once the notifications are rescheduled.
    func handleNotification(action: String, info: [String: String]) async {
        let now = Moment.now()
        let taskID = info["taskID"]
        switch action {
        case NotificationAction.done:
            guard let taskID else { return }
            record(true, taskID: taskID)
            await Notifications.clearDelivered(taskID: taskID)
        case NotificationAction.inOneHour:
            if let taskID { UserData.snoozes[taskID] = now.adding(minutes: 60) }
        case NotificationAction.tomorrow:
            if let taskID { UserData.snoozes[taskID] = now.adding(minutes: 24 * 60) }
        case NotificationAction.seen, UNNotificationDismissActionIdentifier:
            return
        default:
            // A tap: open the event the reminder is about, or ask who does a leg to decide.
            refresh()
            if let eventID = info["eventID"] {
                openedEvent = event(id: eventID)
            } else if let mission = info["missionID"], let leg = info["leg"].flatMap(Leg.init(rawValue:)),
                      let day = info["day"].flatMap(LocalDate.init(text:)) {
                pendingDecision = LegDecision(missionID: mission, leg: leg, date: day, isUndecided: true)
            }
            return
        }
        await refreshNow()
    }

    /// Work shifts known so far, earliest start first: one row each in the shift table.
    private(set) var knownShifts: [Shift] = UserData.knownShifts

    private func rememberShifts(in events: [CalendarEvent], schedule: ScheduleSettings) {
        let parser = ShiftParser(remotePrefixes: schedule.remotePrefixes, vocabulary: schedule.vocabulary)
        var known = Dictionary(UserData.knownShifts.compactMap { s in s.hoursKey.map { ($0, s) } }, uniquingKeysWith: { a, _ in a })
        for event in events where schedule.partnerCalendar == nil || event.calendar == schedule.partnerCalendar {
            if let shift = parser.parse(event.title), let key = shift.hoursKey, known[key] == nil {
                known[key] = Shift(kind: shift.kind)
            }
        }
        // A fixed order (start, then end) so rows never move while the user fills the table.
        let sorted = known.values.sorted { a, b in
            let (sa, sb) = (a.startTime ?? TimeOfDay(0), b.startTime ?? TimeOfDay(0))
            if sa != sb { return sa < sb }
            return (a.endTime ?? TimeOfDay(0)) < (b.endTime ?? TimeOfDay(0))
        }
        if sorted.map(\.hoursKey) != knownShifts.map(\.hoursKey) {
            knownShifts = sorted
            UserData.knownShifts = sorted
        }
    }

    /// What "Automatic" gives for a row of the shift table.
    func automatic(_ leg: Leg, shift: Shift?, afterNight: Bool) -> Person? {
        let schedule = Preferences.scheduleSettings()
        guard let mission = schedule.missions.first else { return nil }
        return ShiftEngine(settings: schedule).automatic(leg, shift: shift, afterNight: afterNight, mission: mission)
    }

    /// The calendars the user watches, plus the one holding the shifts.
    private func watchedCalendars(_ schedule: ScheduleSettings) -> Set<String> {
        var watched = UserData.watchedCalendarIDs
        if !watched.isEmpty, let shifts = schedule.partnerCalendar { watched.insert(shifts) }
        return watched
    }

    /// Events of one day, all-day ones first, then by time.
    func events(on date: LocalDate) -> [CalendarEvent] {
        events.filter { $0.covers(date) }.sorted { a, b in
            switch (a.startTime, b.startTime) {
            case (nil, nil): a.title < b.title
            case (nil, _): true
            case (_, nil): false
            case let (x?, y?): x < y
            }
        }
    }

    /// Tasks produced for one event.
    func tasks(for event: CalendarEvent) -> [PlannedTask] {
        guard let forecast else { return [] }
        return (forecast.overdue + forecast.days.flatMap(\.tasks)).filter { $0.eventID == event.id }
    }

    func event(id: String) -> CalendarEvent? { events.first { $0.id == id } }

    func rule(id: String) -> Rule? { rules.first { $0.id == id } }

    /// Decides who does a leg on a day; `nil` goes back to the shift table.
    func decide(_ leg: Leg, mission: String, on date: LocalDate, person: Person?) {
        var overrides = UserData.overrides.filter { !($0.date == date && $0.missionID == mission && $0.leg == leg) }
        // Old decisions are of no use anymore.
        overrides.removeAll { $0.date < today.adding(days: -7) }
        if let person { overrides.append(AssignmentOverride(date: date, missionID: mission, leg: leg, person: person)) }
        UserData.overrides = overrides
        refresh()
    }

    /// "Nothing to prepare" for this event: it leaves the list to sort.
    func ignore(_ event: CalendarEvent) {
        UserData.ignoredEventIDs.insert(event.id)
        refresh()
    }

    /// Events of the coming two weeks with how the engine reads each one (diagnostics screen).
    func diagnostics() -> [(raw: CalendarReader.RawEvent, reading: EventReading)] {
        let schedule = Preferences.scheduleSettings()
        let parser = ShiftParser(remotePrefixes: schedule.remotePrefixes)
        let rules = self.rules
        let consumed = Set(forecast?.days.flatMap(\.plan.consumedEventIDs) ?? [])
        return reader.rawEvents(from: today, through: today.adding(days: days)).map { raw in
            let reading: EventReading
            if parser.parse(raw.event.title) != nil {
                reading = raw.event.calendar == schedule.partnerCalendar ? .shift : .shiftElsewhere
            } else if consumed.contains(raw.event.id) {
                reading = .shift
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
