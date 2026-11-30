import SwiftUI
import AnticipeEngine

/// "Settings" tab (mockup v4: V4Reglages): short rows, each opening its own page.
struct SettingsView: View {
    let model: AppModel
    @AppStorage(PreferenceKey.partnerCalendarID) private var partnerCalendarID = ""
    @State private var calendars: [CalendarReader.CalendarInfo] = []
    @State private var watched: Set<String> = []

    private var watchedCount: Int { watched.isEmpty ? calendars.count : watched.intersection(calendars.map(\.id)).count }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.xxl) {
                    Text(String(localized: "Settings"))
                        .font(.screenTitle)
                        .foregroundStyle(Palette.text)
                    VStack(spacing: 0) {
                        NavigationLink {
                            CalendarsSettingsView(model: model)
                        } label: {
                            ListRow(
                                title: String(localized: "Calendars"),
                                detail: String(localized: "Where I look for your events"),
                                trailing: String(localized: "\(watchedCount) of \(calendars.count)"),
                                systemImage: "calendar"
                            )
                        }
                        NavigationLink {
                            ShiftsSettingsView(model: model)
                        } label: {
                            ListRow(
                                title: String(localized: "Work shifts"),
                                detail: shiftsSummary,
                                systemImage: "person.2"
                            )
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
                    }
                    .buttonStyle(.plain)
                    Label(String(localized: "Everything stays on this phone. No account, no server."), systemImage: "lock")
                        .font(.detail)
                        .foregroundStyle(Palette.textSecondary)
                }
                .padding(.horizontal, Spacing.xl)
                .padding(.vertical, Spacing.xxl)
            }
            .background(Palette.background)
            .onAppear {
                calendars = model.reader.calendars
                watched = UserData.watchedCalendarIDs
            }
        }
    }

    private var shiftsSummary: String {
        let name = UserData.partnerName
        let calendar = calendars.first { $0.id == partnerCalendarID }?.title
        switch (name.isEmpty, calendar) {
        case (_, nil): return String(localized: "Not set up")
        case (true, let calendar?): return calendar
        case (false, let calendar?): return "\(name) · \(calendar)"
        }
    }
}

/// Calendars to watch: one row per account; the account opens its calendars to check.
struct CalendarsSettingsView: View {
    let model: AppModel
    @State private var calendars: [CalendarReader.CalendarInfo] = []
    @State private var watched: Set<String> = []

    private var accounts: [String] { Array(Set(calendars.map(\.account))).sorted() }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.xxl) {
                Text(String(localized: "Check the calendars where your appointments are. I ignore the others."))
                    .font(.text)
                    .foregroundStyle(Palette.textSecondary)
                VStack(spacing: 0) {
                    ForEach(accounts, id: \.self) { account in
                        let mine = calendars.filter { $0.account == account }
                        let on = mine.filter { isOn($0.id) }.count
                        NavigationLink {
                            AccountCalendarsView(model: model, account: account, calendars: mine, watched: $watched)
                        } label: {
                            ListRow(
                                title: account.isEmpty ? String(localized: "On this iPhone") : account,
                                detail: on == 0 ? String(localized: "None checked") : mine.filter { isOn($0.id) }.map(\.title).joined(separator: ", "),
                                trailing: String(localized: "\(on) of \(mine.count)")
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, Spacing.xl)
            .padding(.vertical, Spacing.xxl)
        }
        .background(Palette.background)
        .navigationTitle(String(localized: "Calendars"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            calendars = model.reader.calendars
            watched = UserData.watchedCalendarIDs
        }
    }

    private func isOn(_ id: String) -> Bool { watched.isEmpty || watched.contains(id) }
}

/// The calendars of one account, to check or uncheck.
struct AccountCalendarsView: View {
    let model: AppModel
    let account: String
    let calendars: [CalendarReader.CalendarInfo]
    @Binding var watched: Set<String>

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(calendars) { calendar in
                    CheckRow(title: calendar.title, isOn: watched.isEmpty || watched.contains(calendar.id)) {
                        toggle(calendar.id)
                    }
                    .overlay(alignment: .bottom) { Rectangle().fill(Palette.separator).frame(height: 1) }
                }
            }
            .padding(.horizontal, Spacing.xl)
            .padding(.vertical, Spacing.xxl)
        }
        .background(Palette.background)
        .navigationTitle(account.isEmpty ? String(localized: "On this iPhone") : account)
        .navigationBarTitleDisplayMode(.inline)
    }

    /// The first change from "all calendars" starts from all of them checked.
    private func toggle(_ id: String) {
        if watched.isEmpty { watched = Set(model.reader.calendars.map(\.id)) }
        if watched.contains(id) {
            // Keep at least one: an empty choice would mean "all calendars".
            guard watched.count > 1 else { return }
            watched.remove(id)
        } else {
            watched.insert(id)
        }
        UserData.watchedCalendarIDs = watched
        model.refresh()
    }
}

