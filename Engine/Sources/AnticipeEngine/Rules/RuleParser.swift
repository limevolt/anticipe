/// Ce que le parseur a compris d'une phrase dictée. Les champs non reconnus restent vides :
/// l'app ouvre alors le formulaire prérempli.
public struct RuleDraft: Hashable, Sendable {
    public var keywords: [String]
    public var action: String?
    public var offset: Offset?
    public var level: AlertLevel

    /// Tout a été compris : on peut proposer la carte « règle comprise ».
    public var isComplete: Bool {
        !keywords.isEmpty && !(action ?? "").isEmpty && offset != nil
    }

    public func rule(id: String) -> Rule? {
        guard isComplete, let action, let offset else { return nil }
        return Rule(id: id, keywords: keywords, steps: [RuleStep(action, offset)], level: level)
    }
}

/// Découpe une phrase type dictée :
/// « Quand je vois Ménage, rappelle-moi de ranger la maison la veille, c'est urgent. »
public enum RuleParser {
    public static func parse(_ sentence: String) -> RuleDraft {
        var text = FoldedText(sentence)
        var draft = RuleDraft(keywords: [], action: nil, offset: nil, level: .normal)

        // 1. Niveau, en fin de phrase.
        for (marker, level) in levelMarkers {
            if let range = text.lastRange(of: marker), text.isOnlyPunctuation(after: range.upperBound) {
                draft.level = level
                text = text.prefix(upTo: range.lowerBound)
                break
            }
        }

        // 2. Déclencheur : après « quand je vois », jusqu'à la virgule ou « rappelle-moi ».
        guard let trigger = triggerMarkers.lazy.compactMap({ text.firstRange(of: $0) }).first else {
            return draft
        }
        var rest = text.suffix(from: trigger.upperBound)
        let actionStart = actionMarkers.lazy.compactMap { rest.firstRange(of: $0) }.first
        let triggerEnd = [rest.firstIndex(of: ","), actionStart?.lowerBound].compactMap { $0 }.min()
            ?? rest.folded.endIndex
        draft.keywords = rest.original(rest.folded.startIndex..<triggerEnd)
            .splitKeywords()
        guard let actionStart else { return draft }
        rest = rest.suffix(from: actionStart.upperBound)

        // 3. Délai, où qu'il soit dans la suite ; le reste est l'action.
        for pattern in delayPatterns {
            if let (range, offset) = pattern(rest) {
                draft.offset = offset
                rest = rest.removing(range)
                break
            }
        }
        let action = rest.original(rest.folded.startIndex..<rest.folded.endIndex)
            .trimmingPunctuation()
            .removingLeadingLink()
        draft.action = action.isEmpty ? nil : action
        return draft
    }

    // MARK: - Vocabulaire

    private static let levelMarkers: [(String, AlertLevel)] = [
        ("c'est critique", .alarm), ("c est critique", .alarm), ("cest critique", .alarm),
        ("c'est urgent", .urgent), ("c est urgent", .urgent), ("cest urgent", .urgent),
    ]

    private static let triggerMarkers = [
        "quand je vois", "quand il y a", "quand j'ai", "si je vois", "chaque fois que je vois",
    ]

    private static let actionMarkers = [
        "rappelle-moi", "rappelle moi", "rappelle-nous", "fais-moi penser", "fais moi penser",
    ]

    private static let numberWords: [String: Int] = [
        "un": 1, "une": 1, "deux": 2, "trois": 3, "quatre": 4, "cinq": 5,
        "six": 6, "sept": 7, "huit": 8, "neuf": 9, "dix": 10, "quinze": 15,
    ]

    private static let weekdayWords: [String: Weekday] = [
        "lundi": .monday, "mardi": .tuesday, "mercredi": .wednesday, "jeudi": .thursday,
        "vendredi": .friday, "samedi": .saturday, "dimanche": .sunday,
    ]

    private typealias DelayPattern = @Sendable (FoldedText) -> (Range<String.Index>, Offset)?

    private static let delayPatterns: [DelayPattern] = [
        { t in t.firstRange(of: "l'avant-veille").map { ($0, .daysBefore(2)) } },
        { t in t.firstRange(of: "l'avant veille").map { ($0, .daysBefore(2)) } },
        { t in t.firstRange(of: "la veille").map { ($0, .daysBefore(1)) } },
        { t in t.firstRange(of: "le jour meme").map { ($0, .daysBefore(0)) } },
        { t in t.firstRange(of: "le jour j").map { ($0, .daysBefore(0)) } },
        { t in countBefore(t, unit: ["semaines", "semaine"], days: 7) },
        { t in countBefore(t, unit: ["jours", "jour"], days: 1) },
        { t in
            for (word, weekday) in weekdayWords {
                if let r = t.firstRange(of: "le \(word) avant") ?? t.firstRange(of: "le \(word) d'avant") {
                    return (r, .weekdayBefore(weekday))
                }
            }
            return nil
        },
    ]

    /// « 3 jours avant », « trois jours avant », « une semaine avant ».
    private static func countBefore(_ t: FoldedText, unit: [String], days: Int) -> (Range<String.Index>, Offset)? {
        for u in unit {
            guard let r = t.firstRange(of: " \(u) avant") else { continue }
            // Le nombre est le mot juste avant.
            let before = t.folded[t.folded.startIndex..<r.lowerBound]
            guard let space = before.lastIndex(of: " ") else {
                if let n = number(String(before)) { return (t.folded.startIndex..<r.upperBound, .daysBefore(n * days)) }
                continue
            }
            let word = String(before[before.index(after: space)...])
            if let n = number(word) {
                return (before.index(after: space)..<r.upperBound, .daysBefore(n * days))
            }
        }
        return nil
    }

