// French vocabulary: how shifts, cancellations and dictated rules are written in French calendars.

extension Vocabulary {
    public static let french = Vocabulary(
        recoveryWords: ["recup", "recuperation"],
        dayOffWords: ["conge", "conges", "vacances", "off"],
        workWords: ["travail", "boulot", "taf", "job", "poste", "service", "garde", "shift"],
        rangeWords: ["a", "au", "jusqu'a"],
        cancelPrefix: "pas de",
        triggerMarkers: [
            "quand je vois", "quand il y a", "quand j'ai", "si je vois", "chaque fois que je vois",
        ],
        actionMarkers: [
            "rappelle-moi", "rappelle moi", "rappelle-nous", "fais-moi penser", "fais moi penser",
        ],
        levelMarkers: [
            ("c'est critique", .alarm), ("c est critique", .alarm), ("cest critique", .alarm),
            ("c'est urgent", .urgent), ("c est urgent", .urgent), ("cest urgent", .urgent),
        ],
        fixedDelays: [
            ("l'avant-veille", .daysBefore(2)),
            ("l'avant veille", .daysBefore(2)),
            ("la veille", .daysBefore(1)),
            ("le jour meme", .daysBefore(0)),
            ("le jour j", .daysBefore(0)),
        ],
        delayUnits: [("mois", Vocabulary.monthUnit), ("semaines", 7), ("semaine", 7), ("jours", 1), ("jour", 1)],
        beforeWord: "avant",
        weekdayDelayTemplates: ["le {day} avant", "le {day} d'avant"],
        weekdayNames: [
            "lundi": .monday, "mardi": .tuesday, "mercredi": .wednesday, "jeudi": .thursday,
            "vendredi": .friday, "samedi": .saturday, "dimanche": .sunday,
        ],
        numberWords: [
            "un": 1, "une": 1, "deux": 2, "trois": 3, "quatre": 4, "cinq": 5,
            "six": 6, "sept": 7, "huit": 8, "neuf": 9, "dix": 10, "quinze": 15,
        ],
        keywordSeparators: [" ou ", " et "],
        actionLinks: ["de ", "d'", "à ", "a "],
        defaultMissionName: "Crèche",
        defaultRules: frenchDefaultRules
    )

    /// Generic rules offered on first launch. Personal rules are created on the phone and never leave it.
    private static let frenchDefaultRules: [Rule] = [
        Rule(
            id: "meal",
            keywords: ["repas", "diner", "souper", "chez", "resto", "restaurant", "barbecue"],
            steps: [
                RuleStep("Demander ce qu'il faut amener", .daysBefore(3)),
                RuleStep("Prévoir un petit cadeau", .daysBefore(1)),
            ]
        ),
        Rule(
            id: "saint-nicholas",
            keywords: ["saint nicolas", "st nicolas"],
            steps: [
                RuleStep("Demander à la famille s'il faut préparer quelque chose", .daysBefore(5)),
                RuleStep("Acheter le cadeau du petit", .daysBefore(5)),
            ]
        ),
        Rule(
            id: "birthday",
            keywords: ["anniversaire", "anniv"],
            steps: [RuleStep("Acheter un cadeau", .daysBefore(3))]
        ),
        Rule(
            id: "medical",
            keywords: ["radio", "irm", "echographie", "medecin", "docteur", "dentiste", "pediatre", "rdv"],
            steps: [RuleStep("Préparer la prescription et la carte d'identité", .daysBefore(1))],
            level: .urgent
        ),
        Rule(
            id: "trip",
            keywords: ["week end", "weekend", "sejour", "vacances", "voyage"],
            multiDayOnly: true,
            steps: [RuleStep("Faire la liste des valises", .daysBefore(2))]
        ),
        Rule(
            id: "diy",
            keywords: ["travaux", "bricolage"],
            steps: [
                RuleStep("Lister le matériel", .daysBefore(7)),
                RuleStep("Passer au magasin", .daysBefore(3)),
                RuleStep("Sortir les outils", .daysBefore(1)),
            ]
        ),
    ]
}
