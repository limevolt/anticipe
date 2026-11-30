/// Works out, day by day, who does each mission from the other parent's shifts.
///
/// General rule: if the other parent is already at work by the morning deadline (or is coming back
/// from a night shift), you do the morning leg; if they are still at work at the evening deadline,
/// you do the evening leg. Any decision can be forced by hand for a day (`AssignmentOverride`).
public struct ShiftEngine: Sendable {
    public var settings: ScheduleSettings

    public init(settings: ScheduleSettings) {
        self.settings = settings
    }

    public func plan(
        _ date: LocalDate,
        events: [CalendarEvent],
        overrides: [AssignmentOverride] = []
    ) -> DayPlan {
        let parser = settings.shiftParser
        let partnerEvents = events.filter(isPartnerEvent)

        let today = shift(on: date, in: partnerEvents, parser: parser)
        let yesterday = shift(on: date.adding(days: -1), in: partnerEvents, parser: parser)
        let backFromNight = yesterday?.shift.isNight == true

        var consumed = Set(today.map { [$0.eventID] } ?? [])
        var cancelled: [String] = []
        for mission in settings.missions {
            let phrase = "\(settings.vocabulary.cancelPrefix) \(mission.name)"
            let cancelling = events.filter {
                $0.covers(date) && TextNormalizer.contains($0.title, phrase: phrase)
            }
            if !cancelling.isEmpty {
                cancelled.append(mission.id)
                consumed.formUnion(cancelling.map(\.id))
            }
        }

        let active = settings.missions.filter {
            $0.weekdays.contains(date.weekday) && !cancelled.contains($0.id)
        }
        let shift = today?.shift
        let missingShift = !active.isEmpty && shift == nil && !backFromNight

        var assignments: [Assignment] = []
        var undecided: [UndecidedLeg] = []
        for mission in active {
            for leg in [Leg.dropOff, .pickUp] {
                let forced = overrides.last {
                    $0.date == date && $0.missionID == mission.id && $0.leg == leg
                }
                let kind = Self.dayKind(leg, shift: shift, backFromNight: backFromNight)
                let choice = kind.map { legChoice(for: $0, leg, shift: shift) } ?? LegChoice.automatic
                if forced == nil, choice == .toDecide {
                    undecided.append(UndecidedLeg(
                        missionID: mission.id,
                        missionName: mission.name,
                        leg: leg,
                        by: mission.deadline(leg),
                        usual: mission.usualTime(leg)
                    ))
                    continue
                }
                let chosen: Person? = switch choice {
                case .me: .me
                case .partner: .partner
                case .automatic, .toDecide: nil
                }
                let person = forced?.person ?? chosen ?? decide(leg, mission: mission, shift: shift, backFromNight: backFromNight)
                guard let person else { continue }
                assignments.append(Assignment(
                    missionID: mission.id,
                    missionName: mission.name,
                    leg: leg,
                    person: person,
                    by: mission.deadline(leg),
                    usual: mission.usualTime(leg),
                    isOverride: forced != nil
                ))
            }
        }

        let notes = self.notes(
            assignments: assignments,
            active: active,
            shift: shift,
            evenings: partnerEvenings(on: date, in: partnerEvents, parser: parser, consumed: &consumed)
        )

        var plan = DayPlan(
            date: date,
            shift: shift,
            cancelledMissions: cancelled,
            assignments: assignments,
            notes: notes,
            missingShift: missingShift,
            consumedEventIDs: consumed
        )
        plan.undecided = undecided
        return plan
    }

    /// The row for these exact hours first, then the general row of that kind of day.
    private func legChoice(for kind: DayKind, _ leg: Leg, shift: Shift?) -> LegChoice {
        if kind == .day || kind == .night, let hours = shift?.hoursKey,
           let exact = settings.legChoices[LegRule(kind, leg, hours: hours)] {
            return exact
        }
        return settings.legChoices[LegRule(kind, leg)] ?? .automatic
    }

    /// What "Automatic" gives for a shift, to show it next to the choice.
    public func automatic(_ leg: Leg, shift: Shift?, afterNight: Bool, mission: Mission) -> Person? {
        decide(leg, mission: mission, shift: shift, backFromNight: afterNight)
    }

    /// Which row of the shift table applies to a leg: the morning after a night wins for the drop-off.
    static func dayKind(_ leg: Leg, shift: Shift?, backFromNight: Bool) -> DayKind? {
        if backFromNight, leg == .dropOff || shift == nil { return .afterNight }
        guard let shift else { return nil }
        switch shift.kind {
        case .work: return shift.isNight ? .night : .day
        case .recovery: return .recovery
        case .dayOff: return .dayOff
        }
    }

    public func plan(
        from start: LocalDate,
        days: Int,
        events: [CalendarEvent],
        overrides: [AssignmentOverride] = []
    ) -> [DayPlan] {
        (0..<max(days, 0)).map { plan(start.adding(days: $0), events: events, overrides: overrides) }
    }

    // MARK: - Decisions

