import XCTest
@testable import AnticipeEngine

/// The outputs expected by the spec, day by day, on the fictional week.
final class SampleWeekTests: XCTestCase {
    private let engine = ShiftEngine(settings: SampleWeek.settings)
    private lazy var plans = engine.plan(from: SampleWeek.monday, days: 7, events: SampleWeek.events)
    private lazy var forecast = Planner(schedule: SampleWeek.settings, rules: SampleWeek.rules)
        .forecast(today: SampleWeek.monday, days: 7, events: SampleWeek.events)

    private func who(_ leg: Leg, _ day: Int) -> Person? {
        plans[day].assignment(leg, mission: "daycare")?.person
    }

    private func ruleIDs(_ day: Int) -> [String] {
        forecast.days[day].tasks.map(\.ruleID)
    }

    private func actions(_ day: Int) -> [String] {
        forecast.days[day].tasks.map(\.action)
    }

    func testMondayNoDaycare() {
        XCTAssertEqual(plans[0].cancelledMissions, ["daycare"])
        XCTAssertTrue(plans[0].assignments.isEmpty)
        XCTAssertFalse(plans[0].missingShift)
        XCTAssertTrue(actions(0).contains("Give it to the dog"))
        XCTAssertTrue(forecast.overdue.contains { $0.action == "Check the stock" })
    }

    func testTuesdayRemoteNight() {
        XCTAssertEqual(who(.dropOff, 1), .partner)
        XCTAssertEqual(who(.pickUp, 1), .partner)
        XCTAssertTrue(plans[1].notes.contains(.leaveWork(at: TimeOfDay(16, 30), reason: .partnerLeavesRemote)))
        XCTAssertTrue(plans[1].notes.contains(.aloneEvening(from: TimeOfDay(18))))
        // Cleaning on Tuesday: tidy up on Monday.
        XCTAssertTrue(actions(0).contains("Tidy up the house"))
        // Water delivery on Tuesday: check on Sunday, already past.
        XCTAssertTrue(forecast.overdue.contains { $0.action == "Check what to order" })
    }

    func testWednesdayRecoveryAndEvening() {
        XCTAssertEqual(who(.dropOff, 2), .me)
        XCTAssertEqual(who(.pickUp, 2), .partner)
        XCTAssertTrue(plans[2].notes.contains(.arriveLate(after: TimeOfDay(9))))
        XCTAssertTrue(plans[2].notes.contains(.aloneEvening(from: TimeOfDay(18, 30))))
    }

    func testThursdayLateStart() {
        XCTAssertEqual(who(.dropOff, 3), .partner)
        XCTAssertEqual(who(.pickUp, 3), .me)
        XCTAssertTrue(plans[3].notes.contains(.leaveWork(at: TimeOfDay(17, 30), reason: .pickUp)))
        XCTAssertFalse(plans[3].isAloneEvening)
    }

    func testFridayDayOff() {
        XCTAssertEqual(who(.dropOff, 4), .me)
        XCTAssertEqual(who(.pickUp, 4), .partner)
        // Restaurant on Friday: the "meal" rule asks what to bring on Tuesday.
        XCTAssertTrue(ruleIDs(1).contains("meal"))
    }

    func testSaturdayPartnerWorks() {
        XCTAssertTrue(plans[5].assignments.isEmpty)
        XCTAssertTrue(plans[5].notes.contains(.youHaveTheChild))
        // Saint Nicholas on Saturday: first step five days before, on Monday.
        XCTAssertTrue(ruleIDs(0).contains("saint-nicholas"))
    }

    func testSundayGiftBoughtBefore() {
        XCTAssertTrue(ruleIDs(1).contains("saint-nicholas"))
    }

    func testUnsortedOnlyHoldsUnknownEvents() {
        XCTAssertEqual(forecast.unsorted.map(\.id), ["sun-unknown"])
    }

    func testOverrideWins() {
        let forced = AssignmentOverride(date: SampleWeek.day(3), missionID: "daycare", leg: .dropOff, person: .me)
        let plan = engine.plan(SampleWeek.day(3), events: SampleWeek.events, overrides: [forced])
        XCTAssertEqual(plan.assignment(.dropOff, mission: "daycare")?.person, .me)
        XCTAssertEqual(plan.assignment(.dropOff, mission: "daycare")?.isOverride, true)
        XCTAssertTrue(plan.notes.contains(.arriveLate(after: TimeOfDay(9))))
    }

    func testMissingShiftIsFlagged() {
        let plan = engine.plan(SampleWeek.day(7), events: SampleWeek.events)
        XCTAssertTrue(plan.missingShift)
        XCTAssertTrue(plan.assignments.isEmpty)
    }
}
