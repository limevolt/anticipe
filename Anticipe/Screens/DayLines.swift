import SwiftUI
import AnticipeEngine

/// One line of a day: an event from the calendar, something worked out from the shifts, or a task.
/// Every deduction carries its cause, every task the event it serves.
struct DayLine: Identifiable {
    enum Kind { case event, deduced, task, evening }

    let id: String
    let time: TimeOfDay?
    let title: String
    let detail: String?
    let kind: Kind
    var level: AlertLevel = .normal
    var person: Person?
    var eventID: String?
    var taskID: String?
    /// A drop-off or pick-up the user can settle or change for this day.
    var decision: LegDecision?

    /// The time, or a word when there is none: all-day events, tasks of the day.
    var timeText: String {
        if let time { return time.description }
        return kind == .task ? String(localized: "To do") : String(localized: "All day")
    }

    var systemImage: String {
        switch kind {
        case .event: "calendar"
        case .deduced: "link"
        case .task: "checkmark.circle"
        case .evening: "moon"
        }
    }
}

/// One leg of one day, to decide or change by hand.
struct LegDecision: Identifiable, Hashable {
    let missionID: String
    let leg: Leg
    let date: LocalDate
    let isUndecided: Bool
    var id: String { "\(missionID)-\(leg.rawValue)-\(date)" }

    var question: String {
        leg == .dropOff
            ? String(localized: "Who drops off the little one?")
            : String(localized: "Who picks up the little one?")
    }
}

extension AppModel {
    /// Everything that happens on a day, in time order (all-day lines first).
    func lines(on date: LocalDate, agenda: DayAgenda?) -> [DayLine] {
        var lines: [DayLine] = []
        let shiftCause = agenda?.plan.shift.map { ShiftText.sentence($0) }

        for event in events(on: date) {
            let isShift = agenda?.plan.consumedEventIDs.contains(event.id) ?? false
            lines.append(DayLine(
                id: "event-\(event.id)",
                time: event.start == date ? event.startTime : nil,
                title: event.title,
                detail: isShift ? shiftCause : reader.calendarTitle(event.calendar),
                kind: .event,
                eventID: event.id
            ))
        }

        if let plan = agenda?.plan {
            for a in plan.assignments {
                let title = switch (a.person, a.leg) {
                case (.me, .dropOff): String(localized: "You drop off the little one")
                case (.me, .pickUp): String(localized: "You pick up the little one")
                case (.partner, .dropOff): String(localized: "\(a.person.label) drops off the little one")
                case (.partner, .pickUp): String(localized: "\(a.person.label) picks up the little one")
                }
                lines.append(DayLine(
                    id: "assignment-\(a.missionID)-\(a.leg.rawValue)",
                    time: a.usual,
                    title: title,
                    detail: shiftCause ?? a.missionName,
                    kind: .deduced,
                    person: a.person,
                    decision: LegDecision(missionID: a.missionID, leg: a.leg, date: date, isUndecided: false)
                ))
            }
            for u in plan.undecided {
                lines.append(DayLine(
                    id: "undecided-\(u.missionID)-\(u.leg.rawValue)",
                    time: u.usual,
                    title: u.leg == .dropOff
                        ? String(localized: "Who drops off the little one?")
                        : String(localized: "Who picks up the little one?"),
                    detail: String(localized: "To decide with \(Person.partner.label). Tap to choose."),
                    kind: .deduced,
                    level: .urgent,
                    decision: LegDecision(missionID: u.missionID, leg: u.leg, date: date, isUndecided: true)
                ))
            }
            for (index, note) in plan.notes.enumerated() {
                if let line = NoteText.line(note, cause: shiftCause, id: "note-\(index)") { lines.append(line) }
            }
            for mission in plan.cancelledMissions {
                lines.append(DayLine(
                    id: "cancelled-\(mission)",
                    time: nil,
                    title: String(localized: "No daycare today"),
                    detail: String(localized: "Nobody drops off or picks up. Who looks after the little one?"),
                    kind: .deduced
                ))
            }
            if plan.missingShift, !plan.bothLegsKnown {
                lines.append(DayLine(
                    id: "missing-shift",
                    time: nil,
                    title: String(localized: "Unknown shift"),
                    detail: String(localized: "No shift found that day: who drops off and picks up is not known."),
                    kind: .deduced
                ))
            }
        }

        for task in agenda?.tasks ?? [] {
            lines.append(DayLine(
                id: "task-\(task.id)",
                time: nil,
                title: task.action,
                detail: String(localized: "For: \(task.eventTitle) · \(DateText.compact(task.eventDate))"),
                kind: .task,
                level: task.level,
                eventID: task.eventID,
                taskID: task.id
            ))
        }

        return lines.sorted { a, b in
            switch (a.time, b.time) {
            case (nil, nil): false
            case (nil, _): true
            case (_, nil): false
            case let (x?, y?): x < y
            }
        }
    }