    private func decide(_ leg: Leg, mission: Mission, shift: Shift?, backFromNight: Bool) -> Person? {
        switch leg {
        case .dropOff:
            if backFromNight { return .me }
            guard let shift else { return nil }
            switch shift.kind {
            case .recovery, .dayOff:
                return settings.defaultDropOff
            case let .work(start, end):
                // The other parent drops off if they can still get to work on time afterwards,
                // or if an early shift is already over in time to drop off.
                let startsTooEarly = start < mission.dropOffBy.adding(minutes: mission.commuteMinutes)
                let endsInTime = !shift.isNight && end <= mission.dropOffBy.adding(minutes: -mission.commuteMinutes)
                return startsTooEarly && !endsInTime ? .me : .partner
            }
        case .pickUp:
            guard let shift else { return backFromNight ? .partner : nil }
            switch shift.kind {
            case .recovery, .dayOff:
                return .partner
            case let .work(start, end):
                if shift.isNight {
                    // They leave in the evening: they pick up if they are still home at closing time.
                    return start < mission.pickUpBy ? .me : .partner
                }
                // Still at work when someone has to leave for the pick-up.
                let mustLeave = mission.pickUpBy.adding(minutes: -mission.commuteMinutes)
                return start < mission.pickUpBy && end > mustLeave ? .me : .partner
            }
        }
    }

    private func notes(
        assignments: [Assignment],
        active: [Mission],
        shift: Shift?,
        evenings: [TimeOfDay?]
    ) -> [DayNote] {
        var notes: [DayNote] = []

        let myDropOffs = assignments.filter { $0.person == .me && $0.leg == .dropOff }
        if let latest = myDropOffs.map(\.by).max() {
            notes.append(.arriveLate(after: latest))
        }

        let leaveTimes = assignments
            .filter { $0.person == .me && $0.leg == .pickUp }
            .compactMap { a in active.first { $0.id == a.missionID }.map { a.by.adding(minutes: -$0.commuteMinutes) } }
        // Usual departure: the earliest usual pick-up over all of your pick-ups (a pick-up with no
        // habit counts at its deadline), so it is never later than the latest departure.
        let usualLeaveTimes = assignments
            .filter { $0.person == .me && $0.leg == .pickUp }
            .compactMap { a in active.first { $0.id == a.missionID }.map { a.usual.adding(minutes: -$0.commuteMinutes) } }
        if let latest = leaveTimes.min() {
            if let usual = usualLeaveTimes.min(), usual < latest {
                notes.append(.leaveWorkUsually(at: usual))
            }
            notes.append(.leaveWork(at: latest, reason: .pickUp))
        }

        var aloneFrom: [TimeOfDay?] = evenings
        let iPickUp = !leaveTimes.isEmpty
        if let shift, shift.isNight, let start = shift.startTime {
            // If you pick up yourself, the pick-up time is enough; otherwise the child is with the
            // other parent and you must be home before they leave.
            if !iPickUp {
                notes.append(shift.isRemote
                    ? .leaveWork(at: settings.remoteDeparture, reason: .partnerLeavesRemote)
                    : .beHome(by: start))
            }
            aloneFrom.append(start)
        }

        if let shift, shift.isWork, !shift.isNight, active.isEmpty {
            notes.append(.youHaveTheChild)
        }

        if !aloneFrom.isEmpty {
            let known = aloneFrom.compactMap { $0 }
            notes.append(.aloneEvening(from: known.min()))
        }
        return notes
    }

    // MARK: - Reading the calendar

    private func isPartnerEvent(_ event: CalendarEvent) -> Bool {
        guard let wanted = settings.partnerCalendar else { return true }
        return event.calendar.map(TextNormalizer.fold) == TextNormalizer.fold(wanted)
    }

    private func shift(
        on date: LocalDate,
        in events: [CalendarEvent],
        parser: ShiftParser
    ) -> (shift: Shift, eventID: String)? {
        for event in events where event.covers(date) {
            guard let shift = parser.parse(event.title) else { continue }
            // A day off or recovery can span several days; a work shift is read on the day it starts.
            if event.start == date || !shift.isWork { return (shift, event.id) }
        }
        return nil
    }

    /// The other parent's evening events ("Cinema 18h30"): the time comes from the event or its title.
    private func partnerEvenings(
        on date: LocalDate,
        in events: [CalendarEvent],
        parser: ShiftParser,
        consumed: inout Set<String>
    ) -> [TimeOfDay?] {
        // Without a dedicated calendar, there is no way to tell an evening is theirs.
        guard settings.partnerCalendar != nil else { return [] }
        var times: [TimeOfDay?] = []
        for event in events where event.start == date && !consumed.contains(event.id) {
            guard parser.parse(event.title) == nil else { continue }
            let time = event.startTime ?? Self.timeInTitle(event.title)
            if let time, time >= settings.eveningStartsAt {
                times.append(time)
                consumed.insert(event.id)
            }
        }
        return times
    }

    /// Finds a time written in a title: "Cinema 18h30", "Gym 19h".
    static func timeInTitle(_ title: String) -> TimeOfDay? {
        for word in TextNormalizer.fold(title).split(separator: " ") {
            let w = String(word)
            guard w.contains("h") || w.contains(":") else { continue }
            if let time = ShiftParser.time(w) { return time }
        }
        return nil
    }
}
