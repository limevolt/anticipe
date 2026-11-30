import Foundation
import UserNotifications
import AnticipeEngine

/// The words of each notification. The title always names what it is about; a tap opens the event.
extension AppModel {
    /// `nil` when there is nothing worth saying (an empty evening recap).
    func notificationContent(for reminder: Reminder, done: Set<String>) -> UNMutableNotificationContent? {
        let content = UNMutableNotificationContent()
        content.sound = .default
        content.threadIdentifier = reminder.thread
        content.interruptionLevel = reminder.level == .normal ? .active : .timeSensitive
        content.targetContentIdentifier = reminder.eventID
        var info: [String: String] = ["day": reminder.day.description]
        if let id = reminder.taskID { info["taskID"] = id }
        if let id = reminder.eventID { info["eventID"] = id }
        content.userInfo = info

        switch reminder.kind {
        case let .task(task, attempt, daysLeft):
            content.categoryIdentifier = task.level == .normal ? NotificationCategory.task : NotificationCategory.urgentTask
            content.title = "\(task.eventTitle) · \(DateText.compact(task.eventDate))"
            var body = "\(task.action). \(ReminderText.remaining(daysLeft))"
            if attempt > 1 { body += " \(String(localized: "Reminder \(attempt).", comment: "Ordinal: 2nd reminder"))" }
            content.body = body

        case let .brief(agenda):
            guard let brief = briefText(agenda, done: done) else { return nil }
            content.categoryIdentifier = NotificationCategory.brief
            content.title = brief.title
            content.body = brief.body

        case let .undecided(date, legs, daysLeft):
            content.categoryIdentifier = NotificationCategory.day
            // A tap asks who does the first leg still open that day.
            info["missionID"] = legs[0].missionID
            info["leg"] = legs[0].leg.rawValue
            content.userInfo = info
            let day = DateText.relative(date, today: reminder.fire.date)
            content.title = legs.count > 1
                ? String(localized: "\(day): who does the daycare?")
                : legs[0].leg == .dropOff
                    ? String(localized: "\(day): who drops off the little one?")
                    : String(localized: "\(day): who picks up the little one?")
            content.body = String(localized: "To decide with \(Person.partner.label), in \(daysLeft) days. Tap to choose.")

        case let .leaveWork(date, at, reason):
            content.categoryIdentifier = NotificationCategory.day
            let minutes = Moment(date, at).minuteNumber - reminder.fire.minuteNumber
            content.title = minutes > 0
                ? String(localized: "Leave work in \(minutes) min: \(at.description)")
                : String(localized: "Leave work now (\(at.description))")
            content.body = switch reason {
            case .pickUp: String(localized: "To pick up the little one in time")
            case .partnerLeavesRemote: String(localized: "\(Person.partner.label) leaves early for a shift far away")
            case nil: String(localized: "For the usual pick-up time")
            }

        case let .leg(_, assignment):
            content.categoryIdentifier = NotificationCategory.day
            content.title = assignment.leg == .dropOff
                ? String(localized: "You drop off the little one")
                : String(localized: "You pick up the little one")
            content.body = String(localized: "Around \(assignment.usual.description), before \(assignment.by.description).")
        }
        return content
    }

    /// "Tomorrow: Léa works nights" / "You drop off at 8:30 · alone in the evening · To do: …".
    private func briefText(_ agenda: DayAgenda, done: Set<String>) -> (title: String, body: String)? {
        let plan = agenda.plan
        let date = plan.date
        var lines: [String] = []

        var legs: [String] = []
        for a in plan.assignments.sorted(by: { $0.usual < $1.usual }) {
            let text = switch (a.person, a.leg) {
            case (.me, .dropOff): String(localized: "You drop off the little one at \(a.usual.description)")
            case (.me, .pickUp): String(localized: "You pick up the little one at \(a.usual.description)")
            case (.partner, .dropOff): String(localized: "\(Person.partner.label) drops off")
            case (.partner, .pickUp): String(localized: "\(Person.partner.label) picks up")
            }
            legs.append(text)
        }
        for u in plan.undecided {
            legs.append(u.leg == .dropOff
                ? String(localized: "Who drops off? To decide")
                : String(localized: "Who picks up? To decide"))
        }
        if !plan.cancelledMissions.isEmpty { legs.append(String(localized: "No daycare")) }
        if !legs.isEmpty { lines.append(legs.joined(separator: " · ")) }

        var notes: [String] = []
        for note in plan.notes {
            switch note {
            case let .leaveWork(at, _), let .leaveWorkUsually(at):
                notes.append(String(localized: "Leave work at \(at.description)"))
            case .aloneEvening:
                notes.append(String(localized: "Alone with the little one in the evening"))
            case .youHaveTheChild:
                notes.append(String(localized: "You have the little one all day"))
            case .arriveLate, .beHome:
                break
            }
        }
        if !notes.isEmpty { lines.append(notes.joined(separator: " · ")) }

        let tasks = agenda.tasks.filter { !done.contains($0.id) }.map(\.action)
        if !tasks.isEmpty { lines.append(String(localized: "To do: \(tasks.joined(separator: ", "))")) }

        let events = events(on: date).filter { !plan.consumedEventIDs.contains($0.id) }
        if !events.isEmpty {
            let shown = events.prefix(3).map { e in e.startTime.map { "\($0.description) \(e.title)" } ?? e.title }
            lines.append(shown.joined(separator: " · "))
        }

        guard plan.shift != nil || !lines.isEmpty else { return nil }
        let headline = plan.shift.map { ShiftText.sentence($0) }
            ?? (lines.isEmpty ? String(localized: "nothing planned") : String(localized: "your day"))
        let title = String(localized: "Tomorrow: \(headline)")
        let body = lines.isEmpty ? String(localized: "Nothing to prepare.") : lines.joined(separator: "\n")
        return (title: title, body: body)
    }
}

enum ReminderText {
    /// "It's today.", "It's tomorrow.", "3 days left.", "3 weeks left."
    static func remaining(_ days: Int) -> String {
        switch days {
        case ..<1: String(localized: "It's today.")
        case 1: String(localized: "It's tomorrow.")
        case let n where n >= 14 && n % 7 == 0: String(localized: "\(n / 7) weeks left.")
        default: String(localized: "\(days) days left.")
        }
    }
}
