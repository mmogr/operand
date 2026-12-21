import ExpressionCore
import MathLayout
import SwiftUI

/// An expression drawn from its layout in STIX Two Math, with the caret at
/// `cursor` when there is one, at `pointSize` scaled by the reader's text
/// size (Dynamic Type). A tap
/// sends the place nearest it to `onTap`. It draws what `Drawing` works out
/// and holds no rule of its own; if the bundled font cannot be loaded it
/// says so in words where the expression would be.
///
/// It gives no accessibility value yet: the spoken form it is to read
/// (issue #73) is not built.
public struct ExpressionView: View {
    let tree: ExpressionTree
    let cursor: Cursor?
    let onTap: ((Cursor) -> Void)?
    /// The line's font size in points at the default text size.
    let pointSize: Double
    /// How far the reader's text size scales the line: 1 at the default.
    @ScaledMetric(relativeTo: .title2) private var textScale = 1.0

    public init(
        _ tree: ExpressionTree, cursor: Cursor? = nil, pointSize: Double = 24, onTap: ((Cursor) -> Void)? = nil
    ) {
        self.tree = tree
        self.cursor = cursor
        self.pointSize = pointSize
        self.onTap = onTap
    }

    private var fontSize: Double { pointSize * textScale }

    /// The spec's amber, the one accent: the caret's colour.
    static let amber = Color(red: 0xFF / 255, green: 0xB5 / 255, blue: 0x47 / 255)

    public var body: some View {
        if let font = MathFont.stixTwo {
            let layout = MathLayout.Layout(tree, metrics: font.metrics)
            let drawing = Drawing(layout, font: font, fontSize: fontSize)
            let caret = cursor.flatMap { Self.caret(layout.caret(at: $0), fontSize: fontSize) }
            Canvas { context, _ in
                context.fill(drawing.ink, with: .foreground)
                context.stroke(drawing.outlines, with: .style(.secondary), lineWidth: drawing.outlineWidth)
                if let caret { context.fill(Path(caret), with: .color(Self.amber)) }
            }
            .frame(width: drawing.size.width, height: drawing.size.height)
            .contentShape(Rectangle())
            .onTapGesture { location in
                onTap?(Self.place(at: location, in: layout, fontSize: fontSize))
            }
        } else {
            Text("The maths font could not be loaded, so the expression cannot be drawn.")
                .foregroundStyle(.secondary)
        }
    }

    /// The place nearest a point in the view, given in points.
    nonisolated static func place(at point: CGPoint, in layout: MathLayout.Layout, fontSize: Double) -> Cursor {
        layout.cursor(nearest: Point(across: point.x / fontSize, down: point.y / fontSize))
    }

    /// The rectangle a caret is drawn as, in points: a twelfth of an em
    /// wide, or `nil` for no caret.
    nonisolated static func caret(_ caret: Caret?, fontSize: Double) -> CGRect? {
        caret.map {
            let width = fontSize / 12
            return CGRect(
                x: $0.across * fontSize - width / 2, y: $0.top * fontSize, width: width,
                height: ($0.bottom - $0.top) * fontSize)
        }
    }
}

#Preview {
    let nodes = [
        Node(id: NodeID(1), kind: .digit(Digit(1)!)), Node(id: NodeID(2), kind: .plus),
        Node(
            id: NodeID(5),
            kind: .fraction(
                numerator: Slot([Node(id: NodeID(3), kind: .name(Name("x")!))]),
                denominator: Slot([Node(id: NodeID(4), kind: .digit(Digit(2)!))]))),
    ]
    if let tree = try? ExpressionTree(root: Slot(nodes)) {
        ExpressionView(tree, cursor: Cursor(slot: .slot(.numerator, template: NodeID(5)), offset: 1)).padding()
    }
}
