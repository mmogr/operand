import CoreText
import MathLayout
import SwiftUI

/// A layout as paths in points, at a font size: what the expression view
/// fills and strokes, worked out apart from the view so a test can read it.
///
/// Glyphs are the font's outlines, set on their baselines. A big operator
/// is its display form. A bracket or a bar is its ordinary glyph stretched
/// to its frame's height, not a variant or an assembly the font also holds, and
/// a tall brace grows by its stems (`lengthened`).
/// A radical sign is drawn as a stroke the radical's rule thickness wide,
/// filling its frame and meeting the rule. An empty slot is the outline of
/// its box.
struct Drawing {
    /// What is filled: glyphs, rules and radical signs.
    private(set) var ink = Path()
    /// What is stroked, `outlineWidth` wide: the boxes of empty slots.
    private(set) var outlines = Path()
    let outlineWidth: Double
    let size: CGSize
    /// How far the line's baseline is below the top.
    let baseline: Double

    init(_ layout: MathLayout.Layout, font: MathFont, fontSize: Double) {
        let frame = layout.boxes.first?.frame ?? Rect(left: 0, top: 0, width: 0, height: 0)
        size = CGSize(width: frame.width * fontSize, height: frame.height * fontSize)
        baseline = ((layout.boxes.first?.baseline ?? 0) - frame.top) * fontSize
        outlineWidth = max(1, font.table.constants.fractionRuleThickness * fontSize)
        for piece in layout.pieces {
            add(piece, font: font, fontSize: fontSize)
        }
    }

    private mutating func add(_ piece: Piece, font: MathFont, fontSize: Double) {
        let frame = CGRect(
            x: piece.frame.left * fontSize, y: piece.frame.top * fontSize, width: piece.frame.width * fontSize,
            height: piece.frame.height * fontSize)
        let scale = piece.size * fontSize / font.unitsPerEm
        switch piece.kind {
        case .text(let text, let style):
            var pen = frame.minX
            for character in text {
                if let glyph = font.glyph(character, style) {
                    let transform = CGAffineTransform(
                        a: scale, b: 0, c: 0, d: -scale, tx: pen, ty: piece.baseline * fontSize)
                    glyphPath(font, glyph, transform) { ink.addPath(Path($0)) }
                }
                pen += font.metrics.measure(character, style).advance * piece.size * fontSize
            }
        case .rule: ink.addRect(frame)
        case .radicalSign:
            ink.addPath(Self.radical(in: frame, width: font.table.constants.radicalRuleThickness * fontSize))
        case .delimiter(let delimiter): stretch(font, delimiter, into: frame, scale: scale)
        case .largeOperator(let sign):
            if let glyph = font.displayGlyphs[sign] {
                let transform = CGAffineTransform(
                    a: scale, b: 0, c: 0, d: -scale, tx: frame.minX, ty: piece.baseline * fontSize)
                glyphPath(font, glyph, transform) { ink.addPath(Path($0)) }
            }
        case .emptySlot:
            outlines.addRoundedRect(
                in: frame.insetBy(dx: outlineWidth / 2, dy: outlineWidth / 2),
                cornerSize: CGSize(width: outlineWidth, height: outlineWidth))
        }
    }

    /// The bracket or bar's glyph at its natural width, its ink stretched
    /// to the frame's height.
    private mutating func stretch(_ font: MathFont, _ delimiter: Delimiter, into frame: CGRect, scale: Double) {
        guard let glyph = font.glyph(delimiter.glyphCharacter, .upright) else { return }
        glyphPath(font, glyph, .identity) { outline in
            let ink = outline.boundingBox
            guard ink.height > 0 else { return }
            let vertical = frame.height / ink.height
            let transform = CGAffineTransform(
                a: scale, b: 0, c: 0, d: -vertical, tx: frame.minX, ty: frame.minY + ink.maxY * vertical)
            let most = scale * Self.mostStretched
            if case .openBrace = delimiter, vertical > most {
                self.ink.addPath(Self.lengthened(Path(outline), of: ink, by: vertical / most), transform: transform)
            } else {
                self.ink.addPath(Path(outline), transform: transform)
            }
        }
    }

    /// How many times its own height a brace is stretched whole. Past that its
    /// point and its two ends would be drawn out into spikes.
    static let mostStretched = 3.0

    /// A brace whose point and ends are `1 / share` of their height once the whole
    /// is stretched, and the two stems between them longer by what that leaves: the
    /// outer quarters of `ink` keep to its ends, and the rest to its middle.
    static func lengthened(_ brace: Path, of ink: CGRect, by share: Double) -> Path {
        func moved(_ point: CGPoint) -> CGPoint {
            let place = (point.y - ink.minY) / ink.height
            let held = place < 0.25 ? 0.0 : place > 0.75 ? 1.0 : 0.5
            return CGPoint(x: point.x, y: ink.minY + (held + (place - held) / share) * ink.height)
        }
        var path = Path()
        brace.forEach { element in
            switch element {
            case .move(let end): path.move(to: moved(end))
            case .line(let end): path.addLine(to: moved(end))
            case .quadCurve(let end, let control): path.addQuadCurve(to: moved(end), control: moved(control))
            case .curve(let end, let first, let second):
                path.addCurve(to: moved(end), control1: moved(first), control2: moved(second))
            case .closeSubpath: path.closeSubpath()
            }
        }
        return path
    }

    /// A radical sign filling `frame`: a short rise, a long stroke down to
    /// the foot, and a stroke up to the frame's top right, `width` wide and
    /// joined round, so no corner reaches out of the frame.
    static func radical(in frame: CGRect, width: Double) -> Path {
        var stroke = Path()
        stroke.move(to: CGPoint(x: frame.minX + frame.width * 0.05, y: frame.minY + frame.height * 0.62))
        stroke.addLine(to: CGPoint(x: frame.minX + frame.width * 0.25, y: frame.minY + frame.height * 0.55))
        stroke.addLine(to: CGPoint(x: frame.minX + frame.width * 0.5, y: frame.maxY - width / 2))
        stroke.addLine(to: CGPoint(x: frame.maxX, y: frame.minY + width / 2))
        return stroke.strokedPath(StrokeStyle(lineWidth: width, lineJoin: .round))
    }

    /// Calls `use` with the outline of `glyph`, transformed, if it has one.
    private func glyphPath(
        _ font: MathFont, _ glyph: CGGlyph, _ transform: CGAffineTransform, _ use: (CGPath) -> Void
    ) {
        var transform = transform
        if let outline = CTFontCreatePathForGlyph(font.font, glyph, &transform) { use(outline) }
    }
}

extension Delimiter {
    /// The character the delimiter's glyph is drawn from.
    var glyphCharacter: Character {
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

extension FontMetrics {
    /// The metrics of `character` in `style`, as layout measured it.
    func measure(_ character: Character, _ style: GlyphStyle) -> GlyphMetrics {
        (style == .italic ? italic : upright)[character] ?? fallback
    }
}
