import XCTest
@testable import AnticipeEngine

/// Cas limites relevés en relecture : chacun a son test pour ne pas revenir.
final class EdgeCaseTests: XCTestCase {
    private let engine = ShiftEngine(settings: SampleWeek.settings)
    private let monday = SampleWeek.monday

    func testMultiDayDayOffCoversEveryDay() {
        let events = [CalendarEvent(id: "vac", title: "Congé", start: monday, end: monday.adding(days: 4), calendar: "Elle")]
        for offset in 0..<5 {
            let plan = engine.plan(monday.adding(days: offset), events: events)
            XCTAssertFalse(plan.missingShift, "jour \(offset)")
            XCTAssertEqual(plan.assignment(.pickUp, mission: "creche")?.person, .partner)
        }
    }

    func testMultiDayWorkShiftIsReadOnItsFirstDayOnly() {
        let events = [CalendarEvent(id: "n", title: "18-8", start: monday, end: monday.adding(days: 1), startTime: TimeOfDay(18), calendar: "Elle")]
        XCTAssertNotNil(engine.plan(monday, events: events).shift)
        XCTAssertNil(engine.plan(monday.adding(days: 1), events: events).shift)
    }

    func testTwentyFourIsEndOfDay() {
        let shift = ShiftParser().parse("14-24")
        XCTAssertEqual(shift?.isNight, false)
        XCTAssertNil(ShiftParser().parse("8-24h30"))
    }

    func testDropOffCountsCommute() {
        // Elle commence à 9:00 : elle n'a pas le temps de déposer avant 9:00 et d'être à l'heure.
        let events = [CalendarEvent(id: "p", title: "9-17", start: monday, calendar: "Elle")]
        XCTAssertEqual(engine.plan(monday, events: events).assignment(.dropOff, mission: "creche")?.person, .me)
    }

    func testEarlyNightWhereIPickUpHasNoContradictoryNote() {
        let events = [CalendarEvent(id: "p", title: "17-7", start: monday, calendar: "Elle")]
        let plan = engine.plan(monday, events: events)
        XCTAssertEqual(plan.assignment(.pickUp, mission: "creche")?.person, .me)
        XCTAssertTrue(plan.notes.contains(.leaveWork(at: TimeOfDay(17, 30), reason: .pickUp)))
        XCTAssertFalse(plan.notes.contains(.beHome(by: TimeOfDay(17))))
    }

    func testNightOnWeekendStillAsksToBeHome() {
        let saturday = monday.adding(days: 5)
        let events = [CalendarEvent(id: "p", title: "18-8", start: saturday, calendar: "Elle")]
        XCTAssertTrue(engine.plan(saturday, events: events).notes.contains(.beHome(by: TimeOfDay(18))))
    }

    func testDelayIsMatchedOnWholeWords() {
        let draft = RuleParser.parse("Quand je vois naissance, rappelle-moi d'acheter la veilleuse la veille")
        XCTAssertEqual(draft.action, "acheter la veilleuse")
        XCTAssertEqual(draft.offset, .daysBefore(1))
    }

    func testLongDelaysReachFarEvents() {
        let rules = [Rule(id: "r", keywords: ["passeport"], steps: [RuleStep("Prendre rendez-vous", .daysBefore(14))])]
        let event = CalendarEvent(id: "e", title: "Passeport", start: monday.adding(days: 20))
        let forecast = Planner(schedule: SampleWeek.settings, rules: rules)
            .forecast(today: monday, days: 14, events: [event])
        XCTAssertTrue(forecast.days.contains { $0.tasks.contains { $0.action == "Prendre rendez-vous" } })
    }

    func testShiftLikeTitleInAnotherCalendarStaysUnsorted() {
        let event = CalendarEvent(id: "e", title: "8-18", start: monday, calendar: "Famille")
        let forecast = Planner(schedule: SampleWeek.settings, rules: [])
            .forecast(today: monday, days: 7, events: [event])
        XCTAssertEqual(forecast.unsorted.map(\.id), ["e"])
    }

    func testInvalidDatesAreNormalized() {
        XCTAssertEqual(LocalDate(2026, 2, 30), LocalDate(2026, 3, 2))
        XCTAssertEqual(LocalDate(2026, 13, 1), LocalDate(2027, 1, 1))
        XCTAssertEqual(LocalDate(2026, 0, 1), LocalDate(2025, 12, 1))
    }
}
