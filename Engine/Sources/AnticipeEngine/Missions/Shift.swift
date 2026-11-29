/// Qui fait quoi. `me` est la personne qui utilise l'app (« Toi »), `partner` l'autre parent (« Elle »).
public enum Person: String, Sendable, Codable, CaseIterable {
    case me
    case partner
}

/// Un poste de l'autre parent, reconnu dans le titre d'un événement.
public struct Shift: Hashable, Sendable, Codable {
    public enum Kind: Hashable, Sendable, Codable {
        /// Poste avec heure de début et de fin. Une fin avant le début = poste de nuit.
        case work(start: TimeOfDay, end: TimeOfDay)
        /// Jour de récupération (souvent le lendemain d'une nuit).
        case recovery
        /// Jour de congé.
        case dayOff
    }

    public let kind: Kind
    /// Poste dans un lieu éloigné (préfixe configurable, ex. « LOIN 18-8 »).
    public let isRemote: Bool

    public init(kind: Kind, isRemote: Bool = false) {
        self.kind = kind
        self.isRemote = isRemote
    }

    public var isNight: Bool {
        if case let .work(start, end) = kind { return end <= start }
        return false
    }

    public var isWork: Bool {
        if case .work = kind { return true }
        return false
    }

    public var startTime: TimeOfDay? {
        if case let .work(start, _) = kind { return start }
        return nil
    }

    public var endTime: TimeOfDay? {
        if case let .work(_, end) = kind { return end }
        return nil
    }
}

/// Reconnaît les postes dans les titres : « 8-18 », « 10h30-18 », « 18-8 », « Récup », « Congé »,
/// avec un éventuel préfixe de lieu éloigné (« LOIN 18-8 »).
public struct ShiftParser: Sendable {
    public var remotePrefixes: [String]
    public var recoveryWords: [String]
    public var dayOffWords: [String]

    public init(
        remotePrefixes: [String] = [],
        recoveryWords: [String] = ["recup", "recuperation"],
        dayOffWords: [String] = ["conge", "conges", "vacances", "off"]
    ) {
        self.remotePrefixes = remotePrefixes
        self.recoveryWords = recoveryWords
        self.dayOffWords = dayOffWords
    }

    public func parse(_ title: String) -> Shift? {
        var words = TextNormalizer.words(title)
        guard !words.isEmpty else { return nil }

        var isRemote = false
        let prefixes = Set(remotePrefixes.flatMap(TextNormalizer.words))
        if words.count > 1, prefixes.contains(words[0]) {
            isRemote = true
            words.removeFirst()
        }

        if words.count == 1 {
            if recoveryWords.contains(words[0]) { return Shift(kind: .recovery, isRemote: isRemote) }
            if dayOffWords.contains(words[0]) { return Shift(kind: .dayOff, isRemote: isRemote) }
        }

        // Le reste doit être exactement « début-fin ». On repart du texte pour garder le tiret.
        let compact = TextNormalizer.fold(title)
            .split(separator: " ", omittingEmptySubsequences: true)
            .filter { !prefixes.contains(String($0)) }
            .joined()
        let parts = compact.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 2,
              let start = Self.time(String(parts[0])),
              let end = Self.time(String(parts[1])),
              start != end
        else { return nil }
        return Shift(kind: .work(start: start, end: end), isRemote: isRemote)
    }

    /// « 8 », « 08 », « 8h », « 8h30 », « 8:30 » → heure. Rien d'autre n'est accepté.
    static func time(_ text: String) -> TimeOfDay? {
        let separators: Set<Character> = ["h", ":"]
        var hourText = ""
        var minuteText = ""
        var afterSeparator = false
        for ch in text {
            if ch.isASCII, ch.isNumber {
                if afterSeparator { minuteText.append(ch) } else { hourText.append(ch) }
            } else if separators.contains(ch), !afterSeparator {
                afterSeparator = true
            } else {
                return nil
            }
        }
        guard (1...2).contains(hourText.count), let hour = Int(hourText), hour <= 24 else { return nil }
        guard minuteText.isEmpty || minuteText.count == 2 else { return nil }
        let minute = Int(minuteText) ?? 0
        guard minute < 60 else { return nil }
        // « 24 » = fin de journée, pas minuit du jour même : « 14-24 » n'est pas une nuit.
        if hour == 24 { return minute == 0 ? TimeOfDay(23, 59) : nil }
        return TimeOfDay(hour, minute)
    }
}
