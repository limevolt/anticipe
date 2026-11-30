/// Everything to know about one day: who does what, and the preparations due that day.
public struct DayAgenda: Hashable, Sendable {
    public let plan: DayPlan
    public let tasks: [PlannedTask]
}

/// The result of one read of the calendar.
public struct Forecast: Hashable, Sendable {
    public let days: [DayAgenda]
    /// Tasks whose day has already passed (preparation that was due before today).
    public let overdue: [PlannedTask]
    /// Events no rule covers: to sort.
    public let unsorted: [CalendarEvent]
    /// Tasks due after the period shown (a gift to buy three weeks ahead): reminders only.
    public let later: [PlannedTask]

    public init(days: [DayAgenda], overdue: [PlannedTask], unsorted: [CalendarEvent], later: [PlannedTask] = []) {
        self.days = days
        self.overdue = overdue
        self.unsorted = unsorted
        self.later = later
    }
}

/// Engine entry point: reads the coming days and combines shifts and rules.
public struct Planner: Sendable {
    public var schedule: ScheduleSettings
    public var rules: [Rule]

    public init(schedule: ScheduleSettings, rules: [Rule]) {
        self.schedule = schedule
        self.rules = rules
    }

    /// - Parameters:
    ///   - today: first day shown.
    ///   - days: number of days to read (14 by default).
    ///   - events: events of the period, plus one week before for night shifts and overdue tasks.
    public func forecast(
        today: LocalDate,
        days: Int = 14,
        events: [CalendarEvent],
        overrides: [AssignmentOverride] = []
    ) -> Forecast {
        let shifts = ShiftEngine(settings: schedule)
        let ruleEngine = RuleEngine(rules: rules)
        let last = today.adding(days: max(days, 1) - 1)

        // Look far enough ahead for a "two weeks before" step to land in the period.
        let lookAhead = rules.flatMap(\.steps).map(\.offset.maxDays).max() ?? 0
        let plans = shifts.plan(from: today, days: days, events: events, overrides: overrides)
        // The other parent's shifts and evenings do not trigger rules, including beyond the period.
        let consumed = shifts.plan(from: today, days: days + lookAhead, events: events, overrides: overrides)
            .reduce(into: Set<String>()) { $0.formUnion($1.consumedEventIDs) }

        let ruleEvents = events.filter { !consumed.contains($0.id) && $0.start >= today && $0.start <= last.adding(days: lookAhead) }
        let tasks = ruleEngine.tasks(for: ruleEvents)

        let agenda = plans.map { plan in
            DayAgenda(plan: plan, tasks: tasks.filter { $0.due == plan.date })
        }
        let overdue = tasks.filter { $0.due < today }
        let upcoming = events.filter { $0.start >= today && $0.start <= last }
        return Forecast(
            days: agenda,
            overdue: overdue,
            unsorted: ruleEngine.unsorted(upcoming, ignoring: consumed),
            later: tasks.filter { $0.due > last }
        )
    }
}
