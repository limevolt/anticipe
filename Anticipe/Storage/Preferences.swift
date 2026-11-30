import Foundation
import AnticipeEngine

/// Settings kept in this iPhone's local defaults. Nothing is synced or sent anywhere.
enum PreferenceKey {
    static let onboardingDone = "onboardingDone"
    static let partnerCalendarID = "partnerCalendarID"
    static let remotePrefixes = "remotePrefixes"
    static let dropOffBy = "mission.dropOffBy"
    static let pickUpBy = "mission.pickUpBy"
    static let usualDropOff = "mission.usualDropOff"
    static let usualPickUp = "mission.usualPickUp"
    static let commuteMinutes = "mission.commuteMinutes"
    static let undecidedDaysAhead = "reminders.undecidedDaysAhead"
    static let briefEnabled = "reminders.briefEnabled"
    static let briefTime = "reminders.briefTime"
    static let leaveWorkLevel = "reminders.leaveWorkLevel"
}

/// Builds the engine settings from the stored preferences. Times are stored as minutes since midnight;
/// a missing value falls back to the engine defaults.
enum Preferences {
    /// When and how insistently the shifts are reminded; missing values keep the engine defaults.
    static func reminderSettings(_ defaults: UserDefaults = .standard) -> ReminderSettings {
        var settings = ReminderSettings()
        if defaults.object(forKey: PreferenceKey.undecidedDaysAhead) != nil {
            settings.undecidedDaysAhead = defaults.integer(forKey: PreferenceKey.undecidedDaysAhead)
        }
        if defaults.object(forKey: PreferenceKey.briefEnabled) != nil {
            settings.briefEnabled = defaults.bool(forKey: PreferenceKey.briefEnabled)
        }
        if defaults.object(forKey: PreferenceKey.briefTime) != nil {
            settings.briefTime = TimeOfDay(minutes: defaults.integer(forKey: PreferenceKey.briefTime))
        }
        if let raw = defaults.string(forKey: PreferenceKey.leaveWorkLevel), let level = AlertLevel(rawValue: raw) {
            settings.leaveWorkLevel = level
        }
        return settings
    }

    static func scheduleSettings(_ defaults: UserDefaults = .standard) -> ScheduleSettings {
        let template = Mission.daycare()
        func time(_ key: String) -> TimeOfDay? {
            defaults.object(forKey: key) == nil ? nil : TimeOfDay(minutes: defaults.integer(forKey: key))
        }
        let mission = Mission.daycare(
            dropOffBy: time(PreferenceKey.dropOffBy) ?? template.dropOffBy,
            pickUpBy: time(PreferenceKey.pickUpBy) ?? template.pickUpBy,
            usualDropOff: time(PreferenceKey.usualDropOff),
            usualPickUp: time(PreferenceKey.usualPickUp),
            commuteMinutes: defaults.object(forKey: PreferenceKey.commuteMinutes) == nil
                ? template.commuteMinutes
                : defaults.integer(forKey: PreferenceKey.commuteMinutes)
        )
        let prefixes = (defaults.string(forKey: PreferenceKey.remotePrefixes) ?? "")
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        return ScheduleSettings(
            missions: [mission],
            partnerCalendar: defaults.string(forKey: PreferenceKey.partnerCalendarID),
            remotePrefixes: prefixes,
            legChoices: UserData.legChoices
        )
    }
}
