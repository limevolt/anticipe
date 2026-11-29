import SwiftUI

/// The five Anticipe sizes (64 / 28 / 20 / 17 / 15), Outfit typeface.
/// They follow the text size chosen in the iOS settings.
extension Font {
    /// The screen hero: a time, a number.
    static let hero = Font.custom("Outfit-Medium", size: 64, relativeTo: .largeTitle)
    /// Screen title.
    static let screenTitle = Font.custom("Outfit-SemiBold", size: 28, relativeTo: .title)
    /// Card title.
    static let cardTitle = Font.custom("Outfit-SemiBold", size: 20, relativeTo: .title3)
    /// Body text.
    static let text = Font.custom("Outfit-Regular", size: 17, relativeTo: .body)
    /// Button text.
    static let button = Font.custom("Outfit-SemiBold", size: 17, relativeTo: .body)
    /// Section label, badge.
    static let label = Font.custom("Outfit-SemiBold", size: 15, relativeTo: .subheadline)
    /// Detail under a title.
    static let detail = Font.custom("Outfit-Regular", size: 15, relativeTo: .subheadline)
    /// "You" / "Her" chip.
    static let chip = Font.custom("Outfit-Medium", size: 15, relativeTo: .subheadline)
}
