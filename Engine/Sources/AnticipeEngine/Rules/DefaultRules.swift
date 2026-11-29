/// Règles proposées à l'installation. Génériques : les règles personnelles
/// (prénoms, médicaments, fournisseurs) s'ajoutent sur le téléphone, par dictée, et n'en sortent jamais.
public enum DefaultRules {
    public static let all: [Rule] = [
        Rule(
            id: "repas",
            keywords: ["repas", "diner", "souper", "chez", "resto", "restaurant", "barbecue"],
            steps: [
                RuleStep("Demander ce qu'il faut amener", .daysBefore(3)),
                RuleStep("Prévoir un petit cadeau", .daysBefore(1)),
            ]
        ),
        Rule(
            id: "saint-nicolas",
            keywords: ["saint nicolas", "st nicolas"],
            steps: [
                RuleStep("Demander à la famille s'il faut préparer quelque chose", .daysBefore(5)),
                RuleStep("Acheter le cadeau du petit", .daysBefore(5)),
            ]
        ),
        Rule(
            id: "anniversaire",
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
            id: "sejour",
            keywords: ["week end", "weekend", "sejour", "vacances", "voyage"],
            multiDayOnly: true,
            steps: [RuleStep("Faire la liste des valises", .daysBefore(2))]
        ),
        Rule(
            id: "travaux",
            keywords: ["travaux", "bricolage"],
            steps: [
                RuleStep("Lister le matériel", .daysBefore(7)),
                RuleStep("Passer au magasin", .daysBefore(3)),
                RuleStep("Sortir les outils", .daysBefore(1)),
            ]
        ),
    ]
}
