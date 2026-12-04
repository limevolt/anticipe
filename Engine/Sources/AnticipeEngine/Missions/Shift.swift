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

/// Recognizes shifts in titles: "8-18", "10h30-18", "8h to 18h", "18-8", a recovery or day-off word,
/// with an optional remote-location prefix ("FAR 18-8"). A timed event titled with a work word
/// ("Work", 8:00 to 18:00) is a shift too, with the event's own hours.
public struct ShiftParser: Sendable {
    public var remotePrefixes: [String]
    public var recoveryWords: [String]
    public var dayOffWords: [String]
    public var workWords: [String]
    public var rangeWords: [String]

    public init(remotePrefixes: [String] = [], vocabulary: Vocabulary = .french) {
        self.remotePrefixes = remotePrefixes
        self.recoveryWords = vocabulary.recoveryWords
        self.dayOffWords = vocabulary.dayOffWords
        self.workWords = vocabulary.workWords
        self.rangeWords = vocabulary.rangeWords
    }

    /// The shift an event stands for: hours written in the title first, then a work word
    /// with the event's own start and end ("Work", 18:00 to 08:00 the next day is a night shift).
    public func parse(_ event: CalendarEvent) -> Shift? {
        if let shift = parse(event.title) { return shift }
        // An end time before the start can only be the next day (18:00 to 00:00 or 08:00);
        // equal times are a full day (08:00 to 08:00 the next day), never an empty event.
        guard let start = event.startTime, let end = event.endTime,
              start != end || event.end > event.start
        else { return nil }
        var words = TextNormalizer.words(event.title)
        let isRemote = words.count > 1 && isRemotePrefix(words[0])
        if isRemote || (words.count > 1 && Self.isPlaceCode(event.title)) { words.removeFirst() }
        guard words.count == 1, isWorkWord(words[0]) else { return nil }
        // Ending at midnight is the end of the day, as "14-24" in a title: not a night shift.
        let close = end == TimeOfDay(0, 0) && start != end ? TimeOfDay(23, 59) : end
        return Shift(kind: .work(start: start, end: close), isRemote: isRemote)
    }

    /// A remote-location prefix, compared in folded form ("far" for "FAR").
    private func isRemotePrefix(_ word: String) -> Bool {
        remotePrefixes.contains { TextNormalizer.words($0).contains(word) }
    }

    private func isWorkWord(_ word: String) -> Bool {
        workWords.contains { TextNormalizer.words($0) == [word] }
    }

    public func parse(_ title: String) -> Shift? {
        var words = TextNormalizer.words(title)
        guard !words.isEmpty else { return nil }

        let isRemote = words.count > 1 && isRemotePrefix(words[0])
        if isRemote { words.removeFirst() }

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
        // A work word around the hours says nothing more ("Work 8-18", "8-18 work").
        if tokens.count > 1, isWorkWord(String(tokens[0])) { tokens.removeFirst() }
        if tokens.count > 1, let last = tokens.last, isWorkWord(String(last)) { tokens.removeLast() }
        // "8h to 18h": the word between the two times stands for the dash.
        let ranges = Set(rangeWords.map(TextNormalizer.fold))
        let compact = tokens.map { ranges.contains(String($0)) ? "-" : String($0) }.joined()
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
