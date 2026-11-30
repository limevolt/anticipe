import XCTest
@testable import AnticipeEngine

/// Edge cases found in review: each one has a test so it never comes back.
final class EdgeCaseTests: XCTestCase {
    private let engine = ShiftEngine(settings: SampleWeek.settings)
    private let monday = SampleWeek.monday

    func testMultiDayDayOffCoversEveryDay() {
        let events = [CalendarEvent(id: "off", title: "Off", start: monday, end: monday.adding(days: 4), calendar: "Partner")]
        for offset in 0..<5 {
            let plan = engine.plan(monday.adding(days: offset), events: events)
            XCTAssertFalse(plan.missingShift, "day \(offset)")
            XCTAssertEqual(plan.assignment(.pickUp, mission: "daycare")?.person, .partner)
        }
    }

    func testMultiDayWorkShiftIsReadOnItsFirstDayOnly() {
        let events = [CalendarEvent(id: "n", title: "18-8", start: monday, end: monday.adding(days: 1), startTime: TimeOfDay(18), calendar: "Partner")]
        XCTAssertNotNil(engine.plan(monday, events: events).shift)
        XCTAssertNil(engine.plan(monday.adding(days: 1), events: events).shift)
    }

    func testTwentyFourIsEndOfDay() {
        let shift = ShiftParser().parse("14-24")
        XCTAssertEqual(shift?.isNight, false)
        XCTAssertNil(ShiftParser().parse("8-24h30"))
    }

    func testDropOffCountsCommute() {
        // Starting at 9:00 leaves no time to drop off before 9:00 and still be on time.
        let events = [CalendarEvent(id: "p", title: "9-17", start: monday, calendar: "Partner")]
        XCTAssertEqual(engine.plan(monday, events: events).assignment(.dropOff, mission: "daycare")?.person, .me)
    }

    func testEarlyNightWhereIPickUpHasNoContradictoryNote() {
        let events = [CalendarEvent(id: "p", title: "17-7", start: monday, calendar: "Partner")]
        let plan = engine.plan(monday, events: events)
        XCTAssertEqual(plan.assignment(.pickUp, mission: "daycare")?.person, .me)
        XCTAssertTrue(plan.notes.contains(.leaveWork(at: TimeOfDay(17, 30), reason: .pickUp)))
        XCTAssertFalse(plan.notes.contains(.beHome(by: TimeOfDay(17))))
    }

    func testNightOnWeekendStillAsksToBeHome() {
        let saturday = monday.adding(days: 5)
        let events = [CalendarEvent(id: "p", title: "18-8", start: saturday, calendar: "Partner")]
        XCTAssertTrue(engine.plan(saturday, events: events).notes.contains(.beHome(by: TimeOfDay(18))))
    }

    func testLongDelaysReachFarEvents() {
        let rules = [Rule(id: "r", keywords: ["passport"], steps: [RuleStep("Book an appointment", .daysBefore(14))])]
        let event = CalendarEvent(id: "e", title: "Passport", start: monday.adding(days: 20))
        let forecast = Planner(schedule: SampleWeek.settings, rules: rules)
            .forecast(today: monday, days: 14, events: [event])
        XCTAssertTrue(forecast.days.contains { $0.tasks.contains { $0.action == "Book an appointment" } })
    }

    func testShiftLikeTitleInAnotherCalendarStaysUnsorted() {
        let event = CalendarEvent(id: "e", title: "8-18", start: monday, calendar: "Family")
        let forecast = Planner(schedule: SampleWeek.settings, rules: [])
            .forecast(today: monday, days: 7, events: [event])
        XCTAssertEqual(forecast.unsorted.map(\.id), ["e"])
    }

    func testEarlyShiftOverInTimeLetsPartnerDropOff() {
        let events = [CalendarEvent(id: "p", title: "6-8", start: monday, calendar: "Partner")]
        XCTAssertEqual(engine.plan(monday, events: events).assignment(.dropOff, mission: "daycare")?.person, .partner)
    }

