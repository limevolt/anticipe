/// Une tâche de préparation produite par une règle.
public struct PlannedTask: Hashable, Sendable, Codable, Identifiable {
    /// Stable d'une lecture à l'autre : règle + événement + étape. Sert à retenir « Fait ».
    public let id: String
    public let action: String
    /// Jour où il faut le faire.
    public let due: LocalDate
    public let level: AlertLevel
    public let ruleID: String
    public let eventID: String
    public let eventTitle: String
    public let eventDate: LocalDate
}

/// Applique les règles aux événements et repère ceux qu'aucune règle ne couvre.
public struct RuleEngine: Sendable {
    public var rules: [Rule]

    public init(rules: [Rule]) {
        self.rules = rules
    }

    /// Toutes les tâches des événements donnés, triées par jour puis par niveau (le plus insistant d'abord).
    public func tasks(for events: [CalendarEvent]) -> [PlannedTask] {
        var tasks: [PlannedTask] = []
        for event in events {
            for rule in rules where rule.matches(event) {
                for (index, step) in rule.steps.enumerated() {
                    tasks.append(PlannedTask(
                        id: "\(rule.id)|\(event.id)|\(index)",
                        action: step.action,
                        due: step.offset.date(before: event.start),
                        level: rule.level,
                        ruleID: rule.id,
                        eventID: event.id,
                        eventTitle: event.title,
                        eventDate: event.start
                    ))
                }
            }
        }
        return tasks.sorted { a, b in
            if a.due != b.due { return a.due < b.due }
            if a.level != b.level { return a.level > b.level }
            return a.id < b.id
        }
    }

    /// Événements sans règle, à proposer « à trier ». `ignoring` : ceux déjà compris ailleurs (postes, annulations).
    public func unsorted(_ events: [CalendarEvent], ignoring: Set<String> = []) -> [CalendarEvent] {
        events.filter { event in
            !ignoring.contains(event.id) && !rules.contains { $0.matches(event) }
        }
    }
}
