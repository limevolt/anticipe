import SwiftUI
import AnticipeEngine

// Shared components. A piece of interface is written here once, then reused.

/// Section label: small icon and secondary text.
struct SectionLabel: View {
    let text: String
    var systemImage: String?

    var body: some View {
        HStack(spacing: Spacing.s) {
            if let systemImage {
                Image(systemName: systemImage)
                    .imageScale(.small)
                    .accessibilityHidden(true)
            }
            Text(text)
        }
        .font(.label)
        .foregroundStyle(Palette.textSecondary)
    }
}

extension Person {
    /// The displayed word: color never carries the meaning on its own.
    var label: String {
        switch self {
        case .me: String(localized: "You")
        case .partner: UserData.partnerName.isEmpty ? String(localized: "The other parent") : UserData.partnerName
        }
    }

    var color: Color {
        switch self {
        case .me: Palette.me
        case .partner: Palette.partner
        }
    }

    /// Background of an emphasized chip. The mockup only defines one for "you".
    var fill: Color {
        switch self {
        case .me: Palette.meFill
        case .partner: .clear
        }
    }
}

/// "You" or "Her" chip.
struct PersonChip: View {
    let person: Person
    /// Emphasized (filled), e.g. "You alone".
    var emphasized = false
    var text: String?

    var body: some View {
        Label(text ?? person.label, systemImage: emphasized ? "person.fill" : "person")
            .font(.chip)
            .labelStyle(.titleAndIcon)
            .foregroundStyle(person.color)
            .padding(.horizontal, Spacing.m)
            .frame(minHeight: Metrics.badgeHeight)
            .background(
                Capsule().fill(emphasized ? person.fill : .clear)
            )
            .overlay(Capsule().strokeBorder(person.color, lineWidth: 1))
            .accessibilityLabel(text ?? person.label)
    }
}

extension AlertLevel {
    var label: String {
        switch self {
        case .normal: String(localized: "Normal")
        case .urgent: String(localized: "Urgent")
        case .alarm: String(localized: "Alarm")
        }
    }

    var systemImage: String {
        switch self {
        case .normal: "bell"
        case .urgent: "bell.badge"
        case .alarm: "alarm"
        }
    }

    /// Amber for Urgent, raspberry for Alarm, nothing else.
    var colors: (foreground: Color, fill: Color)? {
        switch self {
        case .normal: nil
        case .urgent: (Palette.urgent, Palette.urgentFill)
        case .alarm: (Palette.alarm, Palette.alarmFill)
        }
    }
}

/// Level badge, shown only for Urgent and Alarm.
struct LevelBadge: View {
    let level: AlertLevel

    var body: some View {
        if let colors = level.colors {
            Label(level.label, systemImage: level.systemImage)
                .font(.label)
                .foregroundStyle(colors.foreground)
                .padding(.horizontal, Spacing.s)
                .frame(minHeight: Metrics.badgeHeight)
                .background(RoundedRectangle(cornerRadius: Radius.badge).fill(colors.fill))
                .overlay(RoundedRectangle(cornerRadius: Radius.badge).strokeBorder(colors.foreground, lineWidth: 1))
        }
    }
}

/// The one filled card of the screen.
struct Card<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            content
        }
        .padding(Spacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: Radius.card).fill(Palette.surface))
    }
}

/// The main action of the screen.
struct PrimaryButton: View {
    let title: String
    var systemImage: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.s) {
                if let systemImage {
                    Image(systemName: systemImage).accessibilityHidden(true)
                }
                Text(title)
            }
            .font(.button)
            .foregroundStyle(Palette.onMe)
            .frame(maxWidth: .infinity, minHeight: Metrics.buttonHeight)
            .background(RoundedRectangle(cornerRadius: Radius.button).fill(Palette.me))
            .contentShape(RoundedRectangle(cornerRadius: Radius.button))
        }
        .buttonStyle(.plain)
    }
}

/// Secondary action, next to the main one.
struct SecondaryButton: View {
    let title: String
    /// Full width instead of the compact width used next to a primary button.
    var expands = false
    var height: CGFloat = Metrics.buttonHeight
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.button)
                .foregroundStyle(Palette.text)
                .frame(minWidth: Metrics.secondaryButtonWidth, maxWidth: expands ? .infinity : nil, minHeight: height)
                .overlay(RoundedRectangle(cornerRadius: Radius.button).strokeBorder(Palette.border, lineWidth: 1))
                .contentShape(RoundedRectangle(cornerRadius: Radius.button))
        }
        .buttonStyle(.plain)
    }
}

