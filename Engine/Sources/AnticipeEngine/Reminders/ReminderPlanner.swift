/// A moment, to the minute, in local time.
public struct Moment: Hashable, Comparable, Sendable, Codable, CustomStringConvertible {
    public let date: LocalDate
    public let time: TimeOfDay

    public init(_ date: LocalDate, _ time: TimeOfDay) {
        self.date = date
        self.time = time
    }

    /// Minutes since January 1, 1970 at midnight.
    public var minuteNumber: Int { date.dayNumber * 1440 + time.minutes }

    public init(minuteNumber: Int) {
        let day = minuteNumber >= 0 ? minuteNumber / 1440 : (minuteNumber - 1439) / 1440
        self.date = LocalDate(dayNumber: day)
        self.time = TimeOfDay(minutes: minuteNumber - day * 1440)
    }

    /// Crosses midnight when needed.
    public func adding(minutes: Int) -> Moment {
        Moment(minuteNumber: minuteNumber + minutes)
    }

    public static func < (lhs: Moment, rhs: Moment) -> Bool { lhs.minuteNumber < rhs.minuteNumber }

    public var description: String { "\(date) \(time)" }
}

/// When and how insistently to remind. Starting values, to adjust with use.
public struct ReminderSettings: Hashable, Sendable {
    /// Time of the reminder for a task due before the day of the event ("the day before, at 20:00").
    public var taskTime: TimeOfDay
    /// Time of the reminder for a task due the day of the event.
    public var sameDayTime: TimeOfDay
    /// The evening recap of tomorrow, if wanted.
    public var briefTime: TimeOfDay
    public var briefEnabled: Bool
    /// Urgent: minutes between two reminders, and how many reminders at most.
    public var urgentEvery: Int
    public var urgentCount: Int
    /// Warning before leaving work, in minutes, and how insistent.
    public var leaveWorkLead: Int
    public var leaveWorkLevel: AlertLevel
    /// Warning before a drop-off or pick-up you do, in minutes.
    public var dropOffLead: Int
    /// A leg still to decide is announced this many days ahead, every evening until the recap
    /// of the day before (1: the recap only).
    public var undecidedDaysAhead: Int
    /// iOS keeps 64 pending notifications per app: the nearest ones win.
    public var limit: Int

    public init(
        taskTime: TimeOfDay = TimeOfDay(20, 0),
        sameDayTime: TimeOfDay = TimeOfDay(8, 0),
        briefTime: TimeOfDay = TimeOfDay(20, 30),
        briefEnabled: Bool = true,
        urgentEvery: Int = 10,
        urgentCount: Int = 6,
        leaveWorkLead: Int = 15,
        leaveWorkLevel: AlertLevel = .alarm,
        dropOffLead: Int = 30,
        undecidedDaysAhead: Int = 3,
        limit: Int = 60
    ) {
        self.taskTime = taskTime
        self.sameDayTime = sameDayTime
        self.briefTime = briefTime
        self.briefEnabled = briefEnabled
        self.urgentEvery = urgentEvery
        self.urgentCount = urgentCount
        self.leaveWorkLead = leaveWorkLead
        self.leaveWorkLevel = leaveWorkLevel
        self.dropOffLead = dropOffLead
        self.undecidedDaysAhead = undecidedDaysAhead
        self.limit = limit
    }
}

/// One notification to schedule. The app turns it into words.
public struct Reminder: Hashable, Sendable, Identifiable {
    public enum Kind: Hashable, Sendable {
        /// Something to prepare. `attempt` starts at 1; `daysLeft` until the event, from the reminder's day.
        case task(PlannedTask, attempt: Int, daysLeft: Int)
        /// The evening recap of the next day.
        case brief(DayAgenda)
        /// Nobody is set yet for a drop-off or pick-up that day.
        case undecided(LocalDate, [UndecidedLeg], daysLeft: Int)
        /// Time to leave work.
        case leaveWork(LocalDate, at: TimeOfDay, reason: DayNote.Reason?)
        /// A drop-off or pick-up you do that day.
        case leg(LocalDate, Assignment)
    }

    /// Unique per notification.
    public let id: String
    /// Notifications that replace one another (a task and its follow-ups).
    public let thread: String
    public let fire: Moment
    public let level: AlertLevel
    public let kind: Kind

