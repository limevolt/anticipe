/// A preparation task produced by a rule.
public struct PlannedTask: Hashable, Sendable, Codable, Identifiable {
    /// Stable across reads: rule + event + step. Used to remember what is done.
    public let id: String
    public let action: String
    /// Day it has to be done.
    public let due: LocalDate
    public let level: AlertLevel
    public let ruleID: String
    public let eventID: String
    public let eventTitle: String
    public let eventDate: LocalDate
    /// Start time of the event, `nil` for an all-day event.
    public var eventTime: TimeOfDay? = nil
}

/// Applies rules to events and spots the ones no rule covers.
public struct RuleEngine: Sendable {
    public var rules: [Rule]

    public init(rules: [Rule]) {
        self.rules = rules
    }

    /// All tasks for the given events, sorted by day then by level (most insistent first).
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
                        eventDate: event.start,
                        eventTime: event.startTime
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

    /// Events with no rule, to offer as "to sort". `ignoring`: those already understood elsewhere (shifts, cancellations).
    public func unsorted(_ events: [CalendarEvent], ignoring: Set<String> = []) -> [CalendarEvent] {
        events.filter { event in
            !ignoring.contains(event.id) && !rules.contains { $0.matches(event) }
        }
    }
}
