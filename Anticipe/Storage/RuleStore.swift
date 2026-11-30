import Foundation
import AnticipeEngine

/// The user's own rules, the shipped rules they turned off, the events they sorted as
/// "nothing to prepare", and the calendars they watch. Kept in this iPhone's local defaults only.
enum UserData {
    private static var defaults: UserDefaults { .standard }
    private static let rulesKey = "userRules"
    private static let disabledKey = "disabledRuleIDs"
    private static let ignoredKey = "ignoredEventIDs"
    private static let watchedKey = "watchedCalendarIDs"
    private static let partnerNameKey = "partnerName"

    // MARK: Rules

    static var userRules: [Rule] {
        get {
            guard let data = defaults.data(forKey: rulesKey) else { return [] }
            return (try? JSONDecoder().decode([Rule].self, from: data)) ?? []
        }
        set {
            defaults.set(try? JSONEncoder().encode(newValue), forKey: rulesKey)
        }
    }

    static var disabledRuleIDs: Set<String> {
        get { Set(defaults.stringArray(forKey: disabledKey) ?? []) }
        set { defaults.set(Array(newValue), forKey: disabledKey) }
    }

    /// Shipped rules (minus those turned off) followed by the user's own.
    static func rules(vocabulary: Vocabulary) -> [Rule] {
        let disabled = disabledRuleIDs
        let shipped = vocabulary.defaultRules.map { rule -> Rule in
            var rule = rule
            if disabled.contains(rule.id) { rule.isEnabled = false }
            return rule
        }
        return shipped + userRules
    }

    static func save(_ rule: Rule) {
        var rules = userRules
        if let index = rules.firstIndex(where: { $0.id == rule.id }) {
            rules[index] = rule
        } else {
            rules.append(rule)
        }
        userRules = rules
    }

    static func delete(ruleID: String) {
        userRules.removeAll { $0.id == ruleID }
    }

    static func setEnabled(_ enabled: Bool, ruleID: String) {
        if let index = userRules.firstIndex(where: { $0.id == ruleID }) {
            var rules = userRules
            rules[index].isEnabled = enabled
            userRules = rules
        } else if enabled {
            disabledRuleIDs.remove(ruleID)
        } else {
            disabledRuleIDs.insert(ruleID)
        }
    }

    // MARK: Sorting

    static var ignoredEventIDs: Set<String> {
        get { Set(defaults.stringArray(forKey: ignoredKey) ?? []) }
        set { defaults.set(Array(newValue), forKey: ignoredKey) }
    }

    // MARK: Shift table and choices made for a day

    private static let legChoicesKey = "legChoices"
    private static let overridesKey = "assignmentOverrides"

    /// The shift table cells set by hand, stored as "night.dropOff" → "toDecide".
    static var legChoices: [LegRule: LegChoice] {
        get {
            let raw = defaults.dictionary(forKey: legChoicesKey) as? [String: String] ?? [:]
            var choices: [LegRule: LegChoice] = [:]
            for (key, value) in raw {
                let parts = key.split(separator: ".", maxSplits: 2).map(String.init)
                guard parts.count >= 2, let day = DayKind(rawValue: parts[0]), let leg = Leg(rawValue: parts[1]),
                      let choice = LegChoice(rawValue: value) else { continue }
                choices[LegRule(day, leg, hours: parts.count == 3 ? parts[2] : nil)] = choice
            }
            return choices
        }
        set {
            var raw: [String: String] = [:]
            // An explicit Automatic on exact hours is kept: it overrides the general row.
            for (rule, choice) in newValue where choice != .automatic || rule.hours != nil {
                let hours = rule.hours.map { ".\($0)" } ?? ""
                raw["\(rule.day.rawValue).\(rule.leg.rawValue)\(hours)"] = choice.rawValue
            }
            defaults.set(raw, forKey: legChoicesKey)
        }
    }

    /// Work shifts seen in the calendar ("10-18", "18-8"), so their rows stay in the table.
    static var knownShifts: [Shift] {
        get {
            guard let data = defaults.data(forKey: "knownShifts") else { return [] }
            return (try? JSONDecoder().decode([Shift].self, from: data)) ?? []
        }
        set {
            defaults.set(try? JSONEncoder().encode(newValue), forKey: "knownShifts")
        }
    }

    /// Who does a leg on a given day, decided by hand ("this Tuesday, I drop off").
    static var overrides: [AssignmentOverride] {
        get {
            guard let data = defaults.data(forKey: overridesKey) else { return [] }
            return (try? JSONDecoder().decode([AssignmentOverride].self, from: data)) ?? []
        }
        set {
            defaults.set(try? JSONEncoder().encode(newValue), forKey: overridesKey)
        }
    }

    // MARK: Calendars and people

    /// Calendars to read. Empty means all of them (builds made before this setting existed).
    static var watchedCalendarIDs: Set<String> {
        get { Set(defaults.stringArray(forKey: watchedKey) ?? []) }
        set { defaults.set(Array(newValue), forKey: watchedKey) }
    }

    /// First name of the person whose shifts are read. Empty: a neutral word is shown.
    static var partnerName: String {
        get { defaults.string(forKey: partnerNameKey) ?? "" }
        set { defaults.set(newValue, forKey: partnerNameKey) }
    }
}
