import ExpressionCore
import MathLayout
import SwiftUI

/// An expression drawn from its layout in STIX Two Math, with the caret at
/// `cursor` when there is one, the run `selection` names behind a tinted
/// frame when there is one, the run `mark` names, a part that does not
/// read, underlined with a dashed amber rule when there is one, at `pointSize` scaled by the reader's text
/// size (Dynamic Type). A tap sends the place nearest it to `onTap`, and a
/// double tap, or a long press, to `onDoubleTap`; a drag across it, mostly
/// sideways, or one after a long press, sends the places nearest where it
/// began and where it is to `onDrag` as it goes. With `lifted`, a long press
/// lifts the expression as that instead, to be dropped elsewhere. It draws what `Drawing`
/// works out and holds no rule of its own; if the
/// bundled font cannot be loaded it says so in words where the expression
/// would be.
///
/// VoiceOver reads it as one element: its value is the expression's spoken
/// form, and where the cursor is follows as custom content of high
/// importance, which VoiceOver speaks straight after the value and lists in
/// its More Content rotor.
public struct ExpressionView: View {
    let tree: ExpressionTree
    let cursor: Cursor?
    let selection: Selection?
    let mark: Selection?
    let onTap: ((Cursor) -> Void)?
    let onDoubleTap: ((Cursor) -> Void)?
    let onDrag: ((Cursor, Cursor) -> Void)?
    let lifted: LiftedLine?
    /// While a long press or a drag selects, what a long press lifted when it
    /// began. So the selection changing under the finger, to the whole line
    /// or from it, does not end the touch or turn it into a lift.
    @GestureState private var touch: Touch?

    private struct Touch {
        let lifted: LiftedLine?
    }
    /// The line's font size in points at the default text size.
    let pointSize: Double
    /// How far the reader's text size scales the line: 1 at the default.
    @ScaledMetric(relativeTo: .title2) private var textScale = 1.0

    public init(
        _ tree: ExpressionTree, cursor: Cursor? = nil, selection: Selection? = nil, mark: Selection? = nil,
        pointSize: Double = 24, lifted: LiftedLine? = nil, onDoubleTap: ((Cursor) -> Void)? = nil,
        onDrag: ((Cursor, Cursor) -> Void)? = nil,
        onTap: ((Cursor) -> Void)? = nil
    ) {
        self.tree = tree
        self.cursor = cursor
        self.selection = selection
        self.mark = mark
        self.pointSize = pointSize
        self.onDoubleTap = onDoubleTap
        self.onDrag = onDrag
        self.lifted = lifted
        self.onTap = onTap
    }

    /// How long a press is held before it selects.
    static let longPress = 0.4
    /// How far a drag goes before it selects, in points.
    static let dragStart = 12.0

    private var fontSize: Double { pointSize * textScale }

    /// The spec's amber, the one accent: the caret's colour.
    static let amber = Color(red: 0xFF / 255, green: 0xB5 / 255, blue: 0x47 / 255)

