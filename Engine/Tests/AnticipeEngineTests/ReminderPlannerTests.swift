import XCTest
@testable import AnticipeEngine

final class ReminderPlannerTests: XCTestCase {
    private let planner = ReminderPlanner()
    // Monday 30 November 2026, 10:00.
    private let monday = LocalDate(2026, 11, 30)
    private var now: Moment { Moment(monday, TimeOfDay(10, 0)) }

    private func task(
        _ action: String,
        due: LocalDate,
        event: LocalDate,
        at time: TimeOfDay? = nil,
        level: AlertLevel = .normal,
        id: String = "t1"
    ) -> PlannedTask {
        PlannedTask(
            id: id, action: action, due: due, level: level, ruleID: "r", eventID: "e-\(id)",
            eventTitle: "Dinner at friends", eventDate: event, eventTime: time
        )
    }

    private func emptyDay(_ date: LocalDate, tasks: [PlannedTask] = [], plan: DayPlan? = nil) -> DayAgenda {
        DayAgenda(
            plan: plan ?? DayPlan(date: date, shift: nil, cancelledMissions: [], assignments: [], notes: [],
                                  missingShift: false, consumedEventIDs: []),
            tasks: tasks
        )
    }

    private func taskReminders(_ forecast: Forecast, done: Set<String> = [], snoozed: [String: Moment] = [:]) -> [Reminder] {
        planner.reminders(for: forecast, now: now, done: done, snoozed: snoozed).filter { $0.taskID != nil }
    }

    // MARK: Moment

    func testMomentCrossesMidnight() {
        let late = Moment(monday, TimeOfDay(23, 55))
        XCTAssertEqual(late.adding(minutes: 10), Moment(monday.adding(days: 1), TimeOfDay(0, 5)))
        XCTAssertEqual(Moment(monday, TimeOfDay(0, 5)).adding(minutes: -10), Moment(monday.adding(days: -1), TimeOfDay(23, 55)))
    }

    func testDateReadsBackFromItsText() {
        XCTAssertEqual(LocalDate(text: LocalDate(2026, 12, 1).description), LocalDate(2026, 12, 1))
        XCTAssertNil(LocalDate(text: "2026-02-30"))
        XCTAssertNil(LocalDate(text: "tomorrow"))
    }

    // MARK: Tasks

    func testThreeDaysAheadRemindsThatEveningThenTheNextOne() {
        // "In three days you have a dinner: think of a present."
        let gift = task("Think of a present", due: monday, event: monday.adding(days: 3))
        let forecast = Forecast(days: [emptyDay(monday, tasks: [gift])], overdue: [], unsorted: [])
        let reminders = taskReminders(forecast)
        XCTAssertEqual(reminders.map(\.fire), [
            Moment(monday, TimeOfDay(20, 0)),
            Moment(monday.adding(days: 1), TimeOfDay(20, 0)),
        ])
        guard case let .task(_, attempt, daysLeft) = reminders[0].kind else { return XCTFail() }
        XCTAssertEqual(attempt, 1)
        XCTAssertEqual(daysLeft, 3)
        XCTAssertEqual(reminders[0].eventID, "e-t1")
    }

    func testDayBeforeFollowUpIsTheMorningOfTheEvent() {
        let tidy = task("Tidy the house", due: monday, event: monday.adding(days: 1))
        let reminders = taskReminders(Forecast(days: [emptyDay(monday, tasks: [tidy])], overdue: [], unsorted: []))
        XCTAssertEqual(reminders.map(\.fire), [
            Moment(monday, TimeOfDay(20, 0)),
            Moment(monday.adding(days: 1), TimeOfDay(8, 0)),
        ])
    }

    func testUrgentComesBackEveryTenMinutesSixTimes() {
        let order = task("Order the water", due: monday, event: monday.adding(days: 2), level: .urgent)
        let reminders = taskReminders(Forecast(days: [emptyDay(monday, tasks: [order])], overdue: [], unsorted: []))
        XCTAssertEqual(reminders.count, 6)
        XCTAssertEqual(reminders.first?.fire, Moment(monday, TimeOfDay(20, 0)))
        XCTAssertEqual(reminders.last?.fire, Moment(monday, TimeOfDay(20, 50)))
        XCTAssertEqual(Set(reminders.map(\.thread)).count, 1)
        XCTAssertEqual(Set(reminders.map(\.id)).count, 6)
    }