/// Work shifts: whose they are, where they are written, and remote places. Explains what it is for.
struct ShiftsSettingsView: View {
    let model: AppModel
    @AppStorage(PreferenceKey.partnerCalendarID) private var partnerCalendarID = ""
    @AppStorage(PreferenceKey.remotePrefixes) private var remotePrefixes = ""
    @State private var partnerName = UserData.partnerName
    @State private var calendars: [CalendarReader.CalendarInfo] = []
    @State private var shiftCounts: [String: Int] = [:]

    @State private var showsAllCalendars = false

    /// Calendars with shifts first; the others only on request, to keep the list short.
    private var candidates: [CalendarReader.CalendarInfo] {
        let sorted = calendars.sorted { shiftCounts[$0.id, default: 0] > shiftCounts[$1.id, default: 0] }
        if showsAllCalendars { return sorted }
        return sorted.filter { shiftCounts[$0.id, default: 0] > 0 || $0.id == partnerCalendarID }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.xxl) {
                Text(String(localized: "If someone at home works in shifts (8-18, 18-8, Recovery, Day off…), I read them to tell you who drops off and picks up the little one, and when to leave work."))
                    .font(.text)
                    .foregroundStyle(Palette.textSecondary)

                field(
                    String(localized: "Their first name"),
                    hint: String(localized: "Shown instead of \"the other parent\"."),
                    text: $partnerName,
                    placeholder: String(localized: "First name")
                )
                .onChange(of: partnerName) { _, name in
                    UserData.partnerName = name.trimmingCharacters(in: .whitespaces)
                    model.refresh()
                }

                VStack(alignment: .leading, spacing: Spacing.s) {
                    SectionLabel(text: String(localized: "Calendar where their shifts are written"))
                    if candidates.isEmpty {
                        Text(String(localized: "No shift found in your calendars for the coming month."))
                            .font(.detail)
                            .foregroundStyle(Palette.textSecondary)
                    }
                    ForEach(candidates) { calendar in
                        SelectionRow(
                            title: calendar.title,
                            detail: CalendarText.detail(calendar, shifts: shiftCounts[calendar.id, default: 0]),
                            isSelected: partnerCalendarID == calendar.id
                        ) {
                            partnerCalendarID = calendar.id
                            model.refresh()
                        }
                    }
                    if !showsAllCalendars {
                        Button(String(localized: "Show all calendars")) { showsAllCalendars = true }
                            .font(.text)
                            .foregroundStyle(Palette.me)
                            .frame(minHeight: Metrics.minTarget)
                    }
                }

                field(
                    String(localized: "Remote places"),
                    hint: String(localized: "A word written before a shift for a place far away, e.g. \"FAR 18-8\". I then tell you to leave work earlier. Separate with commas."),
                    text: $remotePrefixes,
                    placeholder: String(localized: "e.g. FAR, NORTH")
                )
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .onSubmit(load)
            }
            .padding(.horizontal, Spacing.xl)
            .padding(.vertical, Spacing.xxl)
        }
        .background(Palette.background)
        .navigationTitle(String(localized: "Work shifts"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: load)
        .onDisappear { model.refresh() }
    }

    private func field(_ title: String, hint: String, text: Binding<String>, placeholder: String) -> some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            SectionLabel(text: title)
            TextField(placeholder, text: text)
                .font(.text)
                .foregroundStyle(Palette.text)
                .padding(.horizontal, Spacing.l)
                .frame(minHeight: Metrics.buttonHeight)
                .background(RoundedRectangle(cornerRadius: Radius.button).fill(Palette.surface))
            Text(hint)
                .font(.detail)
                .foregroundStyle(Palette.textSecondary)
        }
    }

    private func load() {
        model.refresh()
        calendars = model.reader.calendars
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
