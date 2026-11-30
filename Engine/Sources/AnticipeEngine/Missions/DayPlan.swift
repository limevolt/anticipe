/// Who does one leg of a mission, and by what time.
public struct Assignment: Hashable, Sendable, Codable {
    public let missionID: String
    public let missionName: String
    public let leg: Leg
    public let person: Person
    /// Deadline (drop off before, or pick up before).
    public let by: TimeOfDay
    /// Usual time of this leg (equal to `by` when no habit is set).
    public let usual: TimeOfDay
    /// True if the user forced this choice by hand for this day.
    public let isOverride: Bool
}

/// What the day changes for the user, at work or at home.
public enum DayNote: Hashable, Sendable, Codable {
    /// Arrive later at work (after the morning leg).
    case arriveLate(after: TimeOfDay)
    /// Leave work at this time to keep the usual pick-up time. Reminder level.
    case leaveWorkUsually(at: TimeOfDay)
    /// Leave work at this time at the latest (pick-up deadline, or the other parent leaving). Alarm level.
    case leaveWork(at: TimeOfDay, reason: Reason)
    /// Be home before the other parent leaves.
    case beHome(by: TimeOfDay)
    /// Evening alone with the child.
    case aloneEvening(from: TimeOfDay?)
    /// The other parent works on a day without a mission (weekend): the child stays with you.
    case youHaveTheChild

    public enum Reason: String, Hashable, Sendable, Codable {
        case pickUp
        case partnerLeavesRemote
    }
}

/// The plan for one day: the other parent's shift, who does what, and what it changes for you.
public struct DayPlan: Hashable, Sendable, Codable {
    public let date: LocalDate
    /// Shift recognized that day, if any.
    public let shift: Shift?
    /// Missions cancelled by a "no …" event.
    public let cancelledMissions: [String]
    public let assignments: [Assignment]
    public let notes: [DayNote]
    /// A mission day with no known shift: we don't know who does what.
    public let missingShift: Bool
    /// Legs set "to decide" in the shift table and not yet decided for that day.
    public var undecided: [UndecidedLeg] = []
    /// Events read as shifts, cancellations or evenings out (they are not "to sort").
    public let consumedEventIDs: Set<String>

    public func assignment(_ leg: Leg, mission: String) -> Assignment? {
        assignments.first { $0.leg == leg && $0.missionID == mission }
    }

    public var isAloneEvening: Bool {
        notes.contains { if case .aloneEvening = $0 { return true } else { return false } }
    }
}

/// A choice forced by hand for a given day ("this Thursday, I drop off").
public struct AssignmentOverride: Hashable, Sendable, Codable {
    public let date: LocalDate
    public let missionID: String
    public let leg: Leg
    public let person: Person

    public init(date: LocalDate, missionID: String, leg: Leg, person: Person) {
        self.date = date
        self.missionID = missionID
        self.leg = leg
        self.person = person
    }
}

/// A leg nobody is set for yet: the two of you have to agree.
public struct UndecidedLeg: Hashable, Sendable, Codable {
    public let missionID: String
    public let missionName: String
    public let leg: Leg
    public let by: TimeOfDay
    public let usual: TimeOfDay
}
