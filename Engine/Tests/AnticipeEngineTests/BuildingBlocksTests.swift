import XCTest
@testable import AnticipeEngine

final class LocalDateTests: XCTestCase {
    func testWeekday() {
        XCTAssertEqual(LocalDate(1970, 1, 1).weekday, .thursday)
        XCTAssertEqual(LocalDate(2026, 12, 7).weekday, .monday)
        XCTAssertEqual(LocalDate(2024, 2, 29).weekday, .thursday)
    }

    func testRoundTripAndArithmetic() {
        let d = LocalDate(2026, 12, 31)
        XCTAssertEqual(LocalDate(dayNumber: d.dayNumber), d)
        XCTAssertEqual(d.adding(days: 1), LocalDate(2027, 1, 1))
        XCTAssertEqual(LocalDate(2024, 3, 1).adding(days: -1), LocalDate(2024, 2, 29))
        XCTAssertEqual(d.days(until: LocalDate(2027, 1, 7)), 7)
    }

    func testTimeOfDay() {
        XCTAssertEqual(TimeOfDay(18).adding(minutes: -30), TimeOfDay(17, 30))
        XCTAssertEqual(TimeOfDay(23, 30).adding(minutes: 60), TimeOfDay(0, 30))
        XCTAssertEqual(TimeOfDay(9, 5).description, "9:05")
    }
}

final class TextNormalizerTests: XCTestCase {
    func testFold() {
        XCTAssertEqual(TextNormalizer.fold("Crèche ÉTÉ Œuf"), "creche ete oeuf")
    }

    func testWordsAndPhrase() {
        XCTAssertEqual(TextNormalizer.words("Saint-Nicolas chez Mamie !"), ["saint", "nicolas", "chez", "mamie"])
        XCTAssertTrue(TextNormalizer.contains("Pas de crèche demain", phrase: "pas de creche"))
        XCTAssertFalse(TextNormalizer.contains("Rachez", phrase: "chez"))
    }
}

final class ShiftParserTests: XCTestCase {
    private let parser = ShiftParser(remotePrefixes: ["LOIN"])

    func testWorkShifts() {
        XCTAssertEqual(parser.parse("8-18")?.kind, .work(start: TimeOfDay(8), end: TimeOfDay(18)))
        XCTAssertEqual(parser.parse(" 10h30 - 18h ")?.kind, .work(start: TimeOfDay(10, 30), end: TimeOfDay(18)))
        XCTAssertEqual(parser.parse("18-8")?.isNight, true)
        XCTAssertEqual(parser.parse("8-18")?.isNight, false)
    }

    func testRemotePrefix() {
        let shift = parser.parse("loin 18-8")
        XCTAssertEqual(shift?.isRemote, true)
        XCTAssertEqual(shift?.isNight, true)
    }

    func testDaysWithoutWork() {
        XCTAssertEqual(parser.parse("Récup")?.kind, .recovery)
        XCTAssertEqual(parser.parse("CONGÉ")?.kind, .dayOff)
    }

    func testNotAShift() {
        XCTAssertNil(parser.parse("RDV 9-10 banque"))
        XCTAssertNil(parser.parse("Ciné 18h30"))
        XCTAssertNil(parser.parse("8-8"))
        XCTAssertNil(parser.parse("25-8"))
        XCTAssertNil(parser.parse(""))
    }
}

final class RuleEngineTests: XCTestCase {
    func testOffsets() {
        let event = LocalDate(2026, 12, 10) // jeudi
        XCTAssertEqual(Offset.daysBefore(1).date(before: event), LocalDate(2026, 12, 9))
        XCTAssertEqual(Offset.weekdayBefore(.monday).date(before: event), LocalDate(2026, 12, 7))
        XCTAssertEqual(Offset.weekdayBefore(.thursday).date(before: event), LocalDate(2026, 12, 3))
    }

    func testMultiDayOnly() {
        let rule = DefaultRules.all.first { $0.id == "sejour" }!
        let oneDay = CalendarEvent(id: "a", title: "Week-end", start: LocalDate(2026, 12, 12))
        let twoDays = CalendarEvent(id: "b", title: "Week-end à la mer", start: LocalDate(2026, 12, 12), end: LocalDate(2026, 12, 13))
        XCTAssertFalse(rule.matches(oneDay))
        XCTAssertTrue(rule.matches(twoDays))
    }

    func testTaskIDsAreStableAndSorted() {
        let engine = RuleEngine(rules: SampleWeek.rules)
        let first = engine.tasks(for: SampleWeek.events)
        let second = engine.tasks(for: SampleWeek.events.reversed())
        XCTAssertEqual(first.map(\.id), second.map(\.id))
        XCTAssertEqual(first.map(\.due), first.map(\.due).sorted())
    }
}

final class RuleParserTests: XCTestCase {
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
}
