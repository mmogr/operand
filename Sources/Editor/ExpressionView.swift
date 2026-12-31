import ExpressionCore
import MathLayout
import SwiftUI

/// An expression drawn from its layout in STIX Two Math, with the caret at
/// `cursor` when there is one, the run `selection` names behind a tinted
/// frame when there is one, the run `mark` names, a part that does not
/// read, underlined with a dashed amber rule when there is one, and ≈ before
/// each node of `rounded`, which starts a rounded number, at `pointSize` scaled by the reader's text
/// size (Dynamic Type). A tap sends the place nearest it to `onTap` at once,
/// the first of a double tap too, and the second of one, or a long press, to
/// `onDoubleTap`; a drag across it that begins
/// mostly sideways, or one after a long press, sends the places nearest where
/// it began and where it is to `onDrag` as it goes, and any other scrolls what
/// the expression is in. While `scrollsSideways`, as where it is wider than the
/// space it has, a drag sideways scrolls too, and one after a long press alone
/// selects. With `lifted`, a long press
/// lifts the expression as that instead, to be dropped elsewhere. It draws what `Drawing`
/// works out and holds no rule of its own; if the
/// bundled font cannot be loaded it says so in words where the expression
/// would be.
///
/// VoiceOver reads it as one element: its value is the expression's spoken
/// form, and the part that does not read is custom content of high importance,
/// which VoiceOver speaks with the value and lists in its More Content rotor.
/// Activating it sends the place nearest its middle to `onTap`, as a tap there does.
public struct ExpressionView: View {
    let tree: ExpressionTree
    let cursor: Cursor?
    let selection: Selection?
    let mark: Selection?
    let rounded: Set<NodeID>
    let onTap: ((Cursor) -> Void)?
    let onDoubleTap: ((Cursor) -> Void)?
    let onDrag: ((Cursor, Cursor) -> Void)?
    let lifted: LiftedLine?
    let scrollsSideways: Bool
    /// How far outside itself it takes a touch, at each side and above and beneath.
    let reach: CGSize
    /// The touches on it that what can be lifted waits for.
    @State private var touches = Touches()

    /// The line's font size in points at the default text size.
    let pointSize: Double
    /// How far the reader's text size scales the line: 1 at the default.
    @TextScale private var textScale

    public init(
        _ tree: ExpressionTree, cursor: Cursor? = nil, selection: Selection? = nil, mark: Selection? = nil,
        rounded: Set<NodeID> = [], pointSize: Double = 24, lifted: LiftedLine? = nil, scrollsSideways: Bool = false,
        reach: CGSize = .zero,
        onDoubleTap: ((Cursor) -> Void)? = nil,
        onDrag: ((Cursor, Cursor) -> Void)? = nil,
        onTap: ((Cursor) -> Void)? = nil
    ) {
        self.tree = tree
        self.cursor = cursor
        self.selection = selection
        self.mark = mark
        self.rounded = rounded
        self.pointSize = pointSize
        self.onDoubleTap = onDoubleTap
        self.onDrag = onDrag
        self.lifted = lifted
        self.scrollsSideways = scrollsSideways
        self.reach = reach
        self.onTap = onTap
    }

    @Environment(\.colorSchemeContrast) private var contrast

    private var fontSize: Double { pointSize * textScale }

    /// The spec's amber, the one accent: the caret's colour.
    static let amber = Color(red: 0xFF / 255, green: 0xB5 / 255, blue: 0x47 / 255)

