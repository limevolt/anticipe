/// Déduit, jour par jour, qui fait chaque mission à partir des postes de l'autre parent.
///
/// Règle générale : si l'autre parent travaille déjà à l'heure limite du matin (ou rentre d'une nuit),
/// tu fais l'aller ; s'il travaille encore à l'heure limite du soir, tu fais le retour.
/// Toute décision peut être forcée à la main pour un jour (`AssignmentOverride`).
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
            let cancelling = events.filter {
                $0.covers(date) && TextNormalizer.contains($0.title, phrase: "pas de \(mission.name)")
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
        for mission in active {
            for leg in [Leg.dropOff, .pickUp] {
                let forced = overrides.last {
                    $0.date == date && $0.missionID == mission.id && $0.leg == leg
                }
                let person = forced?.person ?? decide(leg, mission: mission, shift: shift, backFromNight: backFromNight)
                guard let person else { continue }
                assignments.append(Assignment(
                    missionID: mission.id,
                    missionName: mission.name,
                    leg: leg,
                    person: person,
                    by: leg == .dropOff ? mission.dropOffBy : mission.pickUpBy,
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

        return DayPlan(
            date: date,
            shift: shift,
            cancelledMissions: cancelled,
            assignments: assignments,
            notes: notes,
            missingShift: missingShift,
            consumedEventIDs: consumed
        )
    }

    public func plan(
        from start: LocalDate,
        days: Int,
        events: [CalendarEvent],
        overrides: [AssignmentOverride] = []
    ) -> [DayPlan] {
        (0..<max(days, 0)).map { plan(start.adding(days: $0), events: events, overrides: overrides) }
    }

    // MARK: - Décisions

    private func decide(_ leg: Leg, mission: Mission, shift: Shift?, backFromNight: Bool) -> Person? {
        switch leg {
        case .dropOff:
            if backFromNight { return .me }
            guard let shift else { return nil }
            switch shift.kind {
            case .recovery, .dayOff:
                return settings.defaultDropOff
            case let .work(start, _):
                // Elle dépose seulement si elle a le temps d'arriver ensuite au travail.
                return start < mission.dropOffBy.adding(minutes: mission.commuteMinutes) ? .me : .partner
            }
        case .pickUp:
            guard let shift else { return backFromNight ? .partner : nil }
            switch shift.kind {
            case .recovery, .dayOff:
                return .partner
            case let .work(start, end):
                if shift.isNight {
                    // Elle part le soir : elle récupère si elle est encore là à la fermeture.
                    return start < mission.pickUpBy ? .me : .partner
                }
                // Elle travaille encore quand il faudrait partir chercher l'enfant.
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
        if let earliest = leaveTimes.min() {
            notes.append(.leaveWork(at: earliest, reason: .pickUp))
        }

        var aloneFrom: [TimeOfDay?] = evenings
        let iPickUp = !leaveTimes.isEmpty
        if let shift, shift.isNight, let start = shift.startTime {
            // Si tu récupères toi-même, l'heure de récupération suffit ; sinon l'enfant est avec elle
            // et il faut être rentré avant son départ.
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

    // MARK: - Lecture de l'agenda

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
            // Un congé ou une récup peut couvrir plusieurs jours ; un poste se lit le jour où il commence.
            if event.start == date || !shift.isWork { return (shift, event.id) }
        }
        return nil
    }

    /// Événements du soir de l'autre parent (« Ciné 18h30 ») : l'heure vient de l'événement ou du titre.
    private func partnerEvenings(
        on date: LocalDate,
        in events: [CalendarEvent],
        parser: ShiftParser,
        consumed: inout Set<String>
    ) -> [TimeOfDay?] {
        // Sans agenda dédié, impossible de savoir qu'une soirée est la sienne.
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

    /// Cherche une heure écrite dans un titre : « Ciné 18h30 », « Sport 19h ».
    static func timeInTitle(_ title: String) -> TimeOfDay? {
        for word in TextNormalizer.fold(title).split(separator: " ") {
            let w = String(word)
            guard w.contains("h") || w.contains(":") else { continue }
            if let time = ShiftParser.time(w) { return time }
        }
        return nil
    }
}