    private static func number(_ word: String) -> Int? {
        Int(word) ?? numberWords[word]
    }
}

/// Un texte plié (minuscules, sans accents) qui garde le lien avec le texte d'origine,
/// pour chercher sans tenir compte des accents et rendre l'action telle qu'elle a été dictée.
struct FoldedText {
    let folded: String
    /// Pour chaque caractère plié, le caractère d'origine dont il vient.
    private let origin: [String.Index: String.Index]
    private let source: String
    private let sourceEnd: String.Index

    init(_ text: String) {
        var folded = ""
        var origin: [String.Index: String.Index] = [:]
        var index = text.startIndex
        while index < text.endIndex {
            let piece = TextNormalizer.fold(String(text[index]))
            for ch in piece {
                origin[folded.endIndex] = index
                folded.append(ch)
            }
            index = text.index(after: index)
        }
        self.init(folded: folded, origin: origin, source: text, sourceEnd: text.endIndex)
    }

    private init(folded: String, origin: [String.Index: String.Index], source: String, sourceEnd: String.Index) {
        self.folded = folded
        self.origin = origin
        self.source = source
        self.sourceEnd = sourceEnd
    }

    /// Toutes les occurrences de `needle` qui tombent sur des limites de mots
    /// (« la veille » ne se trouve pas dans « la veilleuse »).
    private func ranges(of needle: String) -> [Range<String.Index>] {
        guard let first = needle.first, let last = needle.last else { return [] }
        let isWord: (Character) -> Bool = { $0.isLetter || $0.isNumber }
        var found: [Range<String.Index>] = []
        var start = folded.startIndex
        while start < folded.endIndex, let r = folded[start...].firstRange(of: needle) {
            let before = r.lowerBound > folded.startIndex ? folded[folded.index(before: r.lowerBound)] : nil
            let after = r.upperBound < folded.endIndex ? folded[r.upperBound] : nil
            let leftOK = !isWord(first) || before.map { !isWord($0) } ?? true
            let rightOK = !isWord(last) || after.map { !isWord($0) } ?? true
            if leftOK && rightOK { found.append(r) }
            start = folded.index(after: r.lowerBound)
        }
        return found
    }

    func firstRange(of needle: String) -> Range<String.Index>? {
        ranges(of: needle).first
    }

    func lastRange(of needle: String) -> Range<String.Index>? {
        ranges(of: needle).last
    }

    func firstIndex(of ch: Character) -> String.Index? {
        folded.firstIndex(of: ch)
    }

    func isOnlyPunctuation(after index: String.Index) -> Bool {
        folded[index...].allSatisfy { !$0.isLetter && !$0.isNumber }
    }

    /// Le texte d'origine correspondant à une plage du texte plié.
    func original(_ range: Range<String.Index>) -> String {
        guard range.lowerBound < range.upperBound, let from = origin[range.lowerBound] else { return "" }
        let to = range.upperBound < folded.endIndex ? (origin[range.upperBound] ?? sourceEnd) : sourceEnd
        guard from < to else { return "" }
        return String(source[from..<to])
    }

    func prefix(upTo index: String.Index) -> FoldedText {
        FoldedText(original(folded.startIndex..<index))
    }

    func suffix(from index: String.Index) -> FoldedText {
        FoldedText(original(index..<folded.endIndex))
    }

    func removing(_ range: Range<String.Index>) -> FoldedText {
        let head = original(folded.startIndex..<range.lowerBound)
        let tail = original(range.upperBound..<folded.endIndex)
        return FoldedText(head + " " + tail)
    }
}

private extension String {
    func trimmingPunctuation() -> String {
        let junk: (Character) -> Bool = { $0.isWhitespace || $0 == "," || $0 == "." || $0 == "!" || $0 == ";" }
        guard let first = firstIndex(where: { !junk($0) }), let last = lastIndex(where: { !junk($0) }) else { return "" }
        let trimmed = String(self[first...last])
        // Espaces multiples laissés par le retrait du délai.
        return trimmed.split(separator: " ", omittingEmptySubsequences: true).joined(separator: " ")
    }

    /// « de ranger » → « ranger », « d'acheter » → « acheter », « à commander » → « commander ».
    func removingLeadingLink() -> String {
        var s = self
        for link in ["de ", "d'", "d’", "à ", "a "] where TextNormalizer.fold(s).hasPrefix(TextNormalizer.fold(link)) {
            s = String(s.dropFirst(link.count))
            break
        }
        return s.trimmingPunctuation()
    }

    /// « Ménage ou Femme de ménage » → [Ménage, Femme de ménage].
    func splitKeywords() -> [String] {
        var parts = [self.trimmingPunctuation()]
        for separator in [" ou ", " et "] {
            parts = parts.flatMap { $0.splitOn(separator) }
        }
        return parts.map { $0.trimmingPunctuation() }.filter { !$0.isEmpty }
    }

    func splitOn(_ separator: String) -> [String] {
        var result: [String] = []
        var rest = Substring(self)
        while let r = rest.firstRange(of: separator) {
            result.append(String(rest[..<r.lowerBound]))
            rest = rest[r.upperBound...]
        }
        result.append(String(rest))
        return result
    }
}
