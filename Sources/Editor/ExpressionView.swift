import ExpressionCore
import MathLayout
import SwiftUI

/// An expression drawn from its layout in STIX Two Math, at a size that
/// follows Dynamic Type. It draws what `Drawing` works out and holds no rule
/// of its own; without the bundled font it draws nothing.
///
/// It gives no accessibility value yet: the spoken form it is to read
/// (issue #73) is not built.
public struct ExpressionView: View {
    let tree: ExpressionTree
    /// The line's font size in points, scaled with the reader's text size.
    @ScaledMetric(relativeTo: .title2) private var fontSize = 24.0

    public init(_ tree: ExpressionTree) {
        self.tree = tree
    }

    public var body: some View {
        if let font = MathFont.stixTwo {
            let drawing = Drawing(MathLayout.Layout(tree, metrics: font.metrics), font: font, fontSize: fontSize)
            Canvas { context, _ in
                context.fill(drawing.ink, with: .foreground)
                context.stroke(drawing.outlines, with: .style(.secondary), lineWidth: drawing.outlineWidth)
            }
            .frame(width: drawing.size.width, height: drawing.size.height)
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
        ExpressionView(tree).padding()
    }
}
