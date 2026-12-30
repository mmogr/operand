import Editor
import ExpressionCore
import Keypad
import MathLayout
import SwiftUI

extension KeyDrawing {
    /// The keys drawn in the worksheet's maths font, or `nil` to draw them as
    /// text when it cannot be loaded.
    @MainActor static let worksheet: Self? = MathFont.stixTwo.map { font in
        let setting = KeySetting(font: font)
        return Self(
            letter: {
                switch $1 {
                case .name: font.italic($0, size: 24 * $2)
                case .constant: font.upright($0, size: 24 * $2)
                case .function: font.upright($0, size: KeySetting.function * $2)
                }
            },
            nameWidth: { name in
                name.reduce(0) { $0 + (font.metrics.upright[$1]?.advance ?? 0.5) } * KeySetting.function
            },
            template: { tree in AnyView(TemplateLabel(tree: tree, setting: setting).equatable()) })
    }
}

/// How the maths layout sets a template on a key. A line sets a sign as large
/// as what it acts on and a slot as small as its place makes it. A key has
/// every sign at one size and every slot at another, so the two sizes are given
/// to the layout as its metrics, and no script is smaller than its base.
struct KeySetting {
    /// The size of a letter or a sign, in points.
    static let sign = 22.0
    /// The size of a function's name and of `lim`.
    static let function = 19.0
    /// The size of what stands in a row of its own above or below something:
    /// the `=` and `→` between two slots, and the `d`s of a derivative.
    static let small = 14.0
    /// The size of a radical sign: larger, and its foot is far below its slot.
    static let radical = 18.0
    /// The layout's font size, which makes the box of a slot 7 points by 8.75.
    static let pointSize = 14.0

    let font: MathFont
    let metrics: FontMetrics

    init(font: MathFont) {
        self.font = font
        var metrics = font.metrics
        let sign = Self.sign / Self.pointSize
        for (character, glyph) in font.metrics.upright {
            metrics.upright[character] = glyph.scaled(Self.size(of: String(character)) / Self.pointSize)
        }
        for character in "lim" {
            metrics.upright[character] = font.metrics.upright[character]?.scaled(Self.function / Self.pointSize)
        }
        metrics.italic = metrics.italic.mapValues { $0.scaled(sign) }
        // A key's operators are the size of its letters, not the display form.
        metrics.sum = metrics.upright["Σ"] ?? metrics.sum
        metrics.product = metrics.upright["Π"] ?? metrics.product
        metrics.integral = Self.integral.scaled(sign)
        metrics.constants.scriptScale = 1
        metrics.constants.scriptScriptScale = 1
        // A limit is as near its sign above as below, so a sum is no higher
        // than its key.
        metrics.constants.upperLimitBaselineRiseMin = metrics.constants.upperLimitGapMin
        metrics.constants.axisHeight *= sign
        metrics.constants.superscriptShiftUp *= sign
        metrics.constants.superscriptBaselineDropMax *= sign
        metrics.constants.subscriptShiftDown *= sign
        self.metrics = metrics
    }

    /// The ordinary ∫ of STIX Two Math in ems, which `FontMetrics` leaves out,
    /// as a line has the display form alone.
    private static let integral = GlyphMetrics(advance: 0.684, ascent: 0.727, descent: 0.226)

    /// The size `text` is set at on a key, in points.
    static func size(of text: String) -> Double {
        switch text {
        case "=", "→", "d": small
        case "√": radical
        case "lim": function
        default: sign
        }
    }
}

extension GlyphMetrics {
    fileprivate func scaled(_ scale: Double) -> Self {
        Self(advance: advance * scale, ascent: ascent * scale, descent: descent * scale)
    }
}

