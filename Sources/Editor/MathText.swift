import SwiftUI

/// Letters as the worksheet draws a name: each in its mathematical italic
/// form (`GlyphRepertoire.italic(_:)`), in STIX Two Math. A key that types
/// a letter shows it so, beside the upright `×` and the upright constants
/// e and i, so none is taken for another.
extension MathFont {
    /// `letters` in the worksheet's maths italic, at `size` points.
    public func italic(_ letters: String, size: Double) -> Text {
        Text(Self.italicForm(letters)).font(Font(CTFontCreateCopyWithAttributes(font, size, nil, nil)))
    }

    /// `signs` upright, as the worksheet draws a constant, at `size` points.
    public func upright(_ signs: String, size: Double) -> Text {
        Text(signs).font(Font(CTFontCreateCopyWithAttributes(font, size, nil, nil)))
    }

    /// `letters` with each Latin or Greek letter in its mathematical italic
    /// form, and anything else as it is.
    public static func italicForm(_ letters: String) -> String {
        String(letters.map(GlyphRepertoire.italic))
    }
}
