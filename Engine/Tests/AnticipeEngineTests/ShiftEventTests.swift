import XCTest
@testable import AnticipeEngine

/// Shifts written as a timed event with a work word ("Travail", 8:00 to 18:00),
/// and the other usual ways of writing the hours in a title.
final class ShiftEventTests: XCTestCase {
    private let parser = ShiftParser(remotePrefixes: ["FAR"])
    private let monday = LocalDate(2026, 12, 7)

    private func event(_ title: String, _ start: TimeOfDay?, _ end: TimeOfDay?, nextDay: Bool = false) -> CalendarEvent {
        CalendarEvent(
            id: title, title: title, start: monday, end: nextDay ? monday.adding(days: 1) : monday,
            startTime: start, endTime: end
        )
    }

    func testWorkWordTakesTheEventHours() {
        let shift = parser.parse(event("Travail", TimeOfDay(8), TimeOfDay(18)))
        XCTAssertEqual(shift?.kind, .work(start: TimeOfDay(8), end: TimeOfDay(18)))
        XCTAssertEqual(shift?.hoursKey, "8-18")
    }

    func testWorkWordOvernightIsANightShift() {
        let shift = parser.parse(event("Boulot", TimeOfDay(18), TimeOfDay(8), nextDay: true))
        XCTAssertEqual(shift?.isNight, true)
    }

    func testWorkWordEndingAtMidnightOrAFullDay() {
        // Read from the Calendar, an event ending at midnight ends the same (inclusive) day.
        // Ending at midnight closes the day, like "14-24" in a title.
        XCTAssertEqual(parser.parse(event("Travail", TimeOfDay(18), TimeOfDay(0)))?.kind,
                       .work(start: TimeOfDay(18), end: TimeOfDay(23, 59)))
        XCTAssertEqual(parser.parse(event("Garde", TimeOfDay(8), TimeOfDay(8), nextDay: true))?.isNight, true)
        XCTAssertNil(parser.parse(event("Travail", TimeOfDay(8), TimeOfDay(8))))
    }

    func testRemoteWorkWord() {
        XCTAssertEqual(parser.parse(event("FAR travail", TimeOfDay(18), TimeOfDay(8), nextDay: true))?.isRemote, true)
    }

    func testAllDayOrOtherTitlesAreNotShifts() {
        XCTAssertNil(parser.parse(event("Travail", nil, nil)))
        XCTAssertNil(parser.parse(event("Travail au jardin", TimeOfDay(10), TimeOfDay(12))))
        XCTAssertNil(parser.parse(event("Dentiste", TimeOfDay(8), TimeOfDay(9))))
    }

    func testTitleHoursStillWin() {
        let shift = parser.parse(event("10-18", TimeOfDay(9), TimeOfDay(17)))
        XCTAssertEqual(shift?.kind, .work(start: TimeOfDay(10), end: TimeOfDay(18)))
    }

    func testOtherWaysOfWritingHours() {
        let day = Shift.Kind.work(start: TimeOfDay(8), end: TimeOfDay(18))
        XCTAssertEqual(parser.parse("8–18")?.kind, day)
        XCTAssertEqual(parser.parse("8h à 18h")?.kind, day)
        XCTAssertEqual(parser.parse("Travail 8-18")?.kind, day)
        XCTAssertEqual(parser.parse("8h-18h travail")?.kind, day)
        XCTAssertNil(parser.parse("Réunion 8-18"))
    }

    func testEngineReadsTheWorkEventOfTheDay() {
        let events = [CalendarEvent(id: "w", title: "Travail", start: monday, startTime: TimeOfDay(8), endTime: TimeOfDay(18))]
        let plan = ShiftEngine(settings: ScheduleSettings()).plan(monday, events: events)
        XCTAssertEqual(plan.shift?.hoursKey, "8-18")
        XCTAssertFalse(plan.missingShift)
        XCTAssertTrue(plan.consumedEventIDs.contains("w"))
    }
}