    func testDoneTaskIsSilent() {
        let gift = task("Think of a present", due: monday, event: monday.adding(days: 3))
        let forecast = Forecast(days: [emptyDay(monday, tasks: [gift])], overdue: [], unsorted: [])
        XCTAssertTrue(taskReminders(forecast, done: ["t1"]).isEmpty)
    }

    func testSameDayTaskBeforeAnEarlyEvent() {
        let papers = task("Take the papers", due: monday.adding(days: 1), event: monday.adding(days: 1), at: TimeOfDay(7, 30))
        let reminders = taskReminders(Forecast(days: [emptyDay(monday.adding(days: 1), tasks: [papers])], overdue: [], unsorted: []))
        XCTAssertEqual(reminders.map(\.fire), [Moment(monday.adding(days: 1), TimeOfDay(6, 30))])
    }

    func testSameDayTaskBeforeAVeryEarlyEventComesTheEveningBefore() {
        let tuesday = monday.adding(days: 1)
        let bag = task("Pack the bag", due: tuesday, event: tuesday, at: TimeOfDay(5, 0))
        let reminders = taskReminders(Forecast(days: [emptyDay(tuesday, tasks: [bag])], overdue: [], unsorted: []))
        XCTAssertEqual(reminders.map(\.fire), [Moment(monday, TimeOfDay(20, 0))])
    }

    func testNothingOnceTheEventHasStarted() {
        let late = task("Bring the cake", due: monday, event: monday, at: TimeOfDay(9, 0))
        XCTAssertTrue(taskReminders(Forecast(days: [emptyDay(monday, tasks: [late])], overdue: [], unsorted: [])).isEmpty)
    }

    func testOverdueTaskComesBackAtTheNextUsualTime() {
        let missed = task("Ask what to bring", due: monday.adding(days: -2), event: monday.adding(days: 2))
        let reminders = taskReminders(Forecast(days: [emptyDay(monday)], overdue: [missed], unsorted: []))
        XCTAssertEqual(reminders.map(\.fire), [Moment(monday, TimeOfDay(12, 0))])
    }

    func testTaskFarAheadIsRemindedEvenOutsideTheDaysShown() {
        let present = task("Buy the present", due: monday.adding(days: 21), event: monday.adding(days: 42))
        let reminders = taskReminders(Forecast(days: [emptyDay(monday)], overdue: [], unsorted: [], later: [present]))
        XCTAssertEqual(reminders.first?.fire, Moment(monday.adding(days: 21), TimeOfDay(20, 0)))
    }

    func testSnoozeReplacesTheUsualTime() {
        let order = task("Order the water", due: monday, event: monday.adding(days: 2))
        let snooze = Moment(monday, TimeOfDay(11, 0))
        let reminders = taskReminders(
            Forecast(days: [emptyDay(monday, tasks: [order])], overdue: [], unsorted: []),
            snoozed: ["t1": snooze]
        )
        XCTAssertEqual(reminders.map(\.fire), [snooze])
    }

    // MARK: Days

    func testEveningBriefTheDayBefore() {
        let tomorrow = monday.adding(days: 1)
        let forecast = Forecast(days: [emptyDay(monday), emptyDay(tomorrow)], overdue: [], unsorted: [])
        let briefs = planner.reminders(for: forecast, now: now).filter { if case .brief = $0.kind { true } else { false } }
        XCTAssertEqual(briefs.map(\.fire), [Moment(monday, TimeOfDay(20, 30))])
        XCTAssertEqual(briefs.first?.day, tomorrow)
    }

    func testUndecidedLegIsAnnouncedAhead() {
        let thursday = monday.adding(days: 3)
        let leg = UndecidedLeg(missionID: "daycare", missionName: "Daycare", leg: .dropOff, by: TimeOfDay(9, 0), usual: TimeOfDay(8, 30))
        var plan = DayPlan(date: thursday, shift: nil, cancelledMissions: [], assignments: [], notes: [],
                           missingShift: false, consumedEventIDs: [])
        plan.undecided = [leg]
        let forecast = Forecast(days: [emptyDay(thursday, plan: plan)], overdue: [], unsorted: [])
        let undecided = planner.reminders(for: forecast, now: now).filter { if case .undecided = $0.kind { true } else { false } }
        XCTAssertEqual(undecided.map(\.fire), [Moment(monday, TimeOfDay(20, 0)), Moment(monday.adding(days: 1), TimeOfDay(20, 0))])
    }

