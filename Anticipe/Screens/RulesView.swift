import SwiftUI
import AnticipeEngine

/// "Rules" (mockup v4: V4Regles): what the app watches for. Main action: add a rule by saying it
/// (keyboard dictation). Then three menus, each opening its own page: my rules, the shifts of the
/// other parent, the ready-made rules.
struct RulesView: View {
    let model: AppModel
    @State private var adding = false

    private var userRuleIDs: Set<String> { Set(UserData.userRules.map(\.id)) }
    private var myRules: [Rule] { model.rules.filter { userRuleIDs.contains($0.id) } }
    private var readyMade: [Rule] { model.rules.filter { !userRuleIDs.contains($0.id) } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.xxl) {
                    Text(String(localized: "What I watch for you"))
                        .font(.screenTitle)
                        .foregroundStyle(Palette.text)
                    VStack(alignment: .leading, spacing: Spacing.s) {
                        PrimaryButton(title: String(localized: "Add a rule"), systemImage: "mic") { adding = true }
                        Text(String(localized: "For example: \"When I see Samira, remind me to tidy the house the day before.\""))
                            .font(.detail)
                            .foregroundStyle(Palette.textSecondary)
                    }
                    VStack(spacing: 0) {
                        NavigationLink {
                            RuleListView(model: model, title: String(localized: "My rules"), userRules: true)
                        } label: {
                            ListRow(
                                title: String(localized: "My rules"),
                                detail: String(localized: "The ones you said or typed"),
                                trailing: "\(myRules.filter(\.isEnabled).count)",
                                systemImage: "person"
                            )
                        }
                        NavigationLink {
                            PartnerScheduleView(model: model)
                        } label: {
                            ListRow(
                                title: String(localized: "Shifts of \(Person.partner.label)"),
                                detail: String(localized: "Who does the daycare, and when I remind you"),
                                systemImage: "person.2"
                            )
                        }
                        NavigationLink {
                            RuleListView(model: model, title: String(localized: "Ready-made rules"), userRules: false)
                        } label: {
                            ListRow(
                                title: String(localized: "Ready-made rules"),
                                detail: String(localized: "Birthdays, trips, appointments…"),
                                trailing: "\(readyMade.filter(\.isEnabled).count)",
                                systemImage: "list.bullet"
                            )
                        }
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, Spacing.xl)
                .padding(.vertical, Spacing.xxl)
            }
            .background(Palette.background.ignoresSafeArea())
            .sheet(isPresented: $adding) {
                RuleEditorView(model: model, sentence: "")
            }
        }
    }
}

/// One list of rules (mine, or the ready-made ones): tap to change, switch to turn off.
struct RuleListView: View {
    let model: AppModel
    let title: String
    let userRules: Bool
    @State private var editing: Rule?

    private var rules: [Rule] {
        let mine = Set(UserData.userRules.map(\.id))
        return model.rules.filter { mine.contains($0.id) == userRules }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                if rules.isEmpty {
                    Text(String(localized: "No rule yet. Add one by saying it."))
                        .font(.detail)
                        .foregroundStyle(Palette.textSecondary)
                }
                ForEach(rules) { rule in
                    HStack(spacing: Spacing.m) {
                        Button { editing = rule } label: {
                            VStack(alignment: .leading, spacing: Spacing.xxs) {
                                Text(RuleText.title(rule))
                                    .font(.text)
                                    .foregroundStyle(rule.isEnabled ? Palette.text : Palette.textSecondary)
                                Text(RuleText.detail(rule))
                                    .font(.detail)
                                    .foregroundStyle(Palette.textSecondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, Spacing.s)
                        }
                        .buttonStyle(.plain)
                        Toggle(String(localized: "On"), isOn: Binding(
                            get: { rule.isEnabled },
                            set: { on in
                                UserData.setEnabled(on, ruleID: rule.id)
                                model.refresh()
                            }
                        ))
                        .labelsHidden()
                        .tint(Palette.me)
                    }
                    .frame(minHeight: Metrics.buttonHeight)
                    .overlay(alignment: .bottom) { Rectangle().fill(Palette.separator).frame(height: 1) }
                }
            }
            .padding(.horizontal, Spacing.xl)
            .padding(.vertical, Spacing.xxl)
        }
        .background(Palette.background.ignoresSafeArea())
        .navigationTitle(title)
        .sheet(item: $editing) { rule in
            RuleEditorView(model: model, sentence: RuleText.sentence(rule), editing: rule)
        }
    }
}

