/// Who does what. `me` is the person using the app, `partner` is the other parent.
public enum Person: String, Sendable, Codable, CaseIterable {
    case me
    case partner
}

/// A shift of the other parent, recognized in an event title.
public struct Shift: Hashable, Sendable, Codable {
    public enum Kind: Hashable, Sendable, Codable {
        /// Shift with a start and an end time. An end before the start means a night shift.
        case work(start: TimeOfDay, end: TimeOfDay)
        /// Recovery day (often the day after a night shift).
        case recovery
        /// Day off.
        case dayOff
    }

    public let kind: Kind
    /// Shift at a remote location (configurable prefix, e.g. "FAR 18-8").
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

    /// The hours as a short key, "10-18" or "8h30-17": one row of the shift table per key.
    public var hoursKey: String? {
        guard case let .work(start, end) = kind else { return nil }
        func short(_ t: TimeOfDay) -> String { t.minute == 0 ? "\(t.hour)" : "\(t.hour)h\(t.minute < 10 ? "0" : "")\(t.minute)" }
        return "\(short(start))-\(short(end))"
    }

    public var endTime: TimeOfDay? {
        if case let .work(_, end) = kind { return end }
        return nil
    }
}

/// Recognizes shifts in titles: "8-18", "10h30-18", "18-8", a recovery or day-off word,
/// with an optional remote-location prefix ("FAR 18-8").
public struct ShiftParser: Sendable {
    public var remotePrefixes: [String]
    public var recoveryWords: [String]
    public var dayOffWords: [String]

    public init(remotePrefixes: [String] = [], vocabulary: Vocabulary = .french) {
        self.remotePrefixes = remotePrefixes
        self.recoveryWords = vocabulary.recoveryWords
        self.dayOffWords = vocabulary.dayOffWords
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
            // Configured words may be written with accents or capitals: compare folded forms.
            if recoveryWords.contains(where: { TextNormalizer.words($0) == words }) {
                return Shift(kind: .recovery, isRemote: isRemote)
            }
            if dayOffWords.contains(where: { TextNormalizer.words($0) == words }) {
                return Shift(kind: .dayOff, isRemote: isRemote)
            }
        }

        // The rest must be exactly "start-end". Start again from the text to keep the dash,
        // dropping only a prefix recognized at the start ("18-8 FAR" is not a shift).
        var tokens = TextNormalizer.fold(title).split(separator: " ", omittingEmptySubsequences: true)
        if isRemote, !tokens.isEmpty {
            tokens.removeFirst()
        } else if tokens.count > 1, Self.isPlaceCode(title) {
            // A workplace code in capitals before the hours ("MLE 10-18"): a shift at a usual place.
            tokens.removeFirst()
        }
        let compact = tokens.joined()
        let parts = compact.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 2,
              let start = Self.time(String(parts[0])),
              let end = Self.time(String(parts[1])),
              start != end
        else { return nil }
        return Shift(kind: .work(start: start, end: end), isRemote: isRemote)
    }

    /// The title starts with a short code in capital letters ("WAR", "MLE"), as written for a workplace.
    static func isPlaceCode(_ title: String) -> Bool {
        guard let first = title.split(separator: " ").first else { return false }
        return (2...5).contains(first.count) && first.allSatisfy { $0.isLetter && $0.isUppercase }
    }

    /// "8", "08", "8h", "8h30", "8:30" → time. Nothing else is accepted.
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
        // "24" means end of day, not midnight of the same day: "14-24" is not a night shift.
        if hour == 24 { return minute == 0 ? TimeOfDay(23, 59) : nil }
        return TimeOfDay(hour, minute)
    }
}
