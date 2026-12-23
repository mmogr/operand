import ExpressionCore

/// A slot or a node laid out on its own: its size about its baseline, where
/// each of its children goes, and what it draws itself, all measured from
/// the left end of its baseline, down being positive.
struct Fragment {
    var width: Double
    var ascent: Double
    var descent: Double
    /// Where each child's baseline starts, in the order of the item's
    /// children.
    var offsets: [Offset]
    var pieces: [LocalPiece]

    var extent: Extent { Extent(width: width, ascent: ascent, descent: descent) }
}

/// A distance across and down.
struct Offset {
    var across: Double
    var down: Double
}

/// A width, and a height above and below a baseline.
struct Extent {
    var width: Double
    var ascent: Double
    var descent: Double

    /// This extent at `scale` times its size.
    func scaled(_ scale: Double) -> Extent {
        Extent(width: width * scale, ascent: ascent * scale, descent: descent * scale)
    }
}

extension GlyphMetrics {
    /// The glyph's extent at `size`.
    func extent(_ size: Double) -> Extent {
        Extent(width: advance, ascent: ascent, descent: descent).scaled(size)
    }
}

/// A piece placed in a fragment, before the fragment is placed.
struct LocalPiece {
    var kind: PieceKind
    var frame: Rect
    var baseline: Double
    var size: Double
}

/// Builds a template's fragment: slots and pieces placed by the left end of
/// their baseline and its rise above the template's, the extent growing to
/// hold each.
struct Assembly {
    let font: FontMetrics
    let size: Double
    private(set) var width = 0.0
    private(set) var ascent = 0.0
    private(set) var descent = 0.0
    private var offsets: [SlotRole: Offset] = [:]
    private var pieces: [LocalPiece] = []

    init(font: FontMetrics, size: Double) {
        self.font = font
        self.size = size
    }

    var constants: MathConstants { font.constants }
    var axis: Double { constants.axisHeight * size }

    /// Grows the extent to hold a box from `left`, `extent.width` wide,
    /// whose baseline rises `rise` above the template's.
    mutating func hold(_ extent: Extent, at left: Double, rise: Double) {
        width = max(width, left + extent.width)
        ascent = max(ascent, rise + extent.ascent)
        descent = max(descent, extent.descent - rise)
    }

    /// Widens the template to `width`, as for space kept after it.
    mutating func widen(to width: Double) {
        self.width = max(self.width, width)
    }

    mutating func slot(_ role: SlotRole, _ extent: Extent, at left: Double, rise: Double = 0) {
        offsets[role] = Offset(across: left, down: -rise)
        hold(extent, at: left, rise: rise)
    }

    /// Sets `text` from `left` on a baseline risen `rise`, at `scale` times
    /// the template's size, and gives its advance.
    @discardableResult
    mutating func text(
        _ text: String, _ style: GlyphStyle, at left: Double, rise: Double = 0, scale: Double = 1
    ) -> Double {
        let size = self.size * scale
        let extent = font.measure(text, style).extent(size)
        draw(.text(text, style), extent, at: left, rise: rise, size: size)
        return extent.width
    }

    /// Draws a piece `extent` in size from `left`, on a baseline risen
    /// `rise`.
    mutating func draw(_ kind: PieceKind, _ extent: Extent, at left: Double, rise: Double, size: Double? = nil) {
        let frame = Rect(
            left: left, top: -rise - extent.ascent, width: extent.width, height: extent.ascent + extent.descent)
        pieces.append(LocalPiece(kind: kind, frame: frame, baseline: -rise, size: size ?? self.size))
        hold(extent, at: left, rise: rise)
    }

    /// Draws a delimiter from `left`, grown to cover `content`, centred on
    /// the axis and never shorter than its glyph, and gives its width.
    @discardableResult
    mutating func delimiter(_ delimiter: Delimiter, covering content: Extent, at left: Double) -> Double {
        let glyph = font.measure(delimiter.glyph, .upright)
        let half = max(content.ascent - axis, content.descent + axis, (glyph.ascent + glyph.descent) * size / 2)
        let extent = Extent(width: glyph.advance * size, ascent: axis + half, descent: half - axis)
        draw(.delimiter(delimiter), extent, at: left, rise: 0)
        return extent.width
    }

    /// Places the slot of `role` from `left`, between brackets when
    /// `bracketed`, and gives the width taken.
    mutating func slot(_ role: SlotRole, _ extent: Extent, at left: Double, bracketed: Bool) -> Double {
        guard bracketed else {
            slot(role, extent, at: left)
            return extent.width
        }
        let open = delimiter(.open, covering: extent, at: left)
        slot(role, extent, at: left + open)
        let close = delimiter(.close, covering: extent, at: left + open + extent.width)
        return open + extent.width + close
    }

    /// The fragment, with its children's offsets in the order of `roles`.
    func fragment(_ roles: [SlotRole]) -> Fragment {
        Fragment(
            width: width, ascent: ascent, descent: descent,
            offsets: roles.map { offsets[$0] ?? Offset(across: 0, down: 0) }, pieces: pieces)
    }
}

extension Fragment {
    /// The fragment with ≈ before it, spaced as a relation is.
    func markedRounded(in style: Style, font: FontMetrics) -> Fragment {
        var assembly = Assembly(font: font, size: style.size(font.constants))
        let shift = assembly.text("≈", .upright, at: 0) + Row.space(.relation, .ordinary, style: style) * assembly.size
        let mark = assembly.fragment([])
        return Fragment(
            width: shift + width, ascent: max(ascent, mark.ascent), descent: max(descent, mark.descent),
            offsets: offsets.map { Offset(across: $0.across + shift, down: $0.down) },
            pieces: mark.pieces
                + pieces.map {
                    LocalPiece(
                        kind: $0.kind, frame: $0.frame.moved(across: shift, down: 0), baseline: $0.baseline,
                        size: $0.size)
                })
    }
}
