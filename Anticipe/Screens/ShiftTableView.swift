import SwiftUI
import AnticipeEngine

/// The shift table, in sentences, each cell a menu: who drops off and who picks up the little one,
/// by kind of day. "Automatic" works it out from the hours; "To decide" makes the app ask ahead.
struct ShiftTableView: View {
    let model: AppModel
    @State private var choices = UserData.legChoices

    /// One row per shift hours seen (8-18, 10-18, 14-22, 18-8…), then the morning after a night,
    /// recovery and day off. Without any shift seen yet, a general day row and night row.
    private var rows: [Row] {
        var rows = model.knownShifts.map { shift in
            Row(day: shift.isNight ? .night : .day, shift: shift)
        }
        if !rows.contains(where: { $0.day == .day }) { rows.insert(Row(day: .day, shift: nil), at: 0) }
        if !rows.contains(where: { $0.day == .night }) { rows.append(Row(day: .night, shift: nil)) }
        rows += [Row(day: .afterNight, shift: nil), Row(day: .recovery, shift: nil), Row(day: .dayOff, shift: nil)]
        return rows
    }

    struct Row: Identifiable {
        let day: DayKind
        let shift: Shift?
        var id: String { "\(day.rawValue)-\(shift?.hoursKey ?? "")" }

        var sentence: String {
            if let hours = shift?.hoursKey {
                return String(localized: "When \(Person.partner.label) works \(hours)")
            }
            return day.sentence
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            SectionLabel(text: String(localized: "Work shifts of \(Person.partner.label)"), systemImage: "person.2")
            ForEach(rows) { row in
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(row.sentence)
                        .font(.text)
                        .foregroundStyle(Palette.text)
                    HStack(spacing: Spacing.s) {
                        cell(row, .dropOff)
                        cell(row, .pickUp)
                    }
                }
                .padding(.vertical, Spacing.s)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .bottom) { Rectangle().fill(Palette.separator).frame(height: 1) }
            }
            Text(String(localized: "Automatic: worked out from the hours. To decide: I ask you ahead so you can agree. A single day can always be changed by tapping it in Today or Upcoming."))
                .font(.detail)
                .foregroundStyle(Palette.textSecondary)
        }
    }

    private func cell(_ row: Row, _ leg: Leg) -> some View {
        let rule = LegRule(row.day, leg, hours: row.shift?.hoursKey)
        // The same lookup as the engine: the exact hours, then the general row of that kind of day.
        let choice = choices[rule] ?? choices[LegRule(row.day, leg)] ?? .automatic
        let automatic = model.automatic(leg, shift: row.shift ?? row.day.sampleShift, afterNight: row.day == .afterNight)
        let shown = choice == .automatic
            ? String(localized: "Auto · \(automatic?.label ?? String(localized: "nobody"))")
            : choice.label
        let legName = leg == .dropOff ? String(localized: "Drops off") : String(localized: "Picks up")
        return Menu {
            ForEach(LegChoice.allCases, id: \.self) { option in
                Button {
                    choices[rule] = option
                    UserData.legChoices = choices
                    model.refresh()
                } label: {
                    if option == choice {
                        Label(option.label, systemImage: "checkmark")
                    } else {
                        Text(option.label)
                    }
                }
            }
        } label: {
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(legName)
                    .font(.label)
                    .foregroundStyle(Palette.textSecondary)
                HStack(spacing: Spacing.xs) {
                    Text(shown).font(.text).foregroundStyle(choice.color)
                    Image(systemName: "chevron.up.chevron.down").imageScale(.small).foregroundStyle(Palette.textSecondary)
                }
            }
            .padding(.horizontal, Spacing.m)
            .frame(maxWidth: .infinity, minHeight: Metrics.buttonHeight, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: Radius.button).fill(Palette.surface))
        }
        .accessibilityLabel("\(row.sentence), \(legName): \(shown)")
    }
}

extension DayKind {
    /// A typical shift of that kind, to show what "Automatic" gives on a general row.
    var sampleShift: Shift? {
        switch self {
        case .day: Shift(kind: .work(start: TimeOfDay(8), end: TimeOfDay(18)))
        case .night: Shift(kind: .work(start: TimeOfDay(18), end: TimeOfDay(8)))
        case .afterNight: nil
        case .recovery: Shift(kind: .recovery)
        case .dayOff: Shift(kind: .dayOff)
        }
    }

    var sentence: String {
        let name = Person.partner.label
        switch self {
        case .day: return String(localized: "When \(name) works during the day")
        case .night: return String(localized: "When \(name) works a night (that day)")
        case .afterNight: return String(localized: "The morning after \(name)'s night")
        case .recovery: return String(localized: "When \(name) is recovering")
        case .dayOff: return String(localized: "When \(name) is off")
        }
    }
}

extension LegChoice {
    /// Periwinkle for you, sand for the other parent, plain text otherwise.
    var color: Color {
        switch self {
        case .me: Person.me.color
        case .partner: Person.partner.color
        case .automatic: Palette.textSecondary
        case .toDecide: Palette.text
        }
    }

    var label: String {
        switch self {
        case .automatic: String(localized: "Automatic")
        case .me: String(localized: "Me")
        case .partner: Person.partner.label
        case .toDecide: String(localized: "To decide")
        }
    }
}
