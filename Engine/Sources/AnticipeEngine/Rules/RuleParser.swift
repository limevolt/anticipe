/// What the parser understood from a dictated sentence. Fields it did not recognize stay empty,
/// so the app can open the form pre-filled.
public struct RuleDraft: Hashable, Sendable {
    public var keywords: [String]
    public var action: String?
    public var offset: Offset?
    public var level: AlertLevel

    /// Everything was understood: the app can show the "rule understood" card.
    public var isComplete: Bool {
        !keywords.isEmpty && !(action ?? "").isEmpty && offset != nil
    }

    public func rule(id: String) -> Rule? {
        guard isComplete, let action, let offset else { return nil }
        return Rule(id: id, keywords: keywords, steps: [RuleStep(action, offset)], level: level)
    }
}

/// Splits a dictated sentence into a rule: trigger keywords, action, delay and level,
/// using the words of a `Vocabulary`.
public enum RuleParser {
    public static func parse(_ sentence: String, vocabulary v: Vocabulary = .french) -> RuleDraft {
        var text = FoldedText(sentence)
        var draft = RuleDraft(keywords: [], action: nil, offset: nil, level: .normal)

        // 1. Level, at the end of the sentence.
        for (marker, level) in v.levelMarkers {
            if let range = text.lastRange(of: marker), text.isOnlyPunctuation(after: range.upperBound) {
                draft.level = level
                text = text.prefix(upTo: range.lowerBound)
                break
            }
        }

        // 2. Trigger: after the trigger marker, up to the comma or the action marker.
        guard let trigger = v.triggerMarkers.lazy.compactMap({ text.firstRange(of: $0) }).first else {
            return draft
        }
        var rest = text.suffix(from: trigger.upperBound)
        let actionStart = v.actionMarkers.lazy.compactMap { rest.firstRange(of: $0) }.first
        let triggerEnd = [rest.firstIndex(of: ","), actionStart?.lowerBound].compactMap { $0 }.min()
            ?? rest.folded.endIndex
        draft.keywords = rest.original(rest.folded.startIndex..<triggerEnd)
            .splitKeywords(on: v.keywordSeparators)
        guard let actionStart else { return draft }
        rest = rest.suffix(from: actionStart.upperBound)

        // 3. Delay, wherever it is in the rest; what remains is the action.
        if let (range, offset) = delay(in: rest, vocabulary: v) {
            draft.offset = offset
            rest = rest.removing(range)
        }
        let action = rest.original(rest.folded.startIndex..<rest.folded.endIndex)
            .trimmingPunctuation()
            .removingLeadingLink(v.actionLinks)
        draft.action = action.isEmpty ? nil : action
        return draft
    }

    // MARK: - Delays

    private static func delay(in t: FoldedText, vocabulary v: Vocabulary) -> (Range<String.Index>, Offset)? {
        for (phrase, offset) in v.fixedDelays {
            if let r = t.firstRange(of: phrase) { return (r, offset) }
        }
        for (unit, days) in v.delayUnits {
            if let found = countBefore(t, unit: unit, days: days, vocabulary: v) { return found }
        }
        for (name, weekday) in v.weekdayNames {
            for template in v.weekdayDelayTemplates {
                let phrase = template.replacingDay(with: name)
                if let r = t.firstRange(of: phrase) { return (r, .weekdayBefore(weekday)) }
            }
        }
        return nil
    }

    /// "<number> <unit> <before>", the number written in digits or in words.
    private static func countBefore(
        _ t: FoldedText, unit: String, days: Int, vocabulary v: Vocabulary
    ) -> (Range<String.Index>, Offset)? {
        guard let r = t.firstRange(of: " \(unit) \(v.beforeWord)") else { return nil }
        // The number is the word right before.
        let before = t.folded[t.folded.startIndex..<r.lowerBound]
        guard let space = before.lastIndex(of: " ") else {
            if let n = number(String(before), v) { return (t.folded.startIndex..<r.upperBound, offset(n, days)) }
            return nil
        }
        let word = String(before[before.index(after: space)...])
        guard let n = number(word, v) else { return nil }
        // A compound number ("twenty-one" written in several words) is not understood:
        // better leave the delay empty than keep only its last word.
        let previous = before[..<space].split(separator: " ").last.map(String.init) ?? ""
        let links = v.keywordSeparators.map { $0.trimmingPunctuation() }
        if number(previous, v) != nil || links.contains(previous) { return nil }
        return (before.index(after: space)..<r.upperBound, offset(n, days))
    }

    /// A unit worth `Vocabulary.monthUnit` days means calendar months, not a day count.
    private static func offset(_ n: Int, _ days: Int) -> Offset {
        days == Vocabulary.monthUnit ? .monthsBefore(n) : .daysBefore(n * days)
    }

    private static func number(_ word: String, _ v: Vocabulary) -> Int? {
        Int(word) ?? v.numberWords[word]
    }
}

/// Folded text (lowercase, no accents) that keeps track of the original text,
/// to search regardless of accents and return the action exactly as dictated.
struct FoldedText {
    let folded: String
    /// For each folded character, the original character it comes from.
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

    /// All occurrences of `needle` that fall on word boundaries
    /// (a phrase is not found inside a longer word).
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

    /// The original text matching a range of the folded text.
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
        // Collapse the double spaces left by removing the delay.
        return trimmed.split(separator: " ", omittingEmptySubsequences: true).joined(separator: " ")
    }

    /// Drops a leading link word from the action.
    func removingLeadingLink(_ links: [String]) -> String {
        var s = self
        for link in links where TextNormalizer.fold(s).hasPrefix(TextNormalizer.fold(link)) {
            s = String(s.dropFirst(link.count))
            break
        }
        return s.trimmingPunctuation()
    }

    /// Splits several trigger keywords on the vocabulary's separator words, ignoring case.
    func splitKeywords(on separators: [String]) -> [String] {
        let separatorWords = Set(separators.map { TextNormalizer.fold($0.trimmingPunctuation()) })
        var parts: [String] = []
        var current: [Substring] = []
        for token in self.trimmingPunctuation().split(separator: " ", omittingEmptySubsequences: true) {
            if separatorWords.contains(TextNormalizer.fold(String(token))) {
                parts.append(current.joined(separator: " "))
                current = []
            } else {
                current.append(token)
            }
        }
        parts.append(current.joined(separator: " "))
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

    /// Fills the `{day}` placeholder of a weekday delay template.
    func replacingDay(with day: String) -> String {
        splitOn("{day}").joined(separator: day)
    }
}
