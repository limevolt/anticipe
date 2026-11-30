import XCTest
@testable import AnticipeEngine

final class LegChoiceTests: XCTestCase {
    private func settings(_ choices: [LegRule: LegChoice]) -> ScheduleSettings {
        var s = SampleWeek.settings
        s.legChoices = choices
        return s
    }

    /// Tuesday: night shift. Both legs set "to decide": no assignment, two undecided legs.
    func testNightLegsToDecide() {
        let engine = ShiftEngine(settings: settings([
            LegRule(.night, .dropOff): .toDecide,
            LegRule(.night, .pickUp): .toDecide,
        ]))
        let plan = engine.plan(SampleWeek.day(1), events: SampleWeek.events)
        XCTAssertTrue(plan.assignments.isEmpty)
        XCTAssertEqual(plan.undecided.map(\.leg), [.dropOff, .pickUp])
    }

    /// A choice made for the day wins over "to decide".
    func testOverrideSettlesAnUndecidedLeg() {
        let engine = ShiftEngine(settings: settings([LegRule(.night, .dropOff): .toDecide]))
        let mission = SampleWeek.settings.missions[0].id
        let plan = engine.plan(
            SampleWeek.day(1),
            events: SampleWeek.events,
            overrides: [AssignmentOverride(date: SampleWeek.day(1), missionID: mission, leg: .dropOff, person: .me)]
        )
        XCTAssertEqual(plan.assignment(.dropOff, mission: mission)?.person, .me)
        XCTAssertTrue(plan.undecided.isEmpty)
    }

    /// The morning after a night has its own row, separate from the recovery day.
    func testAfterNightRowAppliesToTheMorning() {
        let engine = ShiftEngine(settings: settings([LegRule(.afterNight, .dropOff): .partner]))
        let mission = SampleWeek.settings.missions[0].id
        let plan = engine.plan(SampleWeek.day(2), events: SampleWeek.events)
        XCTAssertEqual(plan.assignment(.dropOff, mission: mission)?.person, .partner)
    }

    /// Nothing set: unchanged behaviour.
    func testAutomaticByDefault() {
        let plain = ShiftEngine(settings: SampleWeek.settings).plan(SampleWeek.day(3), events: SampleWeek.events)
        let auto = ShiftEngine(settings: settings([LegRule(.day, .pickUp): .automatic])).plan(SampleWeek.day(3), events: SampleWeek.events)
        XCTAssertEqual(plain.assignments, auto.assignments)
        XCTAssertTrue(auto.undecided.isEmpty)
    }
}
