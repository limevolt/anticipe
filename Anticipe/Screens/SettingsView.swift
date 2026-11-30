import SwiftUI
import AnticipeEngine

/// Temporary settings sheet, until the full Settings tab: change the shift calendar,
/// set the remote place prefixes, and open the diagnostics.
struct SettingsView: View {
    let model: AppModel

    @AppStorage(PreferenceKey.partnerCalendarID) private var partnerCalendarID = ""
    @AppStorage(PreferenceKey.remotePrefixes) private var remotePrefixes = ""
    @State private var calendars: [CalendarReader.CalendarInfo] = []
    @State private var shiftCounts: [String: Int] = [:]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.xxl) {
                    VStack(alignment: .leading, spacing: Spacing.s) {
                        SectionLabel(text: String(localized: "Calendar holding the shifts"))
                        VStack(spacing: 0) {
                            ForEach(calendars) { calendar in
                                SelectionRow(
                                    title: calendar.title,
                                    detail: CalendarText.detail(calendar, shifts: shiftCounts[calendar.id, default: 0]),
                                    isSelected: partnerCalendarID == calendar.id
                                ) {
                                    partnerCalendarID = calendar.id
                                    model.refresh()
                                }
                                if calendar != calendars.last {
                                    Divider().overlay(Palette.separator)
                                }
                            }
                        }
                        .padding(.horizontal, Spacing.l)
                        .background(RoundedRectangle(cornerRadius: Radius.card).fill(Palette.surface))
                    }

                    VStack(alignment: .leading, spacing: Spacing.s) {
                        SectionLabel(text: String(localized: "Remote place prefixes"))
                        TextField(String(localized: "e.g. FAR, NORTH"), text: $remotePrefixes)
                            .font(.text)
                            .foregroundStyle(Palette.text)
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                            .padding(.horizontal, Spacing.l)
                            .frame(minHeight: Metrics.buttonHeight)
                            .background(RoundedRectangle(cornerRadius: Radius.button).fill(Palette.surface))
                            .onSubmit(reload)
                        Text(String(localized: "A shift written \"FAR 18-8\" is then read as a night shift at a remote place. Separate with commas."))
                            .font(.detail)
                            .foregroundStyle(Palette.textSecondary)
                    }

                    NavigationLink {
                        DiagnosticsView(model: model)
                    } label: {
                        ListRow(
                            title: String(localized: "Diagnostics"),
                            detail: String(localized: "What the app reads in your calendars"),
                            systemImage: "stethoscope"
                        )
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, Spacing.xl)
                .padding(.vertical, Spacing.xxl)
            }
            .background(Palette.background)
            .navigationTitle(String(localized: "Settings"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "Done")) {
                        reload()
                        dismiss()
                    }
                }
            }
            .onAppear(perform: load)
        }
    }

    private func load() {
        calendars = model.reader.calendars
        shiftCounts = model.shiftCounts()
    }

    private func reload() {
        model.refresh()
        shiftCounts = model.shiftCounts()
    }
}

/// Lists every event of the coming two weeks with its calendar, account, organizer and how
/// the engine reads it. Used to see why an event is missing from "Today".
struct DiagnosticsView: View {
    let model: AppModel
    @State private var rows: [(raw: CalendarReader.RawEvent, reading: EventReading)] = []

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.xxl) {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    SectionLabel(text: String(localized: "Next 14 days"))
                    Text(String(localized: "\(rows.count) events read"))
                        .font(.cardTitle)
                        .foregroundStyle(Palette.text)
                    ForEach(perCalendar, id: \.name) { item in
                        Text(verbatim: "\(item.name) · \(item.count)")
                            .font(.detail)
                            .foregroundStyle(Palette.textSecondary)
                    }
                }
                VStack(spacing: 0) {
                    ForEach(rows, id: \.raw.id) { row in
                        ListRow(
                            title: row.raw.event.title,
                            detail: detail(row.raw),
                            trailing: row.reading.label
                        )
                    }
                }
            }
            .padding(.horizontal, Spacing.xl)
            .padding(.vertical, Spacing.xxl)
        }
        .background(Palette.background)
        .navigationTitle(String(localized: "Diagnostics"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { rows = model.diagnostics() }
    }

    private var perCalendar: [(name: String, count: Int)] {
        var counts: [String: Int] = [:]
        for row in rows {
            counts["\(row.raw.calendarTitle) (\(row.raw.account))", default: 0] += 1
        }
        return counts.map { (name: $0.key, count: $0.value) }.sorted { $0.name < $1.name }
    }

    private func detail(_ raw: CalendarReader.RawEvent) -> String {
        var parts = [DateText.long(raw.event.start), "\(raw.calendarTitle) (\(raw.account))"]
        parts.append(raw.organizer.map { String(localized: "by \($0)") } ?? String(localized: "no author"))
        if raw.attendees > 0 { parts.append(String(localized: "\(raw.attendees) guests")) }
        return parts.joined(separator: " · ")
    }
}

/// Detail line under a calendar in a choice list: its account, and the shifts found in it.
enum CalendarText {
    static func detail(_ calendar: CalendarReader.CalendarInfo, shifts: Int) -> String? {
        let parts = [
            calendar.account.isEmpty ? nil : calendar.account,
            shifts > 0 ? String(localized: "\(shifts) shifts found") : nil,
        ].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

private extension EventReading {
    var label: String {
        switch self {
        case .shift: String(localized: "Shift")
        case .shiftElsewhere: String(localized: "Shift, other calendar")
        case .rule: String(localized: "Rule")
        case .toSort: String(localized: "To sort")
        }
    }
}
