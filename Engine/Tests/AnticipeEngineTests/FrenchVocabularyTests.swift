import XCTest
@testable import AnticipeEngine

/// Inputs written the way a French calendar and French dictation produce them.
final class FrenchVocabularyTests: XCTestCase {
    func testShiftWords() {
        let parser = ShiftParser(vocabulary: .french)
        XCTAssertEqual(parser.parse("Récup")?.kind, .recovery)
        XCTAssertEqual(parser.parse("CONGÉ")?.kind, .dayOff)
    }

    func testCancellation() {
        let monday = LocalDate(2026, 12, 7)
        let events = [CalendarEvent(id: "c", title: "Pas de crèche", start: monday)]
        let plan = ShiftEngine(settings: ScheduleSettings()).plan(monday, events: events)
        XCTAssertEqual(plan.cancelledMissions, ["daycare"])
    }

    func testReferenceSentence() {
        let draft = RuleParser.parse("Quand je vois Ménage, rappelle-moi de ranger la maison la veille.")
        XCTAssertEqual(draft.keywords, ["Ménage"])
        XCTAssertEqual(draft.action, "ranger la maison")
        XCTAssertEqual(draft.offset, .daysBefore(1))
        XCTAssertEqual(draft.level, .normal)
        XCTAssertTrue(draft.isComplete)
    }

    func testCountsAndLevels() {
        let a = RuleParser.parse("Quand je vois vermifuge, rappelle-moi de vérifier le stock 3 jours avant, c'est urgent")
        XCTAssertEqual(a.action, "vérifier le stock")
        XCTAssertEqual(a.offset, .daysBefore(3))
        XCTAssertEqual(a.level, .urgent)

        let b = RuleParser.parse("quand je vois piscine rappelle moi d'acheter des couches une semaine avant c’est critique")
        XCTAssertEqual(b.keywords, ["piscine"])
        XCTAssertEqual(b.action, "acheter des couches")
        XCTAssertEqual(b.offset, .daysBefore(7))
        XCTAssertEqual(b.level, .alarm)

        let c = RuleParser.parse("Quand je vois réunion de parents, rappelle-moi de préparer les questions trois jours avant.")
        XCTAssertEqual(c.keywords, ["réunion de parents"])
        XCTAssertEqual(c.offset, .daysBefore(3))
    }

    func testWeekdayAndSameDay() {
        let a = RuleParser.parse("Quand je vois marché, rappelle-moi de faire la liste le lundi avant")
        XCTAssertEqual(a.offset, .weekdayBefore(.monday))
        XCTAssertEqual(a.action, "faire la liste")

        let b = RuleParser.parse("Quand je vois sport, rappelle-moi de prendre le sac le jour même")
        XCTAssertEqual(b.offset, .daysBefore(0))
    }

    func testSeveralKeywords() {
        let draft = RuleParser.parse("Quand je vois piscine ou natation, rappelle-moi de prendre le maillot la veille")
        XCTAssertEqual(draft.keywords, ["piscine", "natation"])
    }

    func testPartialSentenceKeepsWhatWasUnderstood() {
        let draft = RuleParser.parse("Quand je vois dentiste, rappelle-moi de prendre la carte")
        XCTAssertEqual(draft.keywords, ["dentiste"])
        XCTAssertEqual(draft.action, "prendre la carte")
        XCTAssertNil(draft.offset)
        XCTAssertFalse(draft.isComplete)

        XCTAssertTrue(RuleParser.parse("Bonjour").keywords.isEmpty)
    }

    func testDelayIsMatchedOnWholeWords() {
        let draft = RuleParser.parse("Quand je vois naissance, rappelle-moi d'acheter la veilleuse la veille")
        XCTAssertEqual(draft.action, "acheter la veilleuse")
        XCTAssertEqual(draft.offset, .daysBefore(1))
    }

    func testCompoundNumberLeavesTheDelayEmpty() {
        let draft = RuleParser.parse("Quand je vois dossier, rappelle-moi de préparer le dossier vingt et un jours avant")
        XCTAssertNil(draft.offset)
        XCTAssertFalse(draft.isComplete)
    }

    func testKeywordSeparatorIgnoresCase() {
        let draft = RuleParser.parse("Quand je vois piscine OU natation, rappelle-moi de prendre le maillot la veille")
        XCTAssertEqual(draft.keywords, ["piscine", "natation"])
    }

    func testDefaultRulesMatchFrenchTitles() {
        let rules = Vocabulary.french.defaultRules
        let resto = CalendarEvent(id: "r", title: "Resto cousin", start: LocalDate(2026, 12, 11))
        XCTAssertTrue(rules.contains { $0.id == "meal" && $0.matches(resto) })
        let trip = CalendarEvent(id: "t", title: "Week-end à la mer", start: LocalDate(2026, 12, 12), end: LocalDate(2026, 12, 13))
        XCTAssertTrue(rules.contains { $0.id == "trip" && $0.matches(trip) })
    }
}
