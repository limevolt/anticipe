import SwiftUI
import AnticipeEngine

/// "To sort" (mockup v4: V4Trier): events no rule covers, one at a time.
/// "Nothing to prepare" puts it aside; "Remind me…" writes a rule from it.
struct SortView: View {
    let model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var ruleFor: CalendarEvent?

    private var unsorted: [CalendarEvent] { model.forecast?.unsorted ?? [] }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: Spacing.xxl) {
                if let event = unsorted.first {
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        SectionLabel(text: unsorted.count > 1
                                     ? String(localized: "To sort · \(unsorted.count) left")
                                     : String(localized: "To sort"))
                        Text(event.title)
                            .font(.screenTitle)
                            .foregroundStyle(Palette.text)
                        Text(when(event))
                            .font(.detail)
                            .foregroundStyle(Palette.textSecondary)
                    }
                    Text(String(localized: "Anything to prepare?"))
                        .font(.cardTitle)
                        .foregroundStyle(Palette.text)
                    Spacer()
                    VStack(spacing: Spacing.m) {
                        PrimaryButton(title: String(localized: "Yes, remind me…"), systemImage: "mic") {
                            ruleFor = event
                        }
                        SecondaryButton(title: String(localized: "Nothing to prepare"), expands: true) {
                            model.ignore(event)
                        }
                    }
                } else {
                    Spacer()
                    Text(String(localized: "All sorted."))
                        .font(.screenTitle)
                        .foregroundStyle(Palette.text)
                    Text(String(localized: "I will show you new events as soon as they arrive."))
                        .font(.text)
                        .foregroundStyle(Palette.textSecondary)
                    Spacer()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Spacing.xl)
            .padding(.vertical, Spacing.xxl)
            .background(Palette.background.ignoresSafeArea())
            .presentationBackground(Palette.background)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "Close")) { dismiss() }
                }
            }
            .sheet(item: $ruleFor) { event in
                RuleEditorView(model: model, sentence: RuleEditorView.suggestion(for: event))
            }
        }
    }

    private func when(_ event: CalendarEvent) -> String {
        var parts = [DateText.compact(event.start)]
        if let time = event.startTime { parts.append(time.description) }
        if let calendar = model.reader.calendarTitle(event.calendar) { parts.append(calendar) }
        return parts.joined(separator: " · ")
    }
}
