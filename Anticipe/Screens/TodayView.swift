import SwiftUI
import SwiftData
import AnticipeEngine

/// "Today" screen (mockup: Main), computed from the iPhone's calendar.
struct TodayView: View {
    let forecast: Forecast
    let today: LocalDate
    let model: AppModel
    @State private var showsSettings = false
    @Query private var completed: [CompletedTask]
    @Environment(\.modelContext) private var context
    /// Tasks put off with "Later": they go to the end of the list instead of disappearing.
    @State private var later: [String] = []

    private var agenda: DayAgenda? { forecast.days.first }
    private var done: Set<String> { Set(completed.map(\.taskID)) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.xxl) {
                HStack {
                    SectionLabel(text: DateText.long(today))
                    Spacer()
                    Button {
                        showsSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                            .foregroundStyle(Palette.textSecondary)
                            .frame(width: Metrics.minTarget, height: Metrics.minTarget)
                    }
                    .accessibilityLabel(String(localized: "Settings"))
                }
                if let agenda {
                    hero(agenda.plan)
                    whoDoesWhat(agenda.plan)
                    nowCard(agenda)
                    upcoming(agenda)
                }
                if !forecast.unsorted.isEmpty {
                    ListRow(
                        title: String(localized: "\(forecast.unsorted.count) to sort"),
                        detail: forecast.unsorted.prefix(2).map(\.title).joined(separator: ", "),
                        systemImage: "questionmark.circle"
                    )
                }
            }
            .padding(.horizontal, Spacing.xl)
            .padding(.vertical, Spacing.xxl)
        }
        .background(Palette.background)
        .sheet(isPresented: $showsSettings) {
            SettingsView(model: model)
        }
    }

    // MARK: - Sections

    @ViewBuilder
    private func hero(_ plan: DayPlan) -> some View {
        if let usual = plan.notes.compactMap(\.usualLeaveTime).min(),
           let latest = plan.notes.compactMap(\.leaveTime).min() {
            HeroTime(
                label: String(localized: "Leave work"),
                systemImage: "rectangle.portrait.and.arrow.right",
                time: usual.description,
                detail: String(localized: "At the latest \(latest.description)"),
                level: .urgent
            )
        } else if let leave = plan.notes.compactMap(\.leaveTime).min() {
            HeroTime(
                label: String(localized: "Leave work"),
                systemImage: "rectangle.portrait.and.arrow.right",
                time: leave.description,
                detail: plan.heroDetail,
                level: .alarm
            )
        } else if let first = plan.assignments.first {
            HeroTime(
                label: first.leg == .dropOff ? String(localized: "Drop-off") : String(localized: "Pick-up"),
                time: first.usual.description,
                detail: "\(first.missionName) · \(first.person.label)"
            )
        } else {
            HeroTime(
                label: String(localized: "Today"),
                time: String(localized: "Free"),
                detail: String(localized: "Nothing set by the schedule")
            )
        }
    }

    @ViewBuilder
    private func whoDoesWhat(_ plan: DayPlan) -> some View {
        if !plan.assignments.isEmpty || plan.isAloneEvening {
            HStack(alignment: .top, spacing: Spacing.m) {
                ForEach(plan.assignments, id: \.self) { a in
                    VStack(alignment: .leading, spacing: Spacing.s) {
                        SectionLabel(text: a.leg == .dropOff ? String(localized: "Drops off") : String(localized: "Picks up"))
                        PersonChip(person: a.person)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                if plan.isAloneEvening {
                    VStack(alignment: .leading, spacing: Spacing.s) {
                        SectionLabel(text: String(localized: "Evening"), systemImage: "moon")
                        PersonChip(person: .me, emphasized: true, text: String(localized: "You alone"))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    @ViewBuilder
    private func nowCard(_ agenda: DayAgenda) -> some View {
        let open = (forecast.overdue + agenda.tasks).filter { !done.contains($0.id) }
        let pending = open.filter { !later.contains($0.id) }
            + later.compactMap { id in open.first { $0.id == id } }
        if let task = pending.first {
            Card {
                HStack {
                    SectionLabel(text: String(localized: "Now"))
                    Spacer()
                    LevelBadge(level: task.level)
                }
                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    Text(task.action).font(.cardTitle).foregroundStyle(Palette.text)
                    Text(verbatim: "\(task.eventTitle) · \(DateText.short(task.eventDate))")
                        .font(.detail)
                        .foregroundStyle(Palette.textSecondary)
                }
                HStack(spacing: Spacing.s) {
                    PrimaryButton(title: String(localized: "Done"), systemImage: "checkmark") {
                        context.insert(CompletedTask(taskID: task.id))
                    }
                    SecondaryButton(title: String(localized: "Later")) {
                        later.removeAll { $0 == task.id }
                        later.append(task.id)
                    }
                }
                .padding(.top, Spacing.xs)
            }
        }
    }

    @ViewBuilder
    private func upcoming(_ agenda: DayAgenda) -> some View {
        let next = Array(forecast.days.dropFirst().prefix(3))
        if !next.isEmpty {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                SectionLabel(text: String(localized: "Next"))
                ForEach(next, id: \.plan.date) { day in
                    ListRow(
                        title: DateText.weekday(day.plan.date),
                        detail: day.tasks.first?.action,
                        trailing: day.plan.summary,
                        systemImage: "calendar"
                    )
                }
            }
        }
    }
}

// MARK: - Texts

private extension DayNote {
    var leaveTime: TimeOfDay? {
        if case let .leaveWork(at, _) = self { return at }
        return nil
    }

    var usualLeaveTime: TimeOfDay? {
        if case let .leaveWorkUsually(at) = self { return at }
        return nil
    }
}

private extension DayPlan {
    var heroDetail: String? {
        if let shift, shift.isNight, let start = shift.startTime {
            return String(localized: "\(Person.partner.label) leaves for a night shift at \(start.description)")
        }
        if let pick = assignments.first(where: { $0.leg == .pickUp && $0.person == .me }) {
            return String(localized: "\(pick.missionName) by \(pick.by.description)")
        }
        return nil
    }

    var summary: String? {
        if let mine = assignments.first(where: { $0.person == .me }) {
            return mine.leg == .dropOff
                ? String(localized: "You drop off at \(mine.usual.description)")
                : String(localized: "You pick up at \(mine.usual.description)")
        }
        if notes.contains(.youHaveTheChild) { return String(localized: "You have the little one") }
        if missingShift { return String(localized: "Unknown shift") }
        return nil
    }
}

enum DateText {
    private static let weekdays: [Weekday: String] = [
        .monday: String(localized: "Monday"), .tuesday: String(localized: "Tuesday"),
        .wednesday: String(localized: "Wednesday"), .thursday: String(localized: "Thursday"),
        .friday: String(localized: "Friday"), .saturday: String(localized: "Saturday"),
        .sunday: String(localized: "Sunday"),
    ]
    private static let months = [
        "", String(localized: "Jan."), String(localized: "Feb."), String(localized: "Mar."),
        String(localized: "Apr."), String(localized: "May"), String(localized: "Jun."),
        String(localized: "Jul."), String(localized: "Aug."), String(localized: "Sep."),
        String(localized: "Oct."), String(localized: "Nov."), String(localized: "Dec."),
    ]

    static func weekday(_ date: LocalDate) -> String { weekdays[date.weekday] ?? "" }

    static func long(_ date: LocalDate) -> String { "\(weekday(date)) \(date.day) \(months[date.month])" }

    static func short(_ date: LocalDate) -> String { weekday(date).lowercased() }
}