/// The other parent's shifts: who drops off and picks up for each kind of day, and how
/// I remind you of it.
struct PartnerScheduleView: View {
    let model: AppModel
    @State private var settings = Preferences.reminderSettings()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.xxl) {
                remindersSection
                ShiftTableView(model: model)
            }
            .padding(.horizontal, Spacing.xl)
            .padding(.vertical, Spacing.xxl)
        }
        .background(Palette.background.ignoresSafeArea())
        .navigationTitle(String(localized: "Shifts of \(Person.partner.label)"))
        .onChange(of: settings) { _, value in
            let defaults = UserDefaults.standard
            defaults.set(value.undecidedDaysAhead, forKey: PreferenceKey.undecidedDaysAhead)
            defaults.set(value.briefEnabled, forKey: PreferenceKey.briefEnabled)
            defaults.set(value.briefTime.minutes, forKey: PreferenceKey.briefTime)
            defaults.set(value.leaveWorkLevel.rawValue, forKey: PreferenceKey.leaveWorkLevel)
            model.refresh()
        }
    }

    private var remindersSection: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            SectionLabel(text: String(localized: "When I remind you"), systemImage: "bell")

            Toggle(isOn: $settings.briefEnabled) {
                Text(String(localized: "Evening recap of tomorrow")).font(.text).foregroundStyle(Palette.text)
            }
            .tint(Palette.me)
            .frame(minHeight: Metrics.buttonHeight)
            if settings.briefEnabled {
                DatePicker(
                    String(localized: "At"),
                    selection: Binding(
                        get: { settings.briefTime.date },
                        set: { settings.briefTime = TimeOfDay(date: $0) }
                    ),
                    displayedComponents: .hourAndMinute
                )
                .font(.text)
                .foregroundStyle(Palette.text)
                .frame(minHeight: Metrics.buttonHeight)
            }
            Text(String(localized: "Who drops off and picks up, when to leave work, what to prepare."))
                .font(.detail)
                .foregroundStyle(Palette.textSecondary)

            Stepper(value: $settings.undecidedDaysAhead, in: 1...7) {
                Text(settings.undecidedDaysAhead == 1
                     ? (settings.briefEnabled
                        ? String(localized: "Day to decide: in the evening recap")
                        : String(localized: "Day to decide: the evening before"))
                     : String(localized: "Day to decide: \(settings.undecidedDaysAhead) days before"))
                    .font(.text)
                    .foregroundStyle(Palette.text)
            }
            .frame(minHeight: Metrics.buttonHeight)

            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(String(localized: "Leave work")).font(.text).foregroundStyle(Palette.text)
                Picker(String(localized: "Leave work"), selection: $settings.leaveWorkLevel) {
                    ForEach(AlertLevel.allCases, id: \.self) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                Text(String(localized: "15 minutes before, then on time. Your drop-offs and pick-ups: 30 minutes before."))
                    .font(.detail)
                    .foregroundStyle(Palette.textSecondary)
            }
        }
    }
}

private extension TimeOfDay {
    /// Today at this time, for the time picker.
    var date: Date {
        Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: Date()) ?? Date()
    }

    init(date: Date) {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        self.init(parts.hour ?? 0, parts.minute ?? 0)
    }
}

/// Rules as words.
enum RuleText {
    /// "Samira → tidy the house"
    static func title(_ rule: Rule) -> String {
        let trigger = rule.keywords.prefix(3).joined(separator: ", ")
        let actions = rule.steps.map(\.action).joined(separator: ", ")
        return "\(trigger) → \(actions)"
    }

    /// "The day before · Urgent"
    static func detail(_ rule: Rule) -> String {
        let delays = rule.steps.map(\.offset.text).joined(separator: ", ")
        return "\(delays) · \(rule.level.label)"
    }

    /// The sentence that would produce this rule, in the language the parser reads,
    /// whatever the iPhone's language. The delay is shown next to it, not in it.
    static func sentence(_ rule: Rule) -> String {
        Preferences.scheduleSettings().vocabulary.sentence(
            keywords: rule.keywords,
            action: rule.steps.first?.action ?? "",
            level: rule.level
        )
    }
}