    public var body: some View {
        if let font = MathFont.stixTwo {
            let layout = MathLayout.Layout(tree, metrics: font.metrics)
            let drawing = Drawing(layout, font: font, fontSize: fontSize)
            let caret = cursor.flatMap { Self.caret(layout.caret(at: $0), fontSize: fontSize) }
            let selected = selection.flatMap {
                Self.selectionFrame($0, in: tree, layout: layout, fontSize: fontSize)
            }
            let lifted = if let touch { touch.lifted } else { lifted }
            let marked = mark.flatMap { Self.underline($0, in: tree, layout: layout, fontSize: fontSize) }
            Canvas { context, _ in
                if let marked {
                    context.stroke(
                        marked, with: .color(Self.amber),
                        style: StrokeStyle(lineWidth: max(1, fontSize / 16), dash: [fontSize / 8, fontSize / 12]))
                }
                if let selected {
                    let frame = Path(roundedRect: selected, cornerRadius: fontSize / 8)
                    context.fill(frame, with: .color(Self.amber.opacity(0.22)))
                    context.stroke(frame, with: .color(Self.amber), lineWidth: max(1, fontSize / 24))
                }
                context.fill(drawing.ink, with: .foreground)
                context.stroke(drawing.outlines, with: .style(.secondary), lineWidth: drawing.outlineWidth)
                if let caret { context.fill(Path(caret), with: .color(Self.amber)) }
            }
            .frame(width: drawing.size.width, height: drawing.size.height)
            .alignmentGuide(.firstTextBaseline) { _ in CGFloat(drawing.baseline) }
            .contentShape(Rectangle())
            .onTapGesture(count: 2) { location in
                onDoubleTap?(Self.place(at: location, in: layout, fontSize: fontSize))
            }
            .onTapGesture { location in
                onTap?(Self.place(at: location, in: layout, fontSize: fontSize))
            }
            .gesture(
                LongPressGesture(minimumDuration: Self.longPress).sequenced(before: DragGesture(minimumDistance: 0))
                    .updating($touch) { value, touch, _ in
                        if case .second = value { touch = touch ?? Touch(lifted: lifted) }
                    }
                    .onChanged { value in
                        guard case .second(true, let drag?) = value else { return }
                        touched(from: drag.startLocation, to: drag.location, layout: layout)
                    },
                including: lifted == nil ? .all : .subviews
            )
            .simultaneousGesture(
                DragGesture(minimumDistance: Self.dragStart)
                    .updating($touch) { _, touch, _ in touch = touch ?? Touch(lifted: lifted) }
                    .onChanged { drag in
                        guard Self.isSideways(drag.translation) else { return }
                        touched(from: drag.startLocation, to: drag.location, layout: layout)
                    }
            )
            .modifier(Lifting(line: lifted))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Expression"))
            .accessibilityValue(Text(Self.spoken(tree, cursor: cursor).form))
            .accessibilityCustomContent(
                AccessibilityCustomContentKey(Text("Cursor"), id: "cursor"),
                Self.spoken(tree, cursor: cursor).place.map { Text($0) }, importance: .high)
        } else {
            Text("The maths font could not be loaded, so the expression cannot be drawn.")
                .foregroundStyle(.secondary)
        }
    }

    /// A press held, or a drag, from `start` to `end`, in points: the node
    /// at one place, or the run between two.
    private func touched(from start: CGPoint, to end: CGPoint, layout: MathLayout.Layout) {
        let (first, last) = (
            Self.place(at: start, in: layout, fontSize: fontSize), Self.place(at: end, in: layout, fontSize: fontSize)
        )
        if first == last { onDoubleTap?(first) } else { onDrag?(first, last) }
    }

    /// Whether a drag that has moved by `translation` is mostly sideways, so
    /// it selects rather than scrolls the lines.
    nonisolated static func isSideways(_ translation: CGSize) -> Bool {
        abs(translation.width) > 2 * abs(translation.height)
    }

    /// What VoiceOver reads: the line's spoken form, and where the cursor
    /// is, or `nil` with no cursor.
    nonisolated static func spoken(_ tree: ExpressionTree, cursor: Cursor?) -> (form: String, place: String?) {
        (tree.spokenForm(), cursor.map { tree.spokenPlace(of: $0) })
    }

    /// The frame a selection is drawn behind, in points: around the nodes of
    /// its run, or its slot's box when the run is empty, a little outside
    /// them; `nil` when the tree has no such run.
    nonisolated static func selectionFrame(
        _ selection: Selection, in tree: ExpressionTree, layout: MathLayout.Layout, fontSize: Double
    ) -> CGRect? {
        guard tree.contains(selection), let nodes = tree.slot(selection.slot)?.nodes else { return nil }
        let frames =
            selection.range.isEmpty
            ? [layout.frame(of: selection.slot)] : nodes[selection.range].map { layout.frame(of: $0.id) }
        let points = frames.compactMap { $0 }.map {
            CGRect(
                x: $0.left * fontSize, y: $0.top * fontSize, width: $0.width * fontSize, height: $0.height * fontSize)
        }
        guard let first = points.first else { return nil }
        return points.dropFirst().reduce(first) { $0.union($1) }.insetBy(dx: -fontSize / 12, dy: -fontSize / 12)
    }

    /// The rule a marked run is underlined with, in points: along the foot
    /// of its frame, or `nil` when the tree has no such run.
    nonisolated static func underline(
        _ run: Selection, in tree: ExpressionTree, layout: MathLayout.Layout, fontSize: Double
    ) -> Path? {
        selectionFrame(run, in: tree, layout: layout, fontSize: fontSize).map { frame in
            Path { path in
                path.move(to: CGPoint(x: frame.minX, y: frame.maxY))
                path.addLine(to: CGPoint(x: frame.maxX, y: frame.maxY))
            }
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
