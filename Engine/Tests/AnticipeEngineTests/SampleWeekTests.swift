import XCTest
@testable import AnticipeEngine

/// Les sorties attendues du cahier des charges, jour par jour, sur la semaine fictive.
final class SampleWeekTests: XCTestCase {
    private let engine = ShiftEngine(settings: SampleWeek.settings)
    private lazy var plans = engine.plan(from: SampleWeek.monday, days: 7, events: SampleWeek.events)
    private lazy var forecast = Planner(schedule: SampleWeek.settings, rules: SampleWeek.rules)
        .forecast(today: SampleWeek.monday, days: 7, events: SampleWeek.events)

    private func who(_ leg: Leg, _ day: Int) -> Person? {
        plans[day].assignment(leg, mission: "creche")?.person
    }

    private func actions(_ day: Int) -> [String] {
        forecast.days[day].tasks.map(\.action)
    }

    func testMondayNoDaycare() {
        XCTAssertEqual(plans[0].cancelledMissions, ["creche"])
        XCTAssertTrue(plans[0].assignments.isEmpty)
        XCTAssertFalse(plans[0].missingShift)
        XCTAssertTrue(actions(0).contains("Le donner au chien"))
        XCTAssertTrue(forecast.overdue.contains { $0.action == "Vérifier le stock" })
    }

    func testTuesdayRemoteNight() {
        XCTAssertEqual(who(.dropOff, 1), .partner)
        XCTAssertEqual(who(.pickUp, 1), .partner)
        XCTAssertTrue(plans[1].notes.contains(.leaveWork(at: TimeOfDay(16, 30), reason: .partnerLeavesRemote)))
        XCTAssertTrue(plans[1].notes.contains(.aloneEvening(from: TimeOfDay(18))))
        // Ménage mardi : ranger lundi.
        XCTAssertTrue(actions(0).contains("Ranger la maison"))
        // Livraison d'eau mardi : vérifier dimanche, déjà passé.
        XCTAssertTrue(forecast.overdue.contains { $0.action == "Vérifier ce qu'il faut commander" })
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
        // Resto vendredi : demander ce qu'il faut amener mardi.
        XCTAssertTrue(actions(1).contains("Demander ce qu'il faut amener"))
    }

    func testSaturdayPartnerWorks() {
        XCTAssertTrue(plans[5].assignments.isEmpty)
        XCTAssertTrue(plans[5].notes.contains(.youHaveTheChild))
        // Saint-Nicolas samedi : demander à la famille 5 jours avant, lundi.
        XCTAssertTrue(actions(0).contains("Demander à la famille s'il faut préparer quelque chose"))
    }

    func testSundayGiftBoughtBefore() {
        XCTAssertTrue(actions(1).contains("Acheter le cadeau du petit"))
    }

    func testUnsortedOnlyHoldsUnknownEvents() {
        XCTAssertEqual(forecast.unsorted.map(\.id), ["dim-inconnu"])
    }

    func testOverrideWins() {
        let forced = AssignmentOverride(date: SampleWeek.day(3), missionID: "creche", leg: .dropOff, person: .me)
        let plan = engine.plan(SampleWeek.day(3), events: SampleWeek.events, overrides: [forced])
        XCTAssertEqual(plan.assignment(.dropOff, mission: "creche")?.person, .me)
        XCTAssertEqual(plan.assignment(.dropOff, mission: "creche")?.isOverride, true)
        XCTAssertTrue(plan.notes.contains(.arriveLate(after: TimeOfDay(9))))
    }

    func testMissingShiftIsFlagged() {
        let plan = engine.plan(SampleWeek.day(7), events: SampleWeek.events)
        XCTAssertTrue(plan.missingShift)
        XCTAssertTrue(plan.assignments.isEmpty)
    }
}