/// Add or change a rule from one sentence (mockup v4: V4Regle). The understood rule is shown
/// before saving, with the next times it will remind you.
struct RuleEditorView: View {
    let model: AppModel
    @State var sentence: String
    var editing: Rule?
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused: Bool
    /// Delay chosen by hand; it follows the sentence until the user touches it.
    @State private var unit: DelayUnit = .days
    @State private var amount = 1
    @State private var chosenByHand = false
    /// A delay said in the sentence that the picker cannot show ("the Monday before"): kept as is.
    @State private var saidWeekday: Offset?
    /// Insistence chosen by hand; it follows the sentence ("urgent") until the user touches it.
    @State private var level: AlertLevel = .normal
    @State private var levelByHand = false

    private var parsed: RuleDraft { RuleParser.parse(sentence, vocabulary: Preferences.scheduleSettings().vocabulary) }

    /// The sentence as understood, with the delay picked below.
    private var draft: RuleDraft {
        var draft = parsed
        draft.offset = offset
        if levelByHand { draft.level = level }
        return draft
    }

    private var offset: Offset {
        if let saidWeekday, !chosenByHand { return saidWeekday }
        return switch unit {
        case .sameDay: .daysBefore(0)
        case .days: .daysBefore(amount)
        case .weeks: .daysBefore(amount * 7)
        case .months: .monthsBefore(amount)
        }
    }

    enum DelayUnit: CaseIterable, Hashable {
        case sameDay, days, weeks, months

        var label: String {
            switch self {
            case .sameDay: String(localized: "Same day")
            case .days: String(localized: "Days")
            case .weeks: String(localized: "Weeks")
            case .months: String(localized: "Months")
            }
        }
    }

    /// Follows a delay said in the sentence ("2 weeks before").
    private func follow(_ said: Offset?) {
        guard !chosenByHand, let said else { return }
        saidWeekday = nil
        switch said {
        case .daysBefore(0): unit = .sameDay
        case let .daysBefore(n) where n % 7 == 0: unit = .weeks; amount = n / 7
        case let .daysBefore(n): unit = .days; amount = n
        case let .monthsBefore(n): unit = .months; amount = n
        case .weekdayBefore: saidWeekday = said
        }
    }

