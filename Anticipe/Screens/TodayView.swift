import SwiftUI
import AnticipeEngine

/// Écran « Aujourd'hui » (maquette : Main). Première version, sur une semaine de démonstration
/// fictive, en attendant la lecture du Calendrier.
struct TodayView: View {
    let forecast: Forecast
    let today: LocalDate
    @State private var done: Set<String> = []

    private var agenda: DayAgenda? { forecast.days.first }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.xxl) {
                SectionLabel(text: DateText.long(today))
                if let agenda {
                    hero(agenda.plan)
                    whoDoesWhat(agenda.plan)
                    nowCard(agenda)
                    upcoming(agenda)
                }
                if !forecast.unsorted.isEmpty {
                    ListRow(
                        title: "\(forecast.unsorted.count) à trier",
                        detail: forecast.unsorted.prefix(2).map(\.title).joined(separator: ", "),
                        systemImage: "questionmark.circle"
                    )
                }
            }
            .padding(.horizontal, Spacing.xl)
            .padding(.vertical, Spacing.xxl)
        }
        .background(Palette.background)
    }

    // MARK: - Sections

    @ViewBuilder
    private func hero(_ plan: DayPlan) -> some View {
        if let leave = plan.notes.compactMap(\.leaveTime).min() {
            HeroTime(
                label: "Départ du boulot",
                systemImage: "rectangle.portrait.and.arrow.right",
                time: leave.description,
                detail: plan.heroDetail,
                level: .alarm
            )
        } else if let first = plan.assignments.first {
            HeroTime(
                label: first.leg == .dropOff ? "Dépôt" : "Récupération",
                time: first.by.description,
                detail: "\(first.missionName) · \(first.person.label)"
            )
        } else {
            HeroTime(label: "Aujourd'hui", time: "Libre", detail: "Rien d'imposé par les horaires")
        }
    }

    @ViewBuilder
    private func whoDoesWhat(_ plan: DayPlan) -> some View {
        if !plan.assignments.isEmpty || plan.isAloneEvening {
            HStack(alignment: .top, spacing: Spacing.m) {
                ForEach(plan.assignments, id: \.self) { a in
                    VStack(alignment: .leading, spacing: Spacing.s) {
                        SectionLabel(text: a.leg == .dropOff ? "Dépose" : "Récup")
                        PersonChip(person: a.person)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                if plan.isAloneEvening {
                    VStack(alignment: .leading, spacing: Spacing.s) {
                        SectionLabel(text: "Soir", systemImage: "moon")
                        PersonChip(person: .me, emphasized: true, text: "Toi seul")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    @ViewBuilder
    private func nowCard(_ agenda: DayAgenda) -> some View {
        let pending = (forecast.overdue + agenda.tasks).filter { !done.contains($0.id) }
        if let task = pending.first {
            Card {
                HStack {
                    SectionLabel(text: "Maintenant")
                    Spacer()
                    LevelBadge(level: task.level)
                }
                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    Text(task.action).font(.cardTitle).foregroundStyle(Palette.text)
                    Text("\(task.eventTitle) · \(DateText.short(task.eventDate))")
                        .font(.detail)
                        .foregroundStyle(Palette.textSecondary)
                }
                HStack(spacing: Spacing.s) {
                    PrimaryButton(title: "Fait", systemImage: "checkmark") { done.insert(task.id) }
                    SecondaryButton(title: "Plus tard") { done.insert(task.id) }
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
                SectionLabel(text: "Ensuite")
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

// MARK: - Textes

private extension DayNote {
    var leaveTime: TimeOfDay? {
        if case let .leaveWork(at, _) = self { return at }
        return nil
    }
}

private extension DayPlan {
    var heroDetail: String? {
        if let shift, shift.isNight, let start = shift.startTime { return "\(Person.partner.label) part de nuit à \(start)" }
        if let pick = assignments.first(where: { $0.leg == .pickUp && $0.person == .me }) {
            return "\(pick.missionName) avant \(pick.by)"
        }
        return nil
    }

    var summary: String? {
        if let mine = assignments.first(where: { $0.person == .me }) {
            return mine.leg == .dropOff ? "Tu déposes \(mine.by)" : "Tu récupères \(mine.by)"
        }
        if notes.contains(.youHaveTheChild) { return "Tu as le petit" }
        if missingShift { return "Poste inconnu" }
        return nil
    }
}

enum DateText {
    private static let weekdays = ["", "Lundi", "Mardi", "Mercredi", "Jeudi", "Vendredi", "Samedi", "Dimanche"]
    private static let months = ["", "janv.", "févr.", "mars", "avr.", "mai", "juin", "juil.", "août", "sept.", "oct.", "nov.", "déc."]

    static func weekday(_ date: LocalDate) -> String { weekdays[date.weekday.rawValue] }

    static func long(_ date: LocalDate) -> String { "\(weekday(date)) \(date.day) \(months[date.month])" }

    static func short(_ date: LocalDate) -> String { weekday(date).lowercased() }
}