    /// One sentence on top of a day, read aloud in a few seconds.
    func summary(of agenda: DayAgenda?, openTasks: Int) -> String {
        var parts: [String] = []
        if let shift = agenda?.plan.shift {
            parts.append(ShiftText.headline(shift))
        }
        if let plan = agenda?.plan, plan.isAloneEvening {
            parts.append(String(localized: "You are alone with the little one tonight."))
        }
        if let plan = agenda?.plan, plan.missingShift, !plan.bothLegsKnown {
            parts.append(String(localized: "No shift found: who does the daycare is not known."))
        }
        if let plan = agenda?.plan, !plan.undecided.isEmpty {
            parts.append(String(localized: "Who does the daycare is still to decide."))
        }
        if let plan = agenda?.plan, !plan.cancelledMissions.isEmpty {
            parts.append(String(localized: "No daycare today."))
        }
        let eventCount = agenda.map { events(on: $0.plan.date).count } ?? 0
        switch openTasks {
        case 0 where parts.isEmpty && eventCount == 0:
            parts.append(String(localized: "Nothing planned today. Nothing to prepare."))
        case 0:
            parts.append(String(localized: "Nothing to prepare today."))
        case 1: parts.append(String(localized: "1 thing to do."))
        default: parts.append(String(localized: "\(openTasks) things to do."))
        }
        return parts.joined(separator: " ")
    }
}

/// Words for a shift: "Léa works nights (18:00-8:00)".
enum ShiftText {
    static func sentence(_ shift: Shift) -> String {
        let name = Person.partner.label
        let place = shift.isRemote ? String(localized: " (far away)") : ""
        switch shift.kind {
        case let .work(start, end) where shift.isNight:
            return String(localized: "\(name) works nights, \(start.description) to \(end.description)\(place)")
        case let .work(start, end):
            return String(localized: "\(name) works \(start.description) to \(end.description)\(place)")
        case .recovery:
            return String(localized: "\(name) is recovering after a night")
        case .dayOff:
            return String(localized: "\(name) is off")
        }
    }

    static func headline(_ shift: Shift) -> String {
        let name = Person.partner.label
        switch shift.kind {
        case .work where shift.isNight: return String(localized: "\(name) works nights tonight.")
        case let .work(start, end): return String(localized: "\(name) works \(start.description) to \(end.description).")
        case .recovery: return String(localized: "\(name) is recovering today.")
        case .dayOff: return String(localized: "\(name) is off today.")
        }
    }
}

/// Lines for what a day changes for you (leave work, alone in the evening…).
enum NoteText {
    static func line(_ note: DayNote, cause: String?, id: String) -> DayLine? {
        switch note {
        case let .leaveWork(at, reason):
            let why = reason == .partnerLeavesRemote
                ? String(localized: "\(Person.partner.label) leaves early for a shift far away")
                : String(localized: "To pick up the little one in time")
            return DayLine(id: id, time: at, title: String(localized: "You leave work"), detail: why,
                           kind: .deduced, level: .alarm, person: .me)
        case let .leaveWorkUsually(at):
            return DayLine(id: id, time: at, title: String(localized: "You leave work"),
                           detail: String(localized: "For the usual pick-up time"), kind: .deduced, person: .me)
        case let .arriveLate(after):
            return DayLine(id: id, time: after, title: String(localized: "You arrive later at work"),
                           detail: String(localized: "After dropping off the little one"), kind: .deduced, person: .me)
        case let .beHome(by):
            return DayLine(id: id, time: by, title: String(localized: "Be home"),
                           detail: cause, kind: .deduced, person: .me)
        case let .aloneEvening(from):
            return DayLine(id: id, time: from, title: String(localized: "You are alone with the little one"),
                           detail: cause, kind: .evening, person: .me)
        case .youHaveTheChild:
            return DayLine(id: id, time: nil, title: String(localized: "You have the little one all day"),
                           detail: cause, kind: .deduced, person: .me)
        }
    }
}

