/// One thing to draw, at its place: the leaves of a layout. A view draws
/// each piece as it is and works nothing out.
public struct Piece: Hashable, Sendable {
    public let kind: PieceKind
    /// Where it is drawn. A text's frame is its ink; a grown sign or bracket
    /// fills its frame.
    public let frame: Rect
    /// The y of the baseline a text or a big operator is set on.
    public let baseline: Double
    /// The size it is set at, as a fraction of the line's font size: 1, or
    /// a script's size, never below the script-of-a-script size.
    public let size: Double
    /// The index in `Layout.boxes` of the slot or node it is part of.
    public let box: Int
}

/// What a piece is.
public enum PieceKind: Hashable, Sendable {
    /// A run of glyphs, set from the frame's left on the baseline.
    case text(String, GlyphStyle)
    /// A filled rectangle: a fraction's rule, or a radical's.
    case rule
    /// A radical sign, grown to fill its frame, which ends at the top of the
    /// radical's rule.
    case radicalSign
    /// A bracket or a bar, grown to its frame's height about the maths axis.
    case delimiter(Delimiter)
    /// A big operator, in its display form at the piece's size.
    case largeOperator(LargeOperator)
    /// The box an empty slot is drawn as.
    case emptySlot
}

/// A delimiter that grows with what it holds.
public enum Delimiter: Hashable, Sendable {
    /// `(`
    case open
    /// `)`
    case close
    /// `|`, on either side of an absolute value.
    case bar
    /// `[`, before a matrix.
    case openSquare
    /// `]`, after a matrix.
    case closeSquare
    /// `{`, before a system's rows.
    case openBrace

    var glyph: String {
        switch self {
        case .open: "("
        case .close: ")"
        case .bar: "|"
        case .openSquare: "["
        case .closeSquare: "]"
        case .openBrace: "{"
        }
    }
}

/// A big operator, drawn from the font's display form.
public enum LargeOperator: Hashable, Sendable {
    case sum
    case product
    case integral

    func metrics(_ font: FontMetrics) -> GlyphMetrics {
        switch self {
        case .sum: font.sum
        case .product: font.product
        case .integral: font.integral
        }
    }
}
