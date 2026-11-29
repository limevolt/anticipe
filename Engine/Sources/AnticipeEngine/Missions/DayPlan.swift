/// Qui fait un moment d'une mission, et à quelle heure au plus tard.
public struct Assignment: Hashable, Sendable, Codable {
    public let missionID: String
    public let missionName: String
    public let leg: Leg
    public let person: Person
    /// Heure limite (dépôt avant, ou récupération avant).
    public let by: TimeOfDay
    /// Vrai si l'utilisateur a forcé ce choix à la main pour ce jour.
    public let isOverride: Bool
}

/// Ce que la journée change pour l'utilisateur au boulot ou à la maison.
public enum DayNote: Hashable, Sendable, Codable {
    /// Arriver plus tard au boulot (après l'aller de la mission).
    case arriveLate(after: TimeOfDay)
    /// Quitter le boulot à cette heure (récupération, ou départ de l'autre parent). Niveau alarme.
    case leaveWork(at: TimeOfDay, reason: Reason)
    /// Être rentré avant le départ de l'autre parent.
    case beHome(by: TimeOfDay)
    /// Soirée seul avec l'enfant.
    case aloneEvening(from: TimeOfDay?)
    /// L'autre parent travaille un jour sans mission (week-end) : l'enfant reste avec toi.
    case youHaveTheChild

    public enum Reason: String, Hashable, Sendable, Codable {
        case pickUp
        case partnerLeavesRemote
    }
}

/// Le plan d'un jour : le poste de l'autre parent, qui fait quoi, et ce que ça change pour toi.
public struct DayPlan: Hashable, Sendable, Codable {
    public let date: LocalDate
    /// Poste reconnu ce jour-là, s'il y en a un.
    public let shift: Shift?
    /// Missions annulées par un « Pas de … ».
    public let cancelledMissions: [String]
    public let assignments: [Assignment]
    public let notes: [DayNote]
    /// Un jour de mission sans poste connu : on ne sait pas qui fait quoi.
    public let missingShift: Bool
    /// Identifiants des événements lus comme postes ou annulations (ils ne sont pas « à trier »).
    public let consumedEventIDs: Set<String>

    public func assignment(_ leg: Leg, mission: String) -> Assignment? {
        assignments.first { $0.leg == leg && $0.missionID == mission }
    }

    public var isAloneEvening: Bool {
        notes.contains { if case .aloneEvening = $0 { return true } else { return false } }
    }
}

/// Un choix forcé à la main pour un jour donné (« ce jeudi, c'est moi qui dépose »).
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