    public var body: some View {
        if let font = MathFont.stixTwo {
            let layout = MathLayout.Layout(tree, metrics: font.metrics, rounded: rounded)
            let drawing = Drawing(layout, font: font, fontSize: fontSize)
            let caret = cursor.flatMap { Self.caret(layout.caret(at: $0), fontSize: fontSize) }
            let selected = selection.flatMap {
                Self.selectionFrame($0, in: tree, layout: layout, fontSize: fontSize)
            }
            let lifted = touches.lifted(given: lifted)
            let marked = mark.flatMap { Self.underline($0, in: tree, layout: layout, fontSize: fontSize) }
            let outset = Self.outset(fontSize: fontSize)
            // A canvas draws nothing outside its frame, so it has a larger one than
            // the room it takes.
            Canvas { context, _ in
                context.translateBy(x: outset, y: outset)
                if let marked {
                    context.stroke(
                        marked, with: .color(Self.amber),
                        style: StrokeStyle(lineWidth: max(1, fontSize / 16), dash: [fontSize / 8, fontSize / 12]))
                }
                if let selected {
                    let frame = Path(roundedRect: selected, cornerRadius: fontSize / 8)
                    context.fill(frame, with: .color(Self.amber.opacity(0.22)))
                    context.stroke(frame, with: .color(Self.amber), lineWidth: Self.outline(fontSize))
                }
                context.fill(drawing.ink, with: .foreground)
                context.stroke(
                    drawing.outlines, with: contrast == .increased ? .foreground : .style(.secondary),
                    lineWidth: drawing.outlineWidth)
                if let caret { context.fill(Path(caret), with: .color(Self.amber)) }
            }
            .frame(width: drawing.size.width + 2 * outset, height: drawing.size.height + 2 * outset)
            .padding(-outset)
            .alignmentGuide(.firstTextBaseline) { _ in CGFloat(drawing.baseline) }
            .contentShape(Reaching(reach: reach))
            .tapGesture { tapped(at: $0, count: $1, layout: layout) }
            .selectingGestures(
                canHold: lifted == nil && (onDoubleTap != nil || onDrag != nil),
                canDrag: onDrag != nil && !scrollsSideways,
                isSelecting: { touches.isSelecting($0, given: self.lifted) },
                select: { touched(from: $0, to: $1, layout: layout) }
            )
            .modifier(Lifting(line: lifted))
            .task(id: touches.tap) {
                guard touches.tap != nil, (try? await Task.sleep(for: LastTap.patience)) != nil else { return }
                touches.tap = nil
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Expression"))
            .accessibilityValue(Text(tree.spokenForm(rounded: rounded)))
            .accessibilityCustomContent(
                AccessibilityCustomContentKey(Text("Unreadable part"), id: "unreadable"),
                mark.flatMap { Self.spoken($0, in: tree) }.map { Text($0) }, importance: .high
            )
            .modifier(
                Activating(
                    action: onTap.map { tell in
                        { tell(Self.middle(of: drawing, in: layout, fontSize: fontSize)) }
                    })
            )
            .preference(key: CaretPlace.self, value: caret.map { Double($0.midX) })
            .anchorPreference(key: CaretBounds.self, value: .rect(caret ?? .zero)) { caret == nil ? nil : $0 }
        } else {
            Text("The maths font could not be loaded, so the expression cannot be drawn.")
                .foregroundStyle(.secondary)
        }
    }

    /// How far outside the view a selection's outline is drawn, in points: its
    /// frame is a little outside the nodes, and half of its stroke outside that.
    nonisolated public static func outset(fontSize: Double) -> Double { fontSize / 12 + outline(fontSize) / 2 }

    nonisolated private static func outline(_ fontSize: Double) -> Double { max(1, fontSize / 24) }

    /// A tap at `point`, in points, number `count` of its run.
    private func tapped(at point: CGPoint, count: Int, layout: MathLayout.Layout) {
        let place = Self.place(at: point, in: layout, fontSize: fontSize)
        let isSecond = touches.tapped(at: .now, count: count, given: lifted, selects: onDoubleTap != nil)
        if isSecond { onDoubleTap?(place) } else { onTap?(place) }
    }

    /// A press held, or a drag, from `start` to `end`, in points: the node
    /// at one place, or the run between two.
    private func touched(from start: CGPoint, to end: CGPoint, layout: MathLayout.Layout) {
        let (first, last) = (
            Self.place(at: start, in: layout, fontSize: fontSize), Self.place(at: end, in: layout, fontSize: fontSize)
        )
        if first == last { onDoubleTap?(first) } else { onDrag?(first, last) }
    }

    /// What VoiceOver reads of `mark`, the part that does not read: the part, or
    /// where it is if nothing is there; `nil` when the tree has no such run.
    nonisolated static func spoken(_ mark: Selection, in tree: ExpressionTree) -> String? {
        guard tree.contains(mark) else { return nil }
        guard mark.range.isEmpty else { return tree.spokenForm(of: mark) }
        return tree.spokenPlace(of: Cursor(slot: mark.slot, offset: mark.range.lowerBound))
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

    /// The place nearest the middle of what is drawn, where VoiceOver taps.
    nonisolated static func middle(of drawing: Drawing, in layout: MathLayout.Layout, fontSize: Double) -> Cursor {
        place(at: CGPoint(x: drawing.size.width / 2, y: drawing.size.height / 2), in: layout, fontSize: fontSize)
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

/// A rectangle larger than its frame by `reach` on every side.
private struct Reaching: Shape {
    let reach: CGSize

    func path(in frame: CGRect) -> Path { Path(frame.insetBy(dx: -reach.width, dy: -reach.height)) }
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