    func testUndecidedFollowsTheSettings() {
        let thursday = monday.adding(days: 3)
        let leg = UndecidedLeg(missionID: "daycare", missionName: "Daycare", leg: .pickUp, by: TimeOfDay(18, 0), usual: TimeOfDay(17, 0))
        var plan = DayPlan(date: thursday, shift: nil, cancelledMissions: [], assignments: [], notes: [],
                           missingShift: false, consumedEventIDs: [])
        plan.undecided = [leg]
        let forecast = Forecast(days: [emptyDay(thursday, plan: plan)], overdue: [], unsorted: [])
        func fires(_ settings: ReminderSettings) -> [Moment] {
            ReminderPlanner(settings: settings).reminders(for: forecast, now: now)
                .filter { if case .undecided = $0.kind { true } else { false } }.map(\.fire)
        }
        // Recap only.
        XCTAssertEqual(fires(ReminderSettings(undecidedDaysAhead: 1)), [])
        // No recap: the evening before is announced instead.
        XCTAssertEqual(fires(ReminderSettings(briefEnabled: false, undecidedDaysAhead: 2)),
                       [Moment(monday.adding(days: 1), TimeOfDay(20, 0)), Moment(monday.adding(days: 2), TimeOfDay(20, 0))])
        let briefs = ReminderPlanner(settings: ReminderSettings(briefEnabled: false)).reminders(for: forecast, now: now)
            .filter { if case .brief = $0.kind { true } else { false } }
        XCTAssertTrue(briefs.isEmpty)
    }

    func testLeaveWorkLevelFollowsTheSettings() {
        let tuesday = monday.adding(days: 1)
        let plan = DayPlan(date: tuesday, shift: nil, cancelledMissions: [], assignments: [],
                           notes: [.leaveWork(at: TimeOfDay(16, 30), reason: .pickUp)],
                           missingShift: false, consumedEventIDs: [])
        let forecast = Forecast(days: [emptyDay(tuesday, plan: plan)], overdue: [], unsorted: [])
        let leave = ReminderPlanner(settings: ReminderSettings(leaveWorkLevel: .normal)).reminders(for: forecast, now: now)
            .filter { if case .leaveWork = $0.kind { true } else { false } }
        XCTAssertEqual(Set(leave.map(\.level)), [.normal])
    }

    func testLeaveWorkWarnsAheadThenOnTime() {
        let tuesday = monday.adding(days: 1)
        let plan = DayPlan(date: tuesday, shift: nil, cancelledMissions: [], assignments: [],
                           notes: [.leaveWork(at: TimeOfDay(16, 30), reason: .pickUp)],
                           missingShift: false, consumedEventIDs: [])
        let forecast = Forecast(days: [emptyDay(tuesday, plan: plan)], overdue: [], unsorted: [])
        let leave = planner.reminders(for: forecast, now: now).filter { if case .leaveWork = $0.kind { true } else { false } }
        XCTAssertEqual(leave.map(\.fire), [Moment(tuesday, TimeOfDay(16, 15)), Moment(tuesday, TimeOfDay(16, 30))])
        XCTAssertEqual(leave.first?.level, .alarm)
    }

    func testUsualLeaveWorkWarnsAheadThenOnTime() {
        let tuesday = monday.adding(days: 1)
        let plan = DayPlan(date: tuesday, shift: nil, cancelledMissions: [], assignments: [],
                           notes: [.leaveWorkUsually(at: TimeOfDay(17, 0))],
                           missingShift: false, consumedEventIDs: [])
        let forecast = Forecast(days: [emptyDay(tuesday, plan: plan)], overdue: [], unsorted: [])
        let leave = planner.reminders(for: forecast, now: now).filter { if case .leaveWork = $0.kind { true } else { false } }
        XCTAssertEqual(leave.map(\.fire), [Moment(tuesday, TimeOfDay(16, 45)), Moment(tuesday, TimeOfDay(17, 0))])
        XCTAssertEqual(Set(leave.map(\.level)), [.alarm])
    }

