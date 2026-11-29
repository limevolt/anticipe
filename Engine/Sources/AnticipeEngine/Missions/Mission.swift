/// Une mission quotidienne à partager entre les deux parents, avec un aller le matin et un retour le soir.
///
/// La crèche n'est qu'un modèle : école, garderie, accueil du chien… se décrivent de la même façon.
public struct Mission: Hashable, Sendable, Codable, Identifiable {
    public var id: String
    /// Nom affiché (« Crèche »). Un événement « Pas de <nom> » annule la mission ce jour-là.
    public var name: String
    /// Jours où la mission a lieu.
    public var weekdays: Set<Weekday>
    /// Heure limite pour déposer le matin.
    public var dropOffBy: TimeOfDay
    /// Heure limite pour récupérer le soir (fermeture).
    public var pickUpBy: TimeOfDay
    /// Trajet du boulot jusqu'au lieu de la mission, en minutes.
    public var commuteMinutes: Int

    public init(
        id: String,
        name: String,
        weekdays: Set<Weekday> = Weekday.workweek,
        dropOffBy: TimeOfDay,
        pickUpBy: TimeOfDay,
        commuteMinutes: Int
    ) {
        self.id = id
        self.name = name
        self.weekdays = weekdays
        self.dropOffBy = dropOffBy
        self.pickUpBy = pickUpBy
        self.commuteMinutes = commuteMinutes
    }

    /// Modèle « Crèche », avec des valeurs de départ à ajuster dans les réglages.
    public static func daycare(
        dropOffBy: TimeOfDay = TimeOfDay(9, 0),
        pickUpBy: TimeOfDay = TimeOfDay(18, 0),
        commuteMinutes: Int = 30
    ) -> Mission {
        Mission(
            id: "creche",
            name: "Crèche",
            dropOffBy: dropOffBy,
            pickUpBy: pickUpBy,
            commuteMinutes: commuteMinutes
        )
    }
}

/// Les deux moments d'une mission.
public enum Leg: String, Hashable, Sendable, Codable {
    case dropOff
    case pickUp
}

/// Réglages du moteur d'horaires.
public struct ScheduleSettings: Hashable, Sendable, Codable {
    public var missions: [Mission]
    /// Agenda où l'autre parent encode ses postes. `nil` = tous les agendas.
    public var partnerCalendar: String?
    /// Préfixes de lieu éloigné dans les titres de postes (« LOIN »).
    public var remotePrefixes: [String]
    /// Heure à laquelle quitter le boulot quand l'autre parent part de nuit dans un lieu éloigné.
    public var remoteDeparture: TimeOfDay
    /// À partir de cette heure, un événement de l'autre parent compte comme une soirée.
    public var eveningStartsAt: TimeOfDay
    /// Qui fait l'aller quand l'autre parent ne travaille pas (congé, récup sans nuit).
    public var defaultDropOff: Person

    public init(
        missions: [Mission] = [.daycare()],
        partnerCalendar: String? = nil,
        remotePrefixes: [String] = [],
        remoteDeparture: TimeOfDay = TimeOfDay(16, 30),
        eveningStartsAt: TimeOfDay = TimeOfDay(17, 0),
        defaultDropOff: Person = .me
    ) {
        self.missions = missions
        self.partnerCalendar = partnerCalendar
        self.remotePrefixes = remotePrefixes
        self.remoteDeparture = remoteDeparture
        self.eveningStartsAt = eveningStartsAt
        self.defaultDropOff = defaultDropOff
    }

    var shiftParser: ShiftParser { ShiftParser(remotePrefixes: remotePrefixes) }
}
