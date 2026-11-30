import SwiftUI
import AnticipeEngine

/// "Rules" (mockup v4: V4Regles): what the app watches for, written as sentences.
/// Main action: add a rule by saying it (keyboard dictation).
struct RulesView: View {
    let model: AppModel
    @State private var adding = false
    @State private var editing: Rule?

    private var userRuleIDs: Set<String> { Set(UserData.userRules.map(\.id)) }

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
                    section(String(localized: "My rules"), model.rules.filter { userRuleIDs.contains($0.id) })
                    section(String(localized: "Ready-made rules"), model.rules.filter { !userRuleIDs.contains($0.id) })
                }
                .padding(.horizontal, Spacing.xl)
                .padding(.vertical, Spacing.xxl)
            }
            .background(Palette.background)
            .sheet(isPresented: $adding) {
                RuleEditorView(model: model, sentence: "")
            }
            .sheet(item: $editing) { rule in
                RuleEditorView(model: model, sentence: RuleText.sentence(rule), editing: rule)
            }
        }
    }

    @ViewBuilder
    private func section(_ title: String, _ rules: [Rule]) -> some View {
        if !rules.isEmpty {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                SectionLabel(text: title, systemImage: "list.bullet")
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
        }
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

    /// The sentence that would produce this rule, to edit it by voice or keyboard.
    static func sentence(_ rule: Rule) -> String {
        let trigger = rule.keywords.joined(separator: String(localized: " or "))
        let step = rule.steps.first
        let action = step?.action ?? ""
        let delay = step?.offset.text ?? ""
        let level = switch rule.level {
        case .normal: ""
        case .urgent: String(localized: ", it's urgent")
        case .alarm: String(localized: ", it's critical")
        }
        return String(localized: "When I see \(trigger), remind me to \(action) \(delay)\(level).")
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

    private var draft: RuleDraft { RuleParser.parse(sentence, vocabulary: Preferences.scheduleSettings().vocabulary) }

    /// "When I see <title>, remind me to … the day before": a start for an unknown event.
    static func suggestion(for event: CalendarEvent) -> String {
        String(localized: "When I see \(event.title), remind me to ")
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
                    understood
                    preview
                }
                .padding(.horizontal, Spacing.xl)
                .padding(.vertical, Spacing.xxl)
            }
            .background(Palette.background)
            .onAppear { focused = editing == nil }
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

    private var understood: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            SectionLabel(text: String(localized: "What I understood"), systemImage: "checkmark.circle")
            ListRow(title: String(localized: "When I see"), trailing: draft.keywords.isEmpty ? "—" : draft.keywords.joined(separator: ", "))
            ListRow(title: String(localized: "Remind me to"), trailing: draft.action ?? "—")
            ListRow(title: String(localized: "When"), trailing: (draft.offset ?? .daysBefore(1)).text)
            ListRow(title: String(localized: "Insistence"), trailing: draft.level.label)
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
        if let editing, !UserData.userRules.contains(where: { $0.id == editing.id }) {
            // Changing a ready-made rule: keep it, turned off, and save the user's version.
            UserData.setEnabled(false, ruleID: editing.id)
            rule.id = "user-\(UUID().uuidString)"
        }
        UserData.save(rule)
        model.refresh()
        dismiss()
    }
}
