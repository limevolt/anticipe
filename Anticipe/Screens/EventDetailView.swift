import SwiftUI
import SwiftData
import EventKit
import EventKitUI
import AnticipeEngine

/// One event (mockup v4: V4Evenement): when and where it comes from, what it asks of you,
/// and the rule that produced each reminder. Opened from Today, Upcoming, or a notification.
struct EventDetailView: View {
    let model: AppModel
    let event: CalendarEvent
    @Query private var completed: [CompletedTask]
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var showsCalendarEvent = false
    @State private var editingRule = false
    @State private var deciding: LegDecision?
    @State private var nestedEvent: CalendarEvent?

    private var done: Set<String> { Set(completed.map(\.taskID)) }
    private var tasks: [PlannedTask] { model.tasks(for: event) }
    private var rules: [Rule] {
        Array(Set(tasks.map(\.ruleID))).compactMap(model.rule(id:)).sorted { $0.id < $1.id }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.xxl) {
                    header
                    consequences
                    tasksSection
                    origin
                    if tasks.isEmpty {
                        Button(String(localized: "Add something to prepare")) { editingRule = true }
                            .font(.text)
                            .foregroundStyle(Palette.me)
                            .frame(minHeight: Metrics.minTarget)
                    }
                }
                .padding(.horizontal, Spacing.xl)
                .padding(.vertical, Spacing.xxl)
            }
            .background(Palette.background.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "Close")) { dismiss() }
                }
            }
            .presentationBackground(Palette.background)
            .modifier(DayLineActions(model: model, openEvent: $nestedEvent, deciding: $deciding))
            .sheet(isPresented: $showsCalendarEvent) {
                if let ekEvent = model.reader.ekEvent(for: event) {
                    CalendarEventSheet(event: ekEvent, store: model.reader.eventStore)
                        .ignoresSafeArea()
                }
            }
            .sheet(isPresented: $editingRule) {
                RuleEditorView(model: model, sentence: RuleEditorView.suggestion(for: event))
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(event.title)
                .font(.screenTitle)
                .foregroundStyle(Palette.text)
            Text(whenAndWhere)
                .font(.detail)
                .foregroundStyle(Palette.textSecondary)
            Button {
                showsCalendarEvent = true
            } label: {
                Label(String(localized: "See in Calendar"), systemImage: "calendar")
                    .font(.text)
                    .foregroundStyle(Palette.me)
                    .frame(minHeight: Metrics.minTarget)
            }
            .buttonStyle(.plain)
        }
    }

    private var whenAndWhere: String {
        var parts = [DateText.compact(event.start)]
        parts.append(event.startTime?.description ?? String(localized: "all day"))
        if let calendar = model.reader.calendarTitle(event.calendar) { parts.append(calendar) }
        return parts.joined(separator: " · ")
    }

    /// For a shift or a "no daycare" day: what it changes for you, with the times.
    @ViewBuilder
    private var consequences: some View {
        // A multi-day event that began before today: its first day still in the forecast.
        let day = model.forecast?.days.first { event.covers($0.plan.date) && $0.plan.consumedEventIDs.contains(event.id) }
        if let day, day.plan.consumedEventIDs.contains(event.id) {
            let lines = model.lines(on: day.plan.date, agenda: day).filter { $0.kind == .deduced || $0.kind == .evening }
            if !lines.isEmpty {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    SectionLabel(text: String(localized: "What it changes for you"), systemImage: "link")
                    ActionableDayLines(model: model, lines: lines, done: done, openEvent: $nestedEvent, deciding: $deciding)
                }
            }
        }
    }

    @ViewBuilder
    private var tasksSection: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            SectionLabel(text: String(localized: "To prepare"), systemImage: "checklist")
            if tasks.isEmpty {
                Text(String(localized: "Nothing to prepare for this event."))
                    .font(.detail)
                    .foregroundStyle(Palette.textSecondary)
            }
            ForEach(tasks) { task in
                let isDone = done.contains(task.id)
                HStack(alignment: .top, spacing: Spacing.m) {
                    Button {
                        if isDone {
                            completed.filter { $0.taskID == task.id }.forEach(context.delete)
                        } else {
                            context.insert(CompletedTask(taskID: task.id))
                        }
                    } label: {
                        Image(systemName: isDone ? "checkmark.square.fill" : "square")
                            .foregroundStyle(isDone ? Palette.me : Palette.textTertiary)
                            .frame(width: Metrics.minTarget, height: Metrics.minTarget, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(isDone ? String(localized: "Not done") : String(localized: "Done"))
                    VStack(alignment: .leading, spacing: Spacing.xxs) {
                        Text(task.action)
                            .font(.text)
                            .foregroundStyle(isDone ? Palette.textSecondary : Palette.text)
                            .strikethrough(isDone)
                        Text(String(localized: "To do \(DateText.relative(task.due, today: model.today))"))
                            .font(.detail)
                            .foregroundStyle(Palette.textSecondary)
                    }
                    .padding(.top, Spacing.s)
                    Spacer(minLength: Spacing.s)
                    LevelBadge(level: task.level).padding(.top, Spacing.s)
                }
            }
        }
    }

    @ViewBuilder
    private var origin: some View {
        if !rules.isEmpty {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                SectionLabel(text: String(localized: "Where these reminders come from"), systemImage: "link")
                ForEach(rules) { rule in
                    ListRow(title: RuleText.title(rule), detail: RuleText.detail(rule))
                }
            }
        }
    }
}

/// Apple's own event sheet, read-only: place, notes, guests, without leaving the app.
struct CalendarEventSheet: UIViewControllerRepresentable {
    let event: EKEvent
    let store: EKEventStore

    func makeUIViewController(context: Context) -> UINavigationController {
        let controller = EKEventViewController()
        controller.event = event
        controller.allowsEditing = false
        controller.allowsCalendarPreview = true
        return UINavigationController(rootViewController: controller)
    }

    func updateUIViewController(_ controller: UINavigationController, context: Context) {}
}