    public var taskID: String? {
        if case let .task(task, _, _) = kind { return task.id }
        return nil
    }

    public var eventID: String? {
        if case let .task(task, _, _) = kind { return task.eventID }
        return nil
    }

    /// The day the reminder is about (the event's day, or the day of the shift).
    public var day: LocalDate {
        switch kind {
        case let .task(task, _, _): task.eventDate
        case let .brief(agenda): agenda.plan.date
        case let .undecided(date, _, _), let .leaveWork(date, _, _), let .leg(date, _): date
        }
    }
}

/// Works out every notification from one read of the calendar: the three moments of a task
/// (well ahead, the evening before, the day itself), the evening recap, legs to decide,
/// and the time to leave work. Pure: the app schedules what comes out and starts again
/// whenever the calendar, a rule or a task changes.
public struct ReminderPlanner: Sendable {
    public var settings: ReminderSettings

    public init(settings: ReminderSettings = ReminderSettings()) {
        self.settings = settings
    }

    /// - Parameters:
    ///   - now: nothing is scheduled at or before this moment.
    ///   - done: identifiers of the tasks marked done.
    ///   - snoozed: tasks put off by hand ("In 1 hour", "Tomorrow"), with the moment chosen.
    public func reminders(
        for forecast: Forecast,
        now: Moment,
        done: Set<String> = [],
        snoozed: [String: Moment] = [:]
    ) -> [Reminder] {
        var reminders: [Reminder] = []

        let tasks = forecast.overdue + forecast.days.flatMap(\.tasks) + forecast.later
        var seen = Set<String>()
        for task in tasks where !done.contains(task.id) && seen.insert(task.id).inserted {
            reminders += self.reminders(for: task, now: now, snoozed: snoozed[task.id])
        }

        for agenda in forecast.days {
            reminders += dayReminders(agenda, now: now)
        }

        let upcoming = reminders.filter { $0.fire > now }.sorted { a, b in
            if a.fire != b.fire { return a.fire < b.fire }
            if a.level != b.level { return a.level > b.level }
            return a.id < b.id
        }
        return Array(upcoming.prefix(max(settings.limit, 0)))
    }

    // MARK: Tasks

    /// When a task is first announced: the evening for a task due before the event, the morning
    /// (or an hour before an early event) for a task due the same day. Never before 06:00:
    /// for an event that early, the evening before.
    func firstMoment(of task: PlannedTask) -> Moment {
        guard task.due >= task.eventDate else { return Moment(task.due, settings.taskTime) }
        let morning = Moment(task.due, settings.sameDayTime)
        guard let start = task.eventTime else { return morning }
        let hourBefore = Moment(task.due, start).adding(minutes: -60)
        if hourBefore >= morning { return morning }
        if hourBefore.time >= TimeOfDay(6, 0), hourBefore.date == task.due { return hourBefore }
        return Moment(task.due.adding(days: -1), settings.taskTime)
    }

    func reminders(for task: PlannedTask, now: Moment, snoozed: Moment?) -> [Reminder] {
        // Nothing once the event has started (or its day is over, for an all-day event).
        let end = task.eventTime.map { Moment(task.eventDate, $0) } ?? Moment(task.eventDate.adding(days: 1), TimeOfDay(0))
        guard end > now else { return [] }

        var moments: [Moment]
        if let snoozed, snoozed > now {
            moments = repeats(from: snoozed, level: task.level)
        } else {
            let first = firstMoment(of: task)
            moments = repeats(from: first, level: task.level)
            if task.level == .normal, first.date < task.eventDate {
                // One follow-up the next day, the morning of the event if that is the next day.
                let next = first.date.adding(days: 1)
                let followUp = next == task.eventDate ? firstMoment(of: sameDay(task)) : Moment(next, settings.taskTime)
                if followUp > first { moments.append(followUp) }
            }
            if moments.allSatisfy({ $0 <= now }) {
                // Late and not done: once more at the next usual time before the event.
                let slots = [
                    Moment(now.date, TimeOfDay(12, 0)),
                    Moment(now.date, settings.taskTime),
                    Moment(now.date.adding(days: 1), settings.sameDayTime),
                ]
                if let next = slots.first(where: { $0 > now && $0 < end }) {
                    moments = repeats(from: next, level: task.level)
                }
            }
        }

        return moments
            .filter { $0 > now && $0 < end }
            .enumerated()
            .map { index, moment in
                Reminder(
                    id: "task|\(task.id)|\(index)",
                    thread: "task|\(task.id)",
                    fire: moment,
                    level: task.level,
                    kind: .task(task, attempt: index + 1, daysLeft: moment.date.days(until: task.eventDate))
                )
            }
    }

