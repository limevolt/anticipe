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
        XCTAssertEqual(TextNormalizer.fold("Café ÉTÉ Œuvre"), "cafe ete oeuvre")
    }

    func testWordsAndPhrase() {
        XCTAssertEqual(TextNormalizer.words("Café-Brunch at Zoë!"), ["cafe", "brunch", "at", "zoe"])
        XCTAssertTrue(TextNormalizer.contains("No daycare tomorrow", phrase: "no daycare"))
        XCTAssertFalse(TextNormalizer.contains("Steam", phrase: "team"))
    }
}

final class ShiftParserTests: XCTestCase {
    private let parser = ShiftParser(remotePrefixes: ["FAR"])

    func testWorkShifts() {
        XCTAssertEqual(parser.parse("8-18")?.kind, .work(start: TimeOfDay(8), end: TimeOfDay(18)))
        XCTAssertEqual(parser.parse(" 10h30 - 18h ")?.kind, .work(start: TimeOfDay(10, 30), end: TimeOfDay(18)))
        XCTAssertEqual(parser.parse("18-8")?.isNight, true)
        XCTAssertEqual(parser.parse("8-18")?.isNight, false)
    }

    func testRemotePrefix() {
        let shift = parser.parse("far 18-8")
        XCTAssertEqual(shift?.isRemote, true)
        XCTAssertEqual(shift?.isNight, true)
    }

    func testNotAShift() {
        XCTAssertNil(parser.parse("Bank 9-10 meeting"))
        XCTAssertNil(parser.parse("Cinema 18h30"))
        XCTAssertNil(parser.parse("8-8"))
        XCTAssertNil(parser.parse("25-8"))
        XCTAssertNil(parser.parse(""))
    }
}

final class RuleEngineTests: XCTestCase {
    func testOffsets() {
        let event = LocalDate(2026, 12, 10) // Thursday
        XCTAssertEqual(Offset.daysBefore(1).date(before: event), LocalDate(2026, 12, 9))
        XCTAssertEqual(Offset.weekdayBefore(.monday).date(before: event), LocalDate(2026, 12, 7))
        XCTAssertEqual(Offset.weekdayBefore(.thursday).date(before: event), LocalDate(2026, 12, 3))
    }

    func testMultiDayOnly() {
        let rule = Rule(id: "trip", keywords: ["trip"], multiDayOnly: true, steps: [RuleStep("Pack", .daysBefore(2))])
        let oneDay = CalendarEvent(id: "a", title: "Trip", start: LocalDate(2026, 12, 12))
        let twoDays = CalendarEvent(id: "b", title: "Trip to the sea", start: LocalDate(2026, 12, 12), end: LocalDate(2026, 12, 13))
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
