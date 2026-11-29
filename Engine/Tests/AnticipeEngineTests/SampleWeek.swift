@testable import AnticipeEngine

/// Une semaine type, entièrement fictive, qui reprend tous les cas du cahier des charges.
/// Lundi 7 décembre 2026 → dimanche 13 décembre 2026.
enum SampleWeek {
    static let monday = LocalDate(2026, 12, 7)

    static func day(_ offset: Int) -> LocalDate { monday.adding(days: offset) }

    static let settings = ScheduleSettings(
        missions: [.daycare(dropOffBy: TimeOfDay(9, 0), pickUpBy: TimeOfDay(18, 0), commuteMinutes: 30)],
        partnerCalendar: "Elle",
        remotePrefixes: ["LOIN"],
        remoteDeparture: TimeOfDay(16, 30)
    )

    /// Règles de test (fictives) en plus des règles par défaut.
    static let rules: [Rule] = DefaultRules.all + [
        Rule(
            id: "vermifuge",
            keywords: ["vermifuge"],
            steps: [RuleStep("Vérifier le stock", .daysBefore(3)), RuleStep("Le donner au chien", .daysBefore(0))],
            level: .urgent
        ),
        Rule(
            id: "eau",
            keywords: ["livraison d'eau"],
            steps: [RuleStep("Vérifier ce qu'il faut commander", .daysBefore(2))]
        ),
        Rule(
            id: "menage",
            keywords: ["menage"],
            steps: [RuleStep("Ranger la maison", .daysBefore(1))],
            level: .urgent
        ),
    ]

    private static func event(_ id: String, _ title: String, _ dayOffset: Int, time: TimeOfDay? = nil, calendar: String = "Famille", end: Int? = nil) -> CalendarEvent {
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
        // Lundi : pas de crèche, vermifuge du chien.
        event("lun-creche", "Pas de crèche", 0),
        event("lun-vermifuge", "Vermifuge", 0),
        // Mardi : nuit dans un lieu éloigné, livraison d'eau, ménage.
        event("mar-poste", "LOIN 18-8", 1, time: TimeOfDay(18), calendar: "Elle", end: 2),
        event("mar-eau", "Livraison d'eau", 1),
        event("mar-menage", "Ménage", 1, time: TimeOfDay(9)),
        // Mercredi : récup après la nuit, elle sort le soir.
        event("mer-poste", "Récup", 2, calendar: "Elle"),
        event("mer-soir", "Ciné 18h30", 2, calendar: "Elle"),
        // Jeudi : 10-18.
        event("jeu-poste", "10-18", 3, calendar: "Elle"),
        // Vendredi : congé, resto.
        event("ven-poste", "Congé", 4, calendar: "Elle"),
        event("ven-resto", "Resto cousin", 4, time: TimeOfDay(19, 30)),
        // Samedi : elle travaille, Saint-Nicolas chez les parents.
        event("sam-poste", "8-18", 5, calendar: "Elle"),
        event("sam-stnicolas", "Saint-Nicolas chez les parents", 5),
        // Dimanche : Saint-Nicolas tous ensemble, et un événement inconnu.
        event("dim-stnicolas", "Saint-Nicolas tous ensemble", 6),
        event("dim-inconnu", "Brocante", 6),
    ]
}