    func testRemotePrefixOnlyCountsAtTheStart() {
        let parser = ShiftParser(remotePrefixes: ["FAR"])
        XCTAssertNil(parser.parse("18-8 FAR"))
        XCTAssertEqual(parser.parse("FAR 18-8")?.isRemote, true)
    }

    func testConfiguredWordsAreFolded() {
        var parser = ShiftParser()
        parser.recoveryWords = ["Rést"]
        XCTAssertEqual(parser.parse("rest")?.kind, .recovery)
    }

    func testPartnerEventsBeyondThePeriodDoNotTriggerRules() {
        // A multi-day day off right after the period must not be read as a trip.
        var vocabulary = Vocabulary.french
        vocabulary.dayOffWords = ["trip"]
        let settings = ScheduleSettings(partnerCalendar: "Partner", vocabulary: vocabulary)
        let rules = [Rule(id: "trip", keywords: ["trip"], multiDayOnly: true, steps: [RuleStep("Pack", .daysBefore(2))])]
        let event = CalendarEvent(id: "off", title: "Trip", start: monday.adding(days: 8), end: monday.adding(days: 10), calendar: "Partner")
        let forecast = Planner(schedule: settings, rules: rules).forecast(today: monday, days: 7, events: [event])
        XCTAssertTrue(forecast.days.allSatisfy { $0.tasks.isEmpty })
    }

    func testUsualPickUpAddsAnEarlierReminder() {
        let mission = Mission.daycare(dropOffBy: TimeOfDay(9), pickUpBy: TimeOfDay(18), usualPickUp: TimeOfDay(17, 15), commuteMinutes: 45)
        let settings = ScheduleSettings(missions: [mission], partnerCalendar: "Partner")
        let events = [CalendarEvent(id: "p", title: "10-18", start: monday, calendar: "Partner")]
        let plan = ShiftEngine(settings: settings).plan(monday, events: events)
        XCTAssertEqual(plan.assignment(.pickUp, mission: "daycare")?.usual, TimeOfDay(17, 15))
        XCTAssertTrue(plan.notes.contains(.leaveWorkUsually(at: TimeOfDay(16, 30))))
        XCTAssertTrue(plan.notes.contains(.leaveWork(at: TimeOfDay(17, 15), reason: .pickUp)))
    }

    func testNoUsualTimeMeansNoExtraReminder() {
        let events = [CalendarEvent(id: "p", title: "10-18", start: monday, calendar: "Partner")]
        let plan = engine.plan(monday, events: events)
        XCTAssertFalse(plan.notes.contains { if case .leaveWorkUsually = $0 { return true } else { return false } })
    }

    func testUsualDepartureNeverLaterThanAnotherMissionsDeadline() {
        let daycare = Mission.daycare(usualPickUp: TimeOfDay(17, 15), commuteMinutes: 45)
        let school = Mission(id: "school", name: "School", dropOffBy: TimeOfDay(8, 30), pickUpBy: TimeOfDay(16), commuteMinutes: 30)
        let settings = ScheduleSettings(missions: [daycare, school], partnerCalendar: "Partner")
        let events = [CalendarEvent(id: "p", title: "8-18", start: monday, calendar: "Partner")]
        let notes = ShiftEngine(settings: settings).plan(monday, events: events).notes
        XCTAssertTrue(notes.contains(.leaveWork(at: TimeOfDay(15, 30), reason: .pickUp)))
        XCTAssertFalse(notes.contains { if case .leaveWorkUsually = $0 { return true } else { return false } })
    }

    func testInvalidDatesAreNormalized() {
        XCTAssertEqual(LocalDate(2026, 2, 30), LocalDate(2026, 3, 2))
        XCTAssertEqual(LocalDate(2026, 13, 1), LocalDate(2027, 1, 1))
        XCTAssertEqual(LocalDate(2026, 0, 1), LocalDate(2025, 12, 1))
    }
}