extension Delimiter {
    fileprivate var sign: Character {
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

extension LargeOperator {
    /// The operator at the size of a letter.
    fileprivate var letter: String {
        switch self {
        case .sum: "Σ"
        case .product: "Π"
        case .integral: "∫"
        }
    }
}

/// A template as a key shows it: without what follows its sign, the body of an
/// integral or a sum, which every such template has and none is told by.
struct KeyFace {
    let pieces: [Piece]
    /// What the pieces fill, in ems of the layout.
    let frame: Rect
    /// The points in an em: what was asked for, or less if that is too large
    /// for the key.
    let pointSize: Double

    init(_ tree: ExpressionTree, _ setting: KeySetting, in room: CGSize, pointSize: Double) {
        let layout = MathLayout.Layout(tree, metrics: setting.metrics)
        let body = layout.boxes.first { box in
            switch box.content {
            case .slot(.slot(.body, _)), .slot(.slot(.integrand, _)): true
            default: false
            }
        }
        pieces = layout.pieces.filter { $0.frame.left < body?.frame.left ?? .infinity }
        frame = Self.frame(pieces)
        self.pointSize = min(pointSize, room.width / frame.width, room.height / frame.height)
    }

    private static func frame(_ pieces: [Piece]) -> Rect {
        let (left, top) = (pieces.map(\.frame.left).min() ?? 0, pieces.map(\.frame.top).min() ?? 0)
        return Rect(
            left: left, top: top, width: (pieces.map(\.frame.right).max() ?? 0) - left,
            height: (pieces.map(\.frame.bottom).max() ?? 0) - top)
    }
}

/// A template on its key, drawn from its `KeyFace`. It is equatable so that a
/// press, which draws the keypad again, does not lay out the templates again.
struct TemplateLabel: View, Equatable {
    /// What is left clear between the template and the key's edges.
    static let margin = CGSize(width: 5, height: 3)

    let tree: ExpressionTree
    let setting: KeySetting
    @ScaledMetric(relativeTo: .title3) private var pointSize = KeySetting.pointSize

    init(tree: ExpressionTree, setting: KeySetting) {
        self.tree = tree
        self.setting = setting
    }

    nonisolated static func == (one: Self, other: Self) -> Bool { one.tree == other.tree }

    var body: some View {
        Canvas { context, size in
            let face = KeyFace(tree, setting, in: size, pointSize: pointSize)
            context.translateBy(
                x: size.width / 2 - (face.frame.left + face.frame.width / 2) * face.pointSize,
                y: size.height / 2 - (face.frame.top + face.frame.height / 2) * face.pointSize)
            for piece in face.pieces { draw(piece, pointSize: face.pointSize, in: context) }
        }
        .padding(.horizontal, Self.margin.width)
        .padding(.vertical, Self.margin.height)
        // The key has the touches, and its name in the table is what it reads.
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func draw(_ piece: Piece, pointSize: Double, in context: GraphicsContext) {
        let frame = CGRect(
            x: piece.frame.left * pointSize, y: piece.frame.top * pointSize, width: piece.frame.width * pointSize,
            height: piece.frame.height * pointSize)
        /// Sets `text` at `size` with its baseline at `baseline`.
        func set(
            _ text: String, _ style: GlyphStyle = .upright, size: Double, left: Double, baseline: Double,
            in context: GraphicsContext
        ) {
            let font = setting.font
            let glyphs = context.resolve(
                style == .italic ? font.italic(text, size: size) : font.upright(text, size: size))
            let ascent = glyphs.firstBaseline(in: CGSize(width: 1000, height: 1000))
            context.draw(glyphs, at: CGPoint(x: left, y: baseline - ascent), anchor: .topLeading)
        }
        /// Sets `sign` at its own width and as high as `frame`, as a line does.
        func grow(_ sign: Character) {
            guard let glyph = setting.font.metrics.upright[sign] else { return }
            let size = frame.width / glyph.advance
            var context = context
            context.translateBy(x: frame.minX, y: frame.minY)
            context.scaleBy(x: 1, y: frame.height / (glyph.ascent + glyph.descent) / size)
            set(String(sign), size: size, left: 0, baseline: glyph.ascent * size, in: context)
        }
        // More or less than 1 as the text is larger or the key is too small.
        let scale = pointSize / KeySetting.pointSize
        switch piece.kind {
        case .text(let text, let style):
            set(
                text, style, size: KeySetting.size(of: text) * scale, left: frame.minX,
                baseline: piece.baseline * pointSize, in: context)
        case .largeOperator(let sign):
            set(
                sign.letter, size: KeySetting.sign * scale, left: frame.minX,
                baseline: piece.baseline * pointSize, in: context)
        case .rule: context.fill(Path(frame), with: .foreground)
        case .radicalSign: grow("√")
        case .delimiter(let delimiter): grow(delimiter.sign)
        case .emptySlot:
            context.stroke(
                Path(roundedRect: frame.insetBy(dx: 0.5, dy: 0.5), cornerRadius: 1), with: .foreground, lineWidth: 1)
        }
    }
}
