/// The words the engine reads in calendar titles and dictated sentences, for one language.
///
/// The engine itself is language-agnostic: everything language-specific lives in a `Vocabulary`.
/// All entries are written in folded form (lowercase, no accents), see `TextNormalizer.fold`.
public struct Vocabulary: Sendable {
    /// Unit value in `delayUnits` meaning calendar months ("2 months before").
    public static let monthUnit = 30

    // MARK: Shifts

    /// Single-word titles for a recovery day.
    public var recoveryWords: [String]
    /// Single-word titles for a day off.
    public var dayOffWords: [String]
    /// Titles meaning "at work" ("Work"): the shift hours are then the event's own start and end.
    public var workWords: [String]
    /// Words that may stand between the two times of a shift ("8h to 18h").
    public var rangeWords: [String]
    /// Prefix that cancels a mission for the day: "<prefix> <mission name>".
    public var cancelPrefix: String

    // MARK: Dictated rules

    /// Phrases that introduce the trigger keywords.
    public var triggerMarkers: [String]
    /// Phrases that introduce the action.
    public var actionMarkers: [String]
    /// Phrases at the end of the sentence that raise the alert level.
    public var levelMarkers: [(phrase: String, level: AlertLevel)]
    /// Fixed delay phrases ("the day before").
    public var fixedDelays: [(phrase: String, offset: Offset)]
    /// Counted delays: "<number> <unit> <before>", with the unit length in days.
    public var delayUnits: [(word: String, days: Int)]
    /// The word that follows a counted delay ("before").
    public var beforeWord: String
    /// Weekday delays: each template contains `{day}` ("on the {day} before").
    public var weekdayDelayTemplates: [String]
    public var weekdayNames: [String: Weekday]
    public var numberWords: [String: Int]
    /// Separators between several trigger keywords (" or ").
    public var keywordSeparators: [String]
    /// Link words dropped at the start of an action ("to ").
    public var actionLinks: [String]

    // MARK: Defaults

    /// Name of the default daily mission.
    public var defaultMissionName: String
    /// Rules offered on first launch.
    public var defaultRules: [Rule]

    public init(
        recoveryWords: [String],
        dayOffWords: [String],
        workWords: [String] = [],
        rangeWords: [String] = [],
        cancelPrefix: String,
        triggerMarkers: [String],
        actionMarkers: [String],
        levelMarkers: [(phrase: String, level: AlertLevel)],
        fixedDelays: [(phrase: String, offset: Offset)],
        delayUnits: [(word: String, days: Int)],
        beforeWord: String,
        weekdayDelayTemplates: [String],
        weekdayNames: [String: Weekday],
        numberWords: [String: Int],
        keywordSeparators: [String],
        actionLinks: [String],
        defaultMissionName: String,
        defaultRules: [Rule]
    ) {
        self.recoveryWords = recoveryWords
        self.dayOffWords = dayOffWords
        self.workWords = workWords
        self.rangeWords = rangeWords
        self.cancelPrefix = cancelPrefix
        self.triggerMarkers = triggerMarkers
        self.actionMarkers = actionMarkers
        self.levelMarkers = levelMarkers
        self.fixedDelays = fixedDelays
        self.delayUnits = delayUnits
        self.beforeWord = beforeWord
        self.weekdayDelayTemplates = weekdayDelayTemplates
        self.weekdayNames = weekdayNames
        self.numberWords = numberWords
        self.keywordSeparators = keywordSeparators
        self.actionLinks = actionLinks
        self.defaultMissionName = defaultMissionName
        self.defaultRules = defaultRules
    }

    /// The beginning of a dictated rule in this language: "When I see <keywords>, remind me to ".
    public func sentenceStart(keywords: [String]) -> String {
        let trigger = triggerMarkers.first ?? ""
        let action = actionMarkers.first ?? ""
        let separator = keywordSeparators.first ?? ", "
        return "\(trigger.prefix(1).uppercased())\(trigger.dropFirst()) \(keywords.joined(separator: separator)), \(action) "
    }

    /// A whole rule as a sentence this vocabulary's parser reads back: trigger, action, level.
    /// The delay is left out: it is chosen next to the sentence.
    public func sentence(keywords: [String], action: String, level: AlertLevel) -> String {
        let vowels: Set<Character> = ["a", "e", "i", "o", "u", "y", "h", "é", "è", "à", "â", "ê", "î", "ô", "û"]
        let elided = actionLinks.first { $0.hasSuffix("'") }
        let plain = actionLinks.first { !$0.hasSuffix("'") } ?? ""
        let link = action.first.map { vowels.contains(Character($0.lowercased())) } == true ? (elided ?? plain) : plain
        let marker = level == .normal ? nil : levelMarkers.first { $0.level == level }?.phrase
        return sentenceStart(keywords: keywords) + link + action + (marker.map { ", \($0)" } ?? "") + "."
    }
}