/// One timeline row, full width so the text can breathe: a small line with the time and symbol,
/// then the title, its cause or event, and the level badge under the text.
struct DayLineRow: View {
    let line: DayLine
    var done = false
    /// Off when the line above already says it ("All day" once for all the all-day events).
    var showsTime = true

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            if showsTime {
                Label {
                    Text(line.timeText).monospacedDigit()
                } icon: {
                    Image(systemName: done ? "checkmark.circle.fill" : line.systemImage)
                }
                .font(.label)
                .foregroundStyle(Palette.textSecondary)
            }
            Text(line.title)
                .font(.text)
                .foregroundStyle(done ? Palette.textSecondary : Palette.text)
                .strikethrough(done)
                .fixedSize(horizontal: false, vertical: true)
            if let detail = line.detail {
                Text(detail)
                    .font(.detail)
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if line.level != .normal {
                LevelBadge(level: line.level).padding(.top, Spacing.xxs)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, Spacing.m)
        .overlay(alignment: .bottom) { Rectangle().fill(Palette.separator).frame(height: 1) }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        // The time stays read aloud even when the label above already shows it.
        .accessibilityValue(showsTime ? "" : line.timeText)
    }
}

/// Taps on a day line: open its event, or settle who does a leg that day.
struct DayLineActions: ViewModifier {
    let model: AppModel
    @Binding var openEvent: CalendarEvent?
    @Binding var deciding: LegDecision?

    func body(content: Content) -> some View {
        content.confirmationDialog(
            deciding?.question ?? "",
            isPresented: Binding(get: { deciding != nil }, set: { if !$0 { deciding = nil } }),
            titleVisibility: .visible,
            presenting: deciding
        ) { decision in
            Button(String(localized: "Me")) { model.decide(decision.leg, mission: decision.missionID, on: decision.date, person: .me) }
            Button(Person.partner.label) { model.decide(decision.leg, mission: decision.missionID, on: decision.date, person: .partner) }
            if !decision.isUndecided {
                Button(String(localized: "As in the shift table")) {
                    model.decide(decision.leg, mission: decision.missionID, on: decision.date, person: nil)
                }
            }
            Button(String(localized: "Cancel"), role: .cancel) {}
        }
    }
}

extension DayLine {
    /// Whether tapping the line does something.
    var isActionable: Bool { eventID != nil || decision != nil }
}

/// A list of day lines where tapping opens the event or settles a leg. Shared by Today,
/// Upcoming and the event detail, so every timeline behaves the same.
struct ActionableDayLines: View {
    let model: AppModel
    let lines: [DayLine]
    let done: Set<String>
    @Binding var openEvent: CalendarEvent?
    @Binding var deciding: LegDecision?

    var body: some View {
        ForEach(Array(lines.enumerated()), id: \.element.id) { index, line in
            let row = DayLineRow(
                line: line,
                done: line.taskID.map(done.contains) ?? false,
                showsTime: index == 0 || lines[index - 1].timeText != line.timeText
            )
            if line.isActionable {
                Button {
                    if let decision = line.decision {
                        deciding = decision
                    } else if let id = line.eventID {
                        openEvent = model.event(id: id)
                    }
                } label: {
                    row
                }
                .buttonStyle(.plain)
            } else {
                row
            }
        }
    }
}

extension DayPlan {
    /// Someone is known for both the drop-off and the pick-up (by the table or by hand).
    var bothLegsKnown: Bool {
        Set(assignments.map(\.leg)).count == 2
    }
}
