/// Tout ce qu'il faut savoir pour un jour : qui fait quoi, et les préparations à faire ce jour-là.
public struct DayAgenda: Hashable, Sendable {
    public let plan: DayPlan
    public let tasks: [PlannedTask]
}

/// Le résultat d'une lecture de l'agenda.
public struct Forecast: Hashable, Sendable {
    public let days: [DayAgenda]
    /// Tâches dont le jour est déjà passé (préparation qu'il fallait faire avant aujourd'hui).
    public let overdue: [PlannedTask]
    /// Événements qu'aucune règle ne couvre : à trier.
    public let unsorted: [CalendarEvent]
}

/// Point d'entrée du moteur : relit les prochains jours et assemble horaires et règles.
public struct Planner: Sendable {
    public var schedule: ScheduleSettings
    public var rules: [Rule]

    public init(schedule: ScheduleSettings, rules: [Rule]) {
        self.schedule = schedule
        self.rules = rules
    }

    /// - Parameters:
    ///   - today: premier jour affiché.
    ///   - days: nombre de jours à relire (14 par défaut).
    ///   - events: événements de la période, plus une semaine avant pour les postes de nuit et les tâches en retard.
    public func forecast(
        today: LocalDate,
        days: Int = 14,
        events: [CalendarEvent],
        overrides: [AssignmentOverride] = []
    ) -> Forecast {
        let shifts = ShiftEngine(settings: schedule)
        let ruleEngine = RuleEngine(rules: rules)
        let last = today.adding(days: max(days, 1) - 1)

        let plans = shifts.plan(from: today, days: days, events: events, overrides: overrides)
        let consumed = plans.reduce(into: Set<String>()) { $0.formUnion($1.consumedEventIDs) }

        // Postes et soirées de l'autre parent ne déclenchent pas de règles.
        // Assez loin pour qu'une étape « deux semaines avant » tombe dans la période.
        let lookAhead = rules.flatMap(\.steps).map(\.offset.maxDays).max() ?? 0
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
            unsorted: ruleEngine.unsorted(upcoming, ignoring: consumed)
        )
    }
}
