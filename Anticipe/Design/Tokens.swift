import SwiftUI

/// Couleurs d'Anticipe. Sombre, calme ; chaque accent a un seul sens.
/// - pervenche = « Toi », sable = « Elle » (toujours avec le mot, jamais la couleur seule) ;
/// - ambre = Urgent uniquement, framboise = Alarme uniquement.
enum Palette {
    static let background = Color(hex: 0x0E1218)
    static let surface = Color(hex: 0x171C24)
    static let separator = Color(hex: 0x1C222B)
    static let border = Color(hex: 0x2E3542)

    static let text = Color(hex: 0xF3F0EA)
    static let textSecondary = Color(hex: 0xA3ABB8)
    static let textTertiary = Color(hex: 0x6E7889)

    static let me = Color(hex: 0xA9B8FF)
    static let meFill = Color(hex: 0x1C2340)
    static let onMe = Color(hex: 0x141B3D)
    static let partner = Color(hex: 0xE6CFA8)

    static let urgent = Color(hex: 0xFF9F4A)
    static let urgentFill = Color(hex: 0x2B1C10)
    static let alarm = Color(hex: 0xFF5F6D)
    static let alarmFill = Color(hex: 0x2E1513)
}

/// Espacements (multiples de 4).
enum Spacing {
    static let xxs: CGFloat = 2
    static let xs: CGFloat = 4
    static let s: CGFloat = 8
    static let m: CGFloat = 12
    static let l: CGFloat = 16
    static let xl: CGFloat = 20
    static let xxl: CGFloat = 24
}

/// Rayons des coins.
enum Radius {
    static let badge: CGFloat = 8
    static let chip: CGFloat = 14
    static let button: CGFloat = 16
    static let card: CGFloat = 24
}

/// Tailles fixes de l'interface.
enum Metrics {
    /// Cible tactile minimale.
    static let minTarget: CGFloat = 44
    static let buttonHeight: CGFloat = 52
    static let badgeHeight: CGFloat = 28
    static let secondaryButtonWidth: CGFloat = 128
    static let iconSmall: CGFloat = 14
    static let iconMedium: CGFloat = 16
    static let iconLarge: CGFloat = 20
}

extension Color {
    /// Couleur à partir d'un code hexadécimal 0xRRGGBB. Réservé à ce fichier.
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: 1
        )
    }
}
