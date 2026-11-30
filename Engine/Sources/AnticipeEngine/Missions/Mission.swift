/// A daily task shared between the two parents, with a morning leg and an evening leg.
///
/// Daycare is just one template: school, after-school care or a dog sitter are described the same way.
public struct Mission: Hashable, Sendable, Codable, Identifiable {
    public var id: String
    /// Displayed name. An event "<cancel prefix> <name>" cancels the mission for that day.
    public var name: String
    /// Days the mission takes place.
    public var weekdays: Set<Weekday>
    /// Latest drop-off time in the morning.
    public var dropOffBy: TimeOfDay
    /// Latest pick-up time in the evening (closing time).
    public var pickUpBy: TimeOfDay
    /// Usual drop-off time, if earlier habits differ from the deadline.
    public var usualDropOff: TimeOfDay?
    /// Usual pick-up time, if earlier than closing time.
    public var usualPickUp: TimeOfDay?
    /// Travel time from work to the mission, in minutes. Use the longest usual trip.
    public var commuteMinutes: Int

    public init(
        id: String,
        name: String,
        weekdays: Set<Weekday> = Weekday.workweek,
        dropOffBy: TimeOfDay,
        pickUpBy: TimeOfDay,
        usualDropOff: TimeOfDay? = nil,
        usualPickUp: TimeOfDay? = nil,
        commuteMinutes: Int
    ) {
        self.id = id
        self.name = name
        self.weekdays = weekdays
        self.dropOffBy = dropOffBy
        self.pickUpBy = pickUpBy
        self.usualDropOff = usualDropOff
        self.usualPickUp = usualPickUp
        self.commuteMinutes = commuteMinutes
    }

    /// The usual time of a leg, or its deadline when no habit is set.
    public func usualTime(_ leg: Leg) -> TimeOfDay {
        switch leg {
        case .dropOff: usualDropOff ?? dropOffBy
        case .pickUp: usualPickUp ?? pickUpBy
        }
    }

    /// The deadline of a leg.
    public func deadline(_ leg: Leg) -> TimeOfDay {
        leg == .dropOff ? dropOffBy : pickUpBy
    }

    /// Daycare template, with starting values to adjust in the settings.
    public static func daycare(
        name: String = Vocabulary.french.defaultMissionName,
        dropOffBy: TimeOfDay = TimeOfDay(9, 0),
        pickUpBy: TimeOfDay = TimeOfDay(18, 0),
        usualDropOff: TimeOfDay? = nil,
        usualPickUp: TimeOfDay? = nil,
        commuteMinutes: Int = 30
    ) -> Mission {
        Mission(
            id: "daycare",
            name: name,
            dropOffBy: dropOffBy,
            pickUpBy: pickUpBy,
            usualDropOff: usualDropOff,
            usualPickUp: usualPickUp,
            commuteMinutes: commuteMinutes
        )
    }
}

/// The two legs of a mission.
public enum Leg: String, Hashable, Sendable, Codable {
    case dropOff
    case pickUp
}

/// Settings of the shift engine.
public struct ScheduleSettings: Sendable {
    public var missions: [Mission]
    /// Calendar where the other parent enters their shifts. `nil` = all calendars.
    public var partnerCalendar: String?
    /// Remote-location prefixes in shift titles.
    public var remotePrefixes: [String]
    /// When to leave work if the other parent leaves for a remote night shift.
    public var remoteDeparture: TimeOfDay
    /// From this time on, an event of the other parent counts as an evening out.
    public var eveningStartsAt: TimeOfDay
    /// Who does the morning leg when the other parent is not working (day off, recovery without a night).
    public var defaultDropOff: Person
    /// Language of the calendar titles.
    public var vocabulary: Vocabulary

    public init(
        missions: [Mission] = [.daycare()],
        partnerCalendar: String? = nil,
        remotePrefixes: [String] = [],
        remoteDeparture: TimeOfDay = TimeOfDay(16, 30),
        eveningStartsAt: TimeOfDay = TimeOfDay(17, 0),
        defaultDropOff: Person = .me,
        vocabulary: Vocabulary = .french
    ) {
        self.missions = missions
        self.partnerCalendar = partnerCalendar
        self.remotePrefixes = remotePrefixes
        self.remoteDeparture = remoteDeparture
        self.eveningStartsAt = eveningStartsAt
        self.defaultDropOff = defaultDropOff
        self.vocabulary = vocabulary
    }

    var shiftParser: ShiftParser { ShiftParser(remotePrefixes: remotePrefixes, vocabulary: vocabulary) }
}
