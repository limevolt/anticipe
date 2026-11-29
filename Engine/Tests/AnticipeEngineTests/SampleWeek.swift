@testable import AnticipeEngine

/// A fully fictional sample week covering every case of the spec, written as a French calendar
/// (the default vocabulary). Monday, December 7, 2026 → Sunday, December 13, 2026.
enum SampleWeek {
    static let monday = LocalDate(2026, 12, 7)

    static func day(_ offset: Int) -> LocalDate { monday.adding(days: offset) }

    static let settings = ScheduleSettings(
        missions: [.daycare(dropOffBy: TimeOfDay(9, 0), pickUpBy: TimeOfDay(18, 0), commuteMinutes: 30)],
        partnerCalendar: "Partner",
        remotePrefixes: ["FAR"],
        remoteDeparture: TimeOfDay(16, 30)
    )

    /// Test rules (fictional) on top of the default ones.
    static let rules: [Rule] = Vocabulary.french.defaultRules + [
        Rule(
            id: "dewormer",
            keywords: ["dewormer"],
            steps: [RuleStep("Check the stock", .daysBefore(3)), RuleStep("Give it to the dog", .daysBefore(0))],
            level: .urgent
        ),
        Rule(
            id: "water",
            keywords: ["water delivery"],
            steps: [RuleStep("Check what to order", .daysBefore(2))]
        ),
        Rule(
            id: "cleaning",
            keywords: ["cleaning"],
            steps: [RuleStep("Tidy up the house", .daysBefore(1))],
            level: .urgent
        ),
    ]

    private static func event(_ id: String, _ title: String, _ dayOffset: Int, time: TimeOfDay? = nil, calendar: String = "Family", end: Int? = nil) -> CalendarEvent {
        CalendarEvent(
            id: id,
            title: title,
            start: day(dayOffset),
            end: end.map(day),
            startTime: time,
            calendar: calendar
        )
    }

    static let events: [CalendarEvent] = [
        // Monday: no daycare, dog dewormer.
        event("mon-daycare", "Pas de crèche", 0),
        event("mon-dewormer", "Dewormer", 0),
        // Tuesday: remote night shift, water delivery, cleaning.
        event("tue-shift", "FAR 18-8", 1, time: TimeOfDay(18), calendar: "Partner", end: 2),
        event("tue-water", "Water delivery", 1),
        event("tue-cleaning", "Cleaning", 1, time: TimeOfDay(9)),
        // Wednesday: recovery after the night, partner goes out in the evening.
        event("wed-shift", "Récup", 2, calendar: "Partner"),
        event("wed-evening", "Cinema 18h30", 2, calendar: "Partner"),
        // Thursday: 10-18.
        event("thu-shift", "10-18", 3, calendar: "Partner"),
        // Friday: day off, restaurant.
        event("fri-shift", "Congé", 4, calendar: "Partner"),
        event("fri-restaurant", "Resto", 4, time: TimeOfDay(19, 30)),
        // Saturday: partner works, Saint Nicholas with the grandparents.
        event("sat-shift", "8-18", 5, calendar: "Partner"),
        event("sat-stnicholas", "Saint-Nicolas", 5),
        // Sunday: Saint Nicholas all together, and an unknown event.
        event("sun-stnicholas", "Saint-Nicolas", 6),
        event("sun-unknown", "Flea market", 6),
    ]
}