    /// "When I see <title>, remind me to … the day before": a start for an unknown event.
    static func suggestion(for event: CalendarEvent) -> String {
        Preferences.scheduleSettings().vocabulary.sentenceStart(keywords: [event.title])
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.xxl) {
                    VStack(alignment: .leading, spacing: Spacing.s) {
                        SectionLabel(text: String(localized: "Say or type the rule"), systemImage: "mic")
                        TextField(String(localized: "When I see …, remind me to … the day before"), text: $sentence, axis: .vertical)
                            .font(.text)
                            .foregroundStyle(Palette.text)
                            .focused($focused)
                            .padding(Spacing.l)
                            .background(RoundedRectangle(cornerRadius: Radius.button).fill(Palette.surface))
                        Text(String(localized: "Tap the microphone on the keyboard to dictate."))
                            .font(.detail)
                            .foregroundStyle(Palette.textSecondary)
                    }
                    delayPicker
                    levelPicker
                    understood
                    preview
                }
                .padding(.horizontal, Spacing.xl)
                .padding(.vertical, Spacing.xxl)
            }
            .background(Palette.background.ignoresSafeArea())
            .onAppear {
                focused = editing == nil
                follow(parsed.offset ?? editing?.steps.first?.offset)
            }
            .onChange(of: parsed.offset) { _, said in follow(said) }
            .presentationBackground(Palette.background)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(String(localized: "Cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "Save"), action: save).disabled(!draft.isComplete)
                }
                if let editing, UserData.userRules.contains(where: { $0.id == editing.id }) {
                    ToolbarItem(placement: .bottomBar) {
                        Button(String(localized: "Delete this rule"), role: .destructive) {
                            UserData.delete(ruleID: editing.id)
                            model.refresh()
                            dismiss()
                        }
                    }
                }
            }
        }
    }

    private var delayPicker: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            SectionLabel(text: String(localized: "When to remind me"), systemImage: "clock")
            if let saidWeekday, !chosenByHand {
                Text(String(localized: "As said: \(saidWeekday.text). Pick below to change it."))
                    .font(.detail)
                    .foregroundStyle(Palette.textSecondary)
            }
            Picker(String(localized: "Unit"), selection: Binding(
                get: { unit },
                set: { unit = $0; chosenByHand = true }
            )) {
                ForEach(DelayUnit.allCases, id: \.self) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)
            if unit != .sameDay {
                Stepper(value: Binding(get: { amount }, set: { amount = $0; chosenByHand = true }), in: 1...12) {
                    Text(offset.text).font(.text).foregroundStyle(Palette.text)
                }
                .frame(minHeight: Metrics.buttonHeight)
            }
            Text(reminderTime)
                .font(.detail)
                .foregroundStyle(Palette.textSecondary)
        }
    }

    /// At what time the notification comes, as the reminder planner does it.
    private var reminderTime: String {
        let settings = Preferences.reminderSettings()
        return offset == .daysBefore(0)
            ? String(localized: "Notification at \(settings.sameDayTime.description), or an hour before an early event.")
            : settings.briefEnabled
                ? String(localized: "Notification at \(settings.taskTime.description), and the evening recap at \(settings.briefTime.description).")
                : String(localized: "Notification at \(settings.taskTime.description).")
    }

    private var levelPicker: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            SectionLabel(text: String(localized: "Insistence"), systemImage: "bell")
            Picker(String(localized: "Insistence"), selection: Binding(
                get: { draft.level },
                set: { level = $0; levelByHand = true }
            )) {
                ForEach(AlertLevel.allCases, id: \.self) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)
            Text(draft.level.ruleExplanation)
                .font(.detail)
                .foregroundStyle(Palette.textSecondary)
        }
    }

    private var understood: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            SectionLabel(text: String(localized: "What I understood"), systemImage: "checkmark.circle")
            ListRow(title: String(localized: "When I see"), trailing: draft.keywords.isEmpty ? "—" : draft.keywords.joined(separator: ", "))
            ListRow(title: String(localized: "Remind me to"), trailing: draft.action ?? "—")
            if !draft.isComplete {
                Text(String(localized: "I still need the word to watch for and what to do."))
                    .font(.detail)
                    .foregroundStyle(Palette.textSecondary)
            }
        }
    }

    @ViewBuilder
    private var preview: some View {
        if let rule = draft.rule(id: "preview") {
            let next = model.events.filter { rule.matches($0) && $0.start >= model.today }.prefix(3)
            VStack(alignment: .leading, spacing: Spacing.xs) {
                SectionLabel(text: String(localized: "Next times"), systemImage: "bell")
                if next.isEmpty {
                    Text(String(localized: "No matching event in the coming weeks."))
                        .font(.detail)
                        .foregroundStyle(Palette.textSecondary)
                }
                ForEach(Array(next)) { event in
                    ListRow(
                        title: event.title,
                        detail: String(localized: "Reminder \(DateText.relative((rule.steps.first?.offset ?? .daysBefore(1)).date(before: event.start), today: model.today))"),
                        trailing: DateText.compact(event.start)
                    )
                }
            }
        }
    }

    private func save() {
        guard var rule = draft.rule(id: editing?.id ?? "user-\(UUID().uuidString)") else { return }
        if let editing {
            // The sentence describes the first step only: keep the others, and what it does not say.
            rule.steps += editing.steps.dropFirst()
            rule.isEnabled = editing.isEnabled
            rule.multiDayOnly = editing.multiDayOnly
        }
        if let editing, !UserData.userRules.contains(where: { $0.id == editing.id }) {
            // Changing a ready-made rule: keep it, turned off, and save the user's version.
            UserData.setEnabled(false, ruleID: editing.id)
            rule.id = "user-\(UUID().uuidString)"
            rule.isEnabled = true
        }
        UserData.save(rule)
        model.refresh()
        dismiss()
    }
}

extension AlertLevel {
    /// What the level does, under the insistence picker.
    var ruleExplanation: String {
        switch self {
        case .normal: String(localized: "Normal: one notification, then once more the next day if not done.")
        case .urgent: String(localized: "Urgent: comes back every 10 minutes, 6 times, then again later until \"Done\".")
        case .alarm: String(localized: "Alarm: for now like Urgent. Ringing in silent mode comes next.")
        }
    }
}
