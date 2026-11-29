import SwiftUI

/// Les cinq tailles d'Anticipe (64 / 28 / 20 / 17 / 15), police Outfit.
/// Elles suivent la taille de texte choisie dans les réglages d'iOS.
extension Font {
    /// Le héros de l'écran : une heure, un chiffre.
    static let hero = Font.custom("Outfit-Medium", size: 64, relativeTo: .largeTitle)
    /// Titre d'écran.
    static let screenTitle = Font.custom("Outfit-SemiBold", size: 28, relativeTo: .title)
    /// Titre de carte.
    static let cardTitle = Font.custom("Outfit-SemiBold", size: 20, relativeTo: .title3)
    /// Texte courant.
    static let text = Font.custom("Outfit-Regular", size: 17, relativeTo: .body)
    /// Texte de bouton.
    static let button = Font.custom("Outfit-SemiBold", size: 17, relativeTo: .body)
    /// Étiquette de section, badge.
    static let label = Font.custom("Outfit-SemiBold", size: 15, relativeTo: .subheadline)
    /// Détail sous un titre.
    static let detail = Font.custom("Outfit-Regular", size: 15, relativeTo: .subheadline)
    /// Pastille « Toi » / « Elle ».
    static let chip = Font.custom("Outfit-Medium", size: 15, relativeTo: .subheadline)
}
