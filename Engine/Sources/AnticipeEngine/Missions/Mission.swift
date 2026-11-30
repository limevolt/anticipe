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
    /// Who does each leg, by kind of day, when the user set it by hand. Missing = worked out.
    public var legChoices: [LegRule: LegChoice]

    public init(
        missions: [Mission] = [.daycare()],
        partnerCalendar: String? = nil,
        remotePrefixes: [String] = [],
        remoteDeparture: TimeOfDay = TimeOfDay(16, 30),
        eveningStartsAt: TimeOfDay = TimeOfDay(17, 0),
        defaultDropOff: Person = .me,
        vocabulary: Vocabulary = .french,
        legChoices: [LegRule: LegChoice] = [:]
    ) {
        self.missions = missions
        self.partnerCalendar = partnerCalendar
        self.remotePrefixes = remotePrefixes
        self.remoteDeparture = remoteDeparture
        self.eveningStartsAt = eveningStartsAt
        self.defaultDropOff = defaultDropOff
        self.vocabulary = vocabulary
        self.legChoices = legChoices
    }

    var shiftParser: ShiftParser { ShiftParser(remotePrefixes: remotePrefixes, vocabulary: vocabulary) }
}

/// The kinds of day the shift table distinguishes.
public enum DayKind: String, Hashable, Sendable, Codable, CaseIterable {
    /// A day shift (8-18, 10-18…).
    case day
    /// A night shift starts that evening (18-8).
    case night
    /// The morning after a night shift.
    case afterNight
    /// Recovery day.
    case recovery
    /// Day off.
    case dayOff
}

/// One cell of the shift table: a kind of day and a leg.
public struct LegRule: Hashable, Sendable, Codable {
    public let day: DayKind
    public let leg: Leg
    /// Only for these hours ("10-18"); `nil` = every shift of that kind. Wins over the general row.
    public let hours: String?

    public init(_ day: DayKind, _ leg: Leg, hours: String? = nil) {
        self.day = day
        self.leg = leg
        self.hours = hours
    }
}

/// What the user set for one cell of the shift table.
public enum LegChoice: String, Hashable, Sendable, Codable, CaseIterable {
    /// Worked out from the shift hours (the default).
    case automatic
    case me
    case partner
    /// To be agreed between the two: the app asks ahead instead of choosing.
    case toDecide
}
