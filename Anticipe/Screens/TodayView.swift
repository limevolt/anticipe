import SwiftUI
import SwiftData
import AnticipeEngine

/// "Today" (mockup v4: V4Aujourdhui): one sentence on the day, the thing to do now,
/// the day as a timeline (events, deductions with their cause, tasks), then what is late,
/// what to prepare for later, what to sort and tomorrow.
struct TodayView: View {
    let model: AppModel
    @Query private var completed: [CompletedTask]
    @Environment(\.modelContext) private var context
    /// Tasks put off with "Later": they go to the end of the list instead of disappearing.
    @State private var later: [String] = []
    @State private var openEvent: CalendarEvent?
    @State private var deciding: LegDecision?
    @State private var sorting = false

    private var forecast: Forecast? { model.forecast }
    private var today: LocalDate { model.today }
    private var agenda: DayAgenda? { forecast?.days.first }
    private var tomorrow: DayAgenda? { forecast?.days.dropFirst().first }
    private var done: Set<String> { Set(completed.map(\.taskID)) }

    private var openToday: [PlannedTask] {
        (agenda?.tasks ?? []).filter { !done.contains($0.id) }
    }

    private var overdue: [PlannedTask] {
        (forecast?.overdue ?? []).filter { !done.contains($0.id) }
    }

    /// Tasks of the next days, shown early so they can be done ahead.
    private var upcoming: [PlannedTask] {
        (forecast?.days.dropFirst().prefix(6).flatMap(\.tasks) ?? []).filter { !done.contains($0.id) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.xxl) {
                    SectionLabel(text: DateText.long(today))
                    Text(model.summary(of: agenda, openTasks: openToday.count + overdue.count))
                        .font(.screenTitle)
                        .foregroundStyle(Palette.text)
                    nowCard
                    dayTimeline
                    taskSection(String(localized: "Late"), overdue)
                    taskSection(String(localized: "To prepare for later"), Array(upcoming.prefix(5)))
                    toSort
                    tomorrowTeaser
                }
                .padding(.horizontal, Spacing.xl)
                .padding(.vertical, Spacing.xxl)
            }
            .background(Palette.background)
            .modifier(DayLineActions(model: model, openEvent: $openEvent, deciding: $deciding))
            .sheet(item: $openEvent) { event in
                EventDetailView(model: model, event: event)
            }
            .sheet(isPresented: $sorting) {
                SortView(model: model)
            }
        }
    }

    // MARK: - Sections

    /// The one card of the screen: the first thing to do now, with the event it serves.
    @ViewBuilder
    private var nowCard: some View {
        let open = overdue + openToday
        let pending = open.filter { !later.contains($0.id) } + later.compactMap { id in open.first { $0.id == id } }
        if let task = pending.first {
            Card {
                HStack {
                    SectionLabel(text: String(localized: "To do now"))
                    Spacer()
                    LevelBadge(level: task.level)
                }
                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    Text(task.action).font(.cardTitle).foregroundStyle(Palette.text)
                    EventReference(task: task, today: today)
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
    private var dayTimeline: some View {
        let lines = model.lines(on: today, agenda: agenda)
        if !lines.isEmpty {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                SectionLabel(text: String(localized: "Your day"), systemImage: "calendar")
                VStack(spacing: 0) {
                    ForEach(lines) { line in
                        Button {
                            if let decision = line.decision {
                                deciding = decision
                            } else if let id = line.eventID {
                                openEvent = model.event(id: id)
                            }
                        } label: {
                            DayLineRow(line: line, done: line.taskID.map(done.contains) ?? false)
                        }
                        .buttonStyle(.plain)
                        .allowsHitTesting(line.isActionable)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func taskSection(_ title: String, _ tasks: [PlannedTask]) -> some View {
        if !tasks.isEmpty {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                SectionLabel(text: title, systemImage: "checklist")
                VStack(spacing: 0) {
                    ForEach(tasks) { task in
                        TaskRow(task: task, today: today) {
                            context.insert(CompletedTask(taskID: task.id))
                        } open: {
                            openEvent = model.event(id: task.eventID)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var toSort: some View {
        if let unsorted = forecast?.unsorted, let first = unsorted.first {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                SectionLabel(text: String(localized: "To sort"), systemImage: "questionmark.circle")
                Button { sorting = true } label: {
                    ListRow(
                        title: "\(first.title) · \(DateText.compact(first.start))",
                        detail: unsorted.count > 1
                            ? String(localized: "Anything to prepare? And \(unsorted.count - 1) more")
                            : String(localized: "Anything to prepare?"),
                        systemImage: "chevron.right"
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder
    private var tomorrowTeaser: some View {
        if let tomorrow {
            let lines = model.lines(on: tomorrow.plan.date, agenda: tomorrow)
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                SectionLabel(text: String(localized: "Tomorrow"))
                Text(lines.isEmpty
                     ? String(localized: "Nothing planned.")
                     : lines.prefix(3).map(\.title).joined(separator: " · "))
                    .font(.detail)
                    .foregroundStyle(Palette.textSecondary)
            }
        }
    }
}

/// "For: Saint-Nicolas · Sat. 5 Dec.": the event a task serves, always next to the task.
struct EventReference: View {
    let task: PlannedTask
    let today: LocalDate

    var body: some View {
        Label(
            String(localized: "For: \(task.eventTitle) · \(DateText.relative(task.eventDate, today: today))"),
            systemImage: "calendar"
        )
        .font(.detail)
        .foregroundStyle(Palette.textSecondary)
    }
}

/// A task to tick, with the event it serves. Tapping the text opens the event.
struct TaskRow: View {
    let task: PlannedTask
    let today: LocalDate
    let complete: () -> Void
    let open: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: Spacing.m) {
            Button(action: complete) {
                RoundedRectangle(cornerRadius: Radius.badge)
                    .strokeBorder(Palette.textTertiary, lineWidth: 1.5)
                    .frame(width: Metrics.checkbox, height: Metrics.checkbox)
                    .frame(width: Metrics.minTarget, height: Metrics.minTarget, alignment: .leading)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(String(localized: "Mark as done: \(task.action)"))
            Button(action: open) {
                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    Text(task.action).font(.text).foregroundStyle(Palette.text)
                    EventReference(task: task, today: today)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, Spacing.s)
            }
            .buttonStyle(.plain)
            LevelBadge(level: task.level)
                .padding(.top, Spacing.s)
        }
        .padding(.bottom, Spacing.s)
        .overlay(alignment: .bottom) { Rectangle().fill(Palette.separator).frame(height: 1) }
    }
}