/// The screen hero: a label, a very large time, one line of explanation.
struct HeroTime: View {
    let label: String
    var systemImage: String?
    let time: String
    var detail: String?
    var level: AlertLevel = .normal

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            HStack {
                SectionLabel(text: label, systemImage: systemImage)
                Spacer()
                LevelBadge(level: level)
            }
            Text(time)
                .font(.hero)
                .monospacedDigit()
                .foregroundStyle(Palette.text)
                .padding(.top, Spacing.xs)
            if let detail {
                Text(detail)
                    .font(.detail)
                    .foregroundStyle(Palette.textSecondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// A list row: title, detail, value on the right.
struct ListRow: View {
    let title: String
    var detail: String?
    var trailing: String?
    var systemImage: String?

    var body: some View {
        HStack(spacing: Spacing.m) {
            if let systemImage {
                Image(systemName: systemImage)
                    .foregroundStyle(Palette.textSecondary)
                    .frame(width: Metrics.iconLarge)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(title).font(.text).foregroundStyle(Palette.text)
                if let detail {
                    Text(detail).font(.detail).foregroundStyle(Palette.textSecondary)
                }
            }
            Spacer(minLength: Spacing.s)
            if let trailing {
                Text(trailing)
                    .font(.detail)
                    .monospacedDigit()
                    .foregroundStyle(Palette.textSecondary)
            }
        }
        .frame(minHeight: Metrics.buttonHeight)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Palette.separator).frame(height: 1)
        }
        .accessibilityElement(children: .combine)
    }
}

/// A large rounded tile holding one symbol, at the top of a full-screen step.
struct IconTile: View {
    let systemImage: String

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: Metrics.iconTileSymbol, weight: .light)) // design-ok: symbol size, not text
            .foregroundStyle(Palette.text)
            .frame(width: Metrics.iconTile, height: Metrics.iconTile)
            .background(RoundedRectangle(cornerRadius: Radius.tile).fill(Palette.surfaceRaised))
            .accessibilityHidden(true)
    }
}

/// Progress dots of a multi-step flow.
struct PageDots: View {
    let count: Int
    let current: Int

    var body: some View {
        HStack(spacing: Spacing.s) {
            ForEach(0..<count, id: \.self) { index in
                Capsule()
                    .fill(index == current ? Palette.text : Palette.border)
                    .frame(width: index == current ? Metrics.pageDotActive : Metrics.pageDot, height: Metrics.pageDot)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(String(localized: "Step \(current + 1) of \(count)"))
    }
}

/// A short reassurance line under a step: small icon and secondary text.
struct AssuranceLine: View {
    let systemImage: String
    let text: String

    var body: some View {
        Label(text, systemImage: systemImage)
            .font(.detail)
            .foregroundStyle(Palette.textSecondary)
    }
}

/// A row with a radio mark, for a single choice in a list.
struct SelectionRow: View {
    let title: String
    var detail: String?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.m) {
                Circle()
                    .strokeBorder(isSelected ? Palette.text : Palette.textTertiary, lineWidth: 1.5)
                    .overlay {
                        if isSelected { Circle().fill(Palette.text).padding(Spacing.s / 2 + 2) }
                    }
                    .frame(width: Metrics.selectionMark, height: Metrics.selectionMark)
                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    Text(title).font(.text).foregroundStyle(Palette.text)
                    if let detail {
                        Text(detail).font(.detail).foregroundStyle(Palette.textSecondary)
                    }
                }
                Spacer(minLength: Spacing.s)
            }
            .padding(.vertical, Spacing.s)
            .frame(minHeight: Metrics.buttonHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Layout of a full-screen step: dots, icon, title, text, content, then actions at the bottom.
struct StepScreen<Content: View, Actions: View>: View {
    var step: (current: Int, count: Int)?
    let systemImage: String
    let title: String
    let message: String
    @ViewBuilder var content: Content
    @ViewBuilder var actions: Actions

    var body: some View {
        VStack(spacing: Spacing.xxl) {
            if let step {
                PageDots(count: step.count, current: step.current)
                    .padding(.top, Spacing.s)
            }
            ScrollView {
                VStack(spacing: Spacing.xxl) {
                    IconTile(systemImage: systemImage)
                        .padding(.top, Spacing.xxl * 2)
                    VStack(spacing: Spacing.s) {
                        Text(title)
                            .font(.screenTitle)
                            .foregroundStyle(Palette.text)
                        Text(message)
                            .font(.text)
                            .foregroundStyle(Palette.textSecondary)
                    }
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, Spacing.s)
                    content
                }
            }
            VStack(spacing: Spacing.m) {
                actions
            }
        }
        .padding(.horizontal, Spacing.xl)
        .padding(.bottom, Spacing.l)
        .background(Palette.background)
    }
}

/// A row with a check box, for a choice of several in a list.
struct CheckRow: View {
    let title: String
    var detail: String?
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.m) {
                RoundedRectangle(cornerRadius: Radius.badge)
                    .strokeBorder(isOn ? Palette.me : Palette.textTertiary, lineWidth: 1.5)
                    .background(RoundedRectangle(cornerRadius: Radius.badge).fill(isOn ? Palette.me : .clear))
                    .overlay {
                        if isOn {
                            Image(systemName: "checkmark").font(.label).foregroundStyle(Palette.onMe)
                        }
                    }
                    .frame(width: Metrics.checkbox, height: Metrics.checkbox)
                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    Text(title).font(.text).foregroundStyle(Palette.text)
                    if let detail {
                        Text(detail).font(.detail).foregroundStyle(Palette.textSecondary)
                    }
                }
                Spacer(minLength: Spacing.s)
            }
            .padding(.vertical, Spacing.s)
            .frame(minHeight: Metrics.buttonHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