    func testLeaveWorkJustAfterMidnightIsWarnedTheDayBefore() {
        let tuesday = monday.adding(days: 1)
        let plan = DayPlan(date: tuesday, shift: nil, cancelledMissions: [], assignments: [],
                           notes: [.leaveWork(at: TimeOfDay(0, 10), reason: .partnerLeavesRemote)],
                           missingShift: false, consumedEventIDs: [])
        let forecast = Forecast(days: [emptyDay(tuesday, plan: plan)], overdue: [], unsorted: [])
        let leave = planner.reminders(for: forecast, now: now).filter { if case .leaveWork = $0.kind { true } else { false } }
        XCTAssertEqual(leave.first?.fire, Moment(monday, TimeOfDay(23, 55)))
    }

    func testMyDropOffIsRemindedBefore() {
        let tuesday = monday.adding(days: 1)
        let mine = Assignment(missionID: "daycare", missionName: "Daycare", leg: .dropOff, person: .me,
                              by: TimeOfDay(9, 0), usual: TimeOfDay(8, 30), isOverride: false)
        let theirs = Assignment(missionID: "daycare", missionName: "Daycare", leg: .pickUp, person: .partner,
                                by: TimeOfDay(18, 0), usual: TimeOfDay(17, 0), isOverride: false)
        let plan = DayPlan(date: tuesday, shift: nil, cancelledMissions: [], assignments: [mine, theirs], notes: [],
                           missingShift: false, consumedEventIDs: [])
        let forecast = Forecast(days: [emptyDay(tuesday, plan: plan)], overdue: [], unsorted: [])
        let legs = planner.reminders(for: forecast, now: now).filter { if case .leg = $0.kind { true } else { false } }
        XCTAssertEqual(legs.map(\.fire), [Moment(tuesday, TimeOfDay(8, 0)), Moment(tuesday, TimeOfDay(8, 30))])
        XCTAssertEqual(Set(legs.map(\.level)), [.alarm])
    }

    func testMyPickUpIsRemindedWhenNoLeaveWorkTimeSaysIt() {
        let tuesday = monday.adding(days: 1)
        let pickUp = Assignment(missionID: "daycare", missionName: "Daycare", leg: .pickUp, person: .me,
                                by: TimeOfDay(18, 0), usual: TimeOfDay(17, 0), isOverride: true)
        let free = DayPlan(date: tuesday, shift: nil, cancelledMissions: [], assignments: [pickUp], notes: [],
                           missingShift: false, consumedEventIDs: [])
        let legs = planner.reminders(for: Forecast(days: [emptyDay(tuesday, plan: free)], overdue: [], unsorted: []), now: now)
            .filter { if case .leg = $0.kind { true } else { false } }
        XCTAssertEqual(legs.map(\.fire), [Moment(tuesday, TimeOfDay(16, 30)), Moment(tuesday, TimeOfDay(17, 0))])

        let atWork = DayPlan(date: tuesday, shift: nil, cancelledMissions: [], assignments: [pickUp],
                             notes: [.leaveWork(at: TimeOfDay(16, 30), reason: .pickUp)],
                             missingShift: false, consumedEventIDs: [])
        let none = planner.reminders(for: Forecast(days: [emptyDay(tuesday, plan: atWork)], overdue: [], unsorted: []), now: now)
            .filter { if case .leg = $0.kind { true } else { false } }
        XCTAssertTrue(none.isEmpty)
    }

    func testNearestRemindersWinWithinTheLimit() {
        let small = ReminderPlanner(settings: ReminderSettings(limit: 3))
        let days = (0 ..< 10).map { emptyDay(monday.adding(days: $0)) }
        let reminders = small.reminders(for: Forecast(days: days, overdue: [], unsorted: []), now: now)
        XCTAssertEqual(reminders.count, 3)
        XCTAssertEqual(reminders.map(\.fire), reminders.map(\.fire).sorted())
        XCTAssertEqual(reminders.first?.fire, Moment(monday, TimeOfDay(20, 30)))
    }

    func testRuleEngineCarriesTheEventTime() {
        let rule = Rule(id: "r", keywords: ["dinner"], steps: [RuleStep("Think of a present", .daysBefore(3))])
        let event = CalendarEvent(id: "e", title: "Dinner at friends", start: monday.adding(days: 3), startTime: TimeOfDay(19, 0))
        XCTAssertEqual(RuleEngine(rules: [rule]).tasks(for: [event]).first?.eventTime, TimeOfDay(19, 0))
    }
}
