import SwiftUI

/// Letters as the worksheet draws a name: each in its mathematical italic
/// form (`GlyphRepertoire.italic(_:)`), in STIX Two Math. A key that types
/// a letter shows it so, beside the upright `×`, so the two are not taken
/// for each other.
extension MathFont {
    /// `letters` in the worksheet's maths italic, at `size` points.
    public func italic(_ letters: String, size: Double) -> Text {
        Text(Self.italicForm(letters)).font(Font(CTFontCreateCopyWithAttributes(font, size, nil, nil)))
    }

    /// `letters` with each Latin or Greek letter in its mathematical italic
    /// form, and anything else as it is.
    public static func italicForm(_ letters: String) -> String {
        String(letters.map(GlyphRepertoire.italic))
    }
}