    /// Urgent and Alarm come back every few minutes; Normal once.
    private func repeats(from first: Moment, level: AlertLevel) -> [Moment] {
        guard level != .normal else { return [first] }
        return (0 ..< max(settings.urgentCount, 1)).map { first.adding(minutes: $0 * settings.urgentEvery) }
    }

    /// The same task, as if it were due the day of the event.
    private func sameDay(_ task: PlannedTask) -> PlannedTask {
        PlannedTask(
            id: task.id, action: task.action, due: task.eventDate, level: task.level, ruleID: task.ruleID,
            eventID: task.eventID, eventTitle: task.eventTitle, eventDate: task.eventDate, eventTime: task.eventTime
        )
    }

    // MARK: Days

    private func dayReminders(_ agenda: DayAgenda, now: Moment) -> [Reminder] {
        let plan = agenda.plan
        let date = plan.date
        var reminders: [Reminder] = []

        // The evening before: tomorrow in a few words.
        if settings.briefEnabled { reminders.append(Reminder(
            id: "brief|\(date)",
            thread: "brief",
            fire: Moment(date.adding(days: -1), settings.briefTime),
            level: .normal,
            kind: .brief(agenda)
        )) }

        // A leg to decide: a few days ahead, every evening, until the evening recap takes over.
        if !plan.undecided.isEmpty {
            // Without the recap, the evening before is announced too.
            let last = settings.briefEnabled ? 2 : 1
            for daysLeft in stride(from: settings.undecidedDaysAhead, through: last, by: -1) {
                reminders.append(Reminder(
                    id: "undecided|\(date)|\(daysLeft)",
                    thread: "day|\(date)",
                    fire: Moment(date.adding(days: -daysLeft), settings.taskTime),
                    level: .normal,
                    kind: .undecided(date, plan.undecided, daysLeft: daysLeft)
                ))
            }
        }

        // The day itself: the legs you do, and when to leave work. A pick-up already announced
        // by "leave work" is not announced twice.
        let leavesWork = plan.notes.contains { note in
            switch note {
            case .leaveWork, .leaveWorkUsually: true
            default: false
            }
        }
        for assignment in plan.assignments where assignment.person == .me {
            if assignment.leg == .pickUp, leavesWork { continue }
            // Missing it is not an option: as insistent as leaving work, ahead then on time.
            for (step, lead) in [settings.dropOffLead, 0].enumerated() {
                reminders.append(Reminder(
                    id: "\(assignment.leg.rawValue)|\(date)|\(assignment.missionID)|\(step)",
                    thread: "day|\(date)",
                    fire: Moment(date, assignment.usual).adding(minutes: -lead),
                    level: settings.leaveWorkLevel,
                    kind: .leg(date, assignment)
                ))
            }
        }
        for (index, note) in plan.notes.enumerated() {
            switch note {
            case let .leaveWork(at, reason):
                // Warned ahead, then at the time itself.
                for (step, lead) in [settings.leaveWorkLead, 0].enumerated() {
                    reminders.append(Reminder(
                        id: "leave|\(date)|\(index)|\(step)",
                        thread: "day|\(date)",
                        fire: Moment(date, at).adding(minutes: -lead),
                        level: settings.leaveWorkLevel,
                        kind: .leaveWork(date, at: at, reason: reason)
                    ))
                }
            case let .leaveWorkUsually(at):
                // The time actually used: as insistent as the latest departure, which stays as a last call.
                for (step, lead) in [settings.leaveWorkLead, 0].enumerated() {
                    reminders.append(Reminder(
                        id: "leave|\(date)|\(index)|\(step)",
                        thread: "day|\(date)",
                        fire: Moment(date, at).adding(minutes: -lead),
                        level: settings.leaveWorkLevel,
                        kind: .leaveWork(date, at: at, reason: nil)
                    ))
                }
            default:
                break
            }
        }
        return reminders.filter { $0.fire > now }
    }
}
