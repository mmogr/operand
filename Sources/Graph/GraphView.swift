import Plotting
import SwiftUI

/// The graph: a grid, its axes and their labels, and each curve in its own
/// colour and dash, drawn for the model's window as it is. A drag pans, a
/// pinch zooms about the fingers, and a double tap shows the starting
/// window again; nothing is animated, so there is no motion to reduce.
///
/// VoiceOver reads it as one element, whose value is the window and how
/// many curves are drawn. Its zoom and scroll gestures do what a pinch and
/// a drag do, and an action shows the starting window.
public struct GraphView: View {
    let model: GraphModel

    public init(_ model: GraphModel) {
        self.model = model
    }

    public var body: some View {
        Canvas { context, size in
            let interval = GraphModel.signposter.beginInterval("Redraw", id: GraphModel.signposter.makeSignpostID())
            draw(in: context, size: size)
            GraphModel.signposter.endInterval("Redraw", interval)
        }
        .background(GraphColors.ground)
        .clipped()
        .onGeometryChange(for: CGSize.self) {
            $0.size
        } action: {
            model.resize(to: $0)
        }
        .contentShape(Rectangle())
        .onTapGesture(count: 2) { model.restore() }
        .graphGestures(model)
        .accessibilityElement()
        .accessibilityLabel(Text("Graph"))
        .accessibilityValue(Text(Self.spoken(model)))
        .accessibilityZoomAction { model.zoom(by: $0.direction == .zoomIn ? 2 : 0.5) }
        .accessibilityScrollAction { edge in
            model.pan(by: Self.scroll(toward: edge))
        }
        .accessibilityAction(named: Text("Show the starting window")) { model.restore() }
    }

    /// What VoiceOver reads: "x from minus 10 to 10, y from minus 5 to 5. 2
    /// curves."
    static func spoken(_ model: GraphModel) -> String {
        let count = model.drawn.count
        let curves = count == 0 ? "No curves" : count == 1 ? "1 curve" : "\(count) curves"
        return "\(model.window.spoken). \(curves)."
    }

    /// How far a scroll toward `edge` moves what is shown, in points.
    static func scroll(toward edge: Edge) -> CGSize {
        switch edge {
        case .top: CGSize(width: 0, height: 100)
        case .bottom: CGSize(width: 0, height: -100)
        case .leading: CGSize(width: 100, height: 0)
        case .trailing: CGSize(width: -100, height: 0)
        }
    }

    private func draw(in context: GraphicsContext, size: CGSize) {
        guard size.width > 0, size.height > 0 else { return }
        let projection = Projection(window: model.window, size: size)
        func resolved(_ text: String) -> GraphicsContext.ResolvedText {
            context.resolve(Text(text).font(.caption).monospacedDigit().foregroundStyle(GraphColors.label))
        }
        let labels = AxisLabels(projection) { resolved($0).measure(in: CGSize(width: 1_000, height: 1_000)) }
        let frame = CGRect(origin: .zero, size: size)
        context.stroke(Self.rules(labels.columns, labels.rows, in: frame), with: .color(GraphColors.grid))
        let axes = Self.rules(
            [labels.verticalAxis].compactMap(\.self), [labels.horizontalAxis].compactMap(\.self), in: frame)
        context.stroke(axes, with: .color(GraphColors.axis), lineWidth: 1.5)
        // Under the curves, which are never broken by a label.
        for label in labels.labels {
            let plate = Path(roundedRect: label.frame.insetBy(dx: -2, dy: 0), cornerRadius: 3)
            context.fill(plate, with: .color(GraphColors.ground.opacity(0.75)))
            context.draw(resolved(label.text), in: label.frame)
        }
        for curve in model.curves {
            guard let points = model.drawn[curve.id], let style = model.style(of: curve.id) else { continue }
            context.stroke(
                projection.path(of: points), with: .color(style.color),
                style: StrokeStyle(lineWidth: CurveStyle.lineWidth, lineCap: .butt, lineJoin: .round, dash: style.dash))
        }
    }

    /// A line down the view at each of `columns` and across it at each of
    /// `rows`.
    private static func rules(_ columns: [CGFloat], _ rows: [CGFloat], in frame: CGRect) -> Path {
        Path { path in
            for column in columns {
                path.move(to: CGPoint(x: column, y: frame.minY))
                path.addLine(to: CGPoint(x: column, y: frame.maxY))
            }
            for row in rows {
                path.move(to: CGPoint(x: frame.minX, y: row))
                path.addLine(to: CGPoint(x: frame.maxX, y: row))
            }
        }
    }
}

#Preview {
    let model = GraphModel()
    model.show([
        PlottedCurve(id: 1, revision: 0) { points in points.map { $0 * $0 / 4 - 3 } },
        PlottedCurve(id: 2, revision: 0) { points in points.map { 1 / $0 } },
    ])
    return GraphView(model)
}
