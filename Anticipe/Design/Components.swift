import SwiftUI
import AnticipeEngine

// Composants partagés. Un élément d'interface s'écrit ici une seule fois, puis se réutilise.

/// Étiquette de section : petite icône et texte secondaire.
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
    /// Le mot affiché : la couleur ne porte jamais le sens seule.
    var label: String {
        switch self {
        case .me: "Toi"
        case .partner: "Elle"
        }
    }

    var color: Color {
        switch self {
        case .me: Palette.me
        case .partner: Palette.partner
        }
    }

    /// Fond d'une pastille mise en avant. La maquette n'en définit que pour « Toi ».
    var fill: Color {
        switch self {
        case .me: Palette.meFill
        case .partner: .clear
        }
    }
}

/// Pastille « Toi » ou « Elle ».
struct PersonChip: View {
    let person: Person
    /// Mise en avant (pleine) : ex. « Toi seul ».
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
        case .normal: "Normal"
        case .urgent: "Urgent"
        case .alarm: "Alarme"
        }
    }

    var systemImage: String {
        switch self {
        case .normal: "bell"
        case .urgent: "bell.badge"
        case .alarm: "alarm"
        }
    }

    /// Ambre pour Urgent, framboise pour Alarme, rien d'autre.
    var colors: (foreground: Color, fill: Color)? {
        switch self {
        case .normal: nil
        case .urgent: (Palette.urgent, Palette.urgentFill)
        case .alarm: (Palette.alarm, Palette.alarmFill)
        }
    }
}

/// Badge de niveau, affiché seulement pour Urgent et Alarme.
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

/// La seule carte pleine de l'écran.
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

/// L'action principale de l'écran.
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

/// Action secondaire, à côté de l'action principale.
struct SecondaryButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.button)
                .foregroundStyle(Palette.text)
                .frame(minWidth: Metrics.secondaryButtonWidth, minHeight: Metrics.buttonHeight)
                .overlay(RoundedRectangle(cornerRadius: Radius.button).strokeBorder(Palette.border, lineWidth: 1))
                .contentShape(RoundedRectangle(cornerRadius: Radius.button))
        }
        .buttonStyle(.plain)
    }
}

/// Le héros de l'écran : une étiquette, une heure en très grand, une ligne d'explication.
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

/// Une ligne de liste : titre, détail, valeur à droite.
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
