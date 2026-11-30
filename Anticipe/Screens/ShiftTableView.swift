import SwiftUI
import AnticipeEngine

/// The shift table, in sentences, each cell a menu: who drops off and who picks up the little one,
/// by kind of day. "Automatic" works it out from the hours; "To decide" makes the app ask ahead.
struct ShiftTableView: View {
    let model: AppModel
    @State private var choices = UserData.legChoices

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            SectionLabel(text: String(localized: "Work shifts of \(Person.partner.label)"), systemImage: "person.2")
            ForEach(DayKind.allCases, id: \.self) { day in
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(day.sentence)
                        .font(.text)
                        .foregroundStyle(Palette.text)
                    HStack(spacing: Spacing.s) {
                        cell(day, .dropOff)
                        if day != .afterNight { cell(day, .pickUp) }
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

    private func cell(_ day: DayKind, _ leg: Leg) -> some View {
        let rule = LegRule(day, leg)
        let choice = choices[rule] ?? .automatic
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
                Text(leg == .dropOff ? String(localized: "Drops off") : String(localized: "Picks up"))
                    .font(.label)
                    .foregroundStyle(Palette.textSecondary)
                HStack(spacing: Spacing.xs) {
                    Text(choice.label).font(.text).foregroundStyle(choice == .toDecide ? Palette.text : Palette.me)
                    Image(systemName: "chevron.up.chevron.down").imageScale(.small).foregroundStyle(Palette.textSecondary)
                }
            }
            .padding(.horizontal, Spacing.m)
            .frame(maxWidth: .infinity, minHeight: Metrics.buttonHeight, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: Radius.button).fill(Palette.surface))
        }
        .accessibilityLabel("\(day.sentence) \(leg == .dropOff ? String(localized: "Drops off") : String(localized: "Picks up")): \(choice.label)")
    }
}

extension DayKind {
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
    var label: String {
        switch self {
        case .automatic: String(localized: "Automatic")
        case .me: String(localized: "Me")
        case .partner: Person.partner.label
        case .toDecide: String(localized: "To decide")
        }
    }
}
