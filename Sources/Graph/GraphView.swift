import Intervals
import Plotting
import SwiftUI

/// The graph: a grid, its axes and their labels, and each curve in its own
/// colour and dash, drawn for the model's window as it is. A drag pans, a
/// pinch zooms about the fingers, and a double tap shows the starting
/// window again; nothing is animated, so there is no motion to reduce. The
/// horizontal axis is x unless it is labelled with the names it is.
///
/// A finger held on a curve traces it (`GraphModel+Tracing`). The points
/// marked have dots (`PointDot`), and a tap on one selects it, whose label is
/// drawn over the graph by `SelectedPoint`.
///
/// An equation in x and y has its curve, and an inequality its region, shaded
/// under the grid. Neither is traced or has points marked on it.
///
/// VoiceOver reads it as one element, whose value is the window and how
/// many curves and regions are drawn. Its zoom and scroll gestures do what a pinch and
/// a drag do, and an action shows the starting window. After it is one for
/// each curve drawn (`TracedCurves`), and one for each dot (`DotElements`).
public struct GraphView: View {
    let model: GraphModel
    @Environment(\.colorSchemeContrast) private var contrast
    /// The size of the system's caption, 12 points at the usual text size.
    @ScaledMetric(relativeTo: .caption) private var labelSize = 12.0

    public init(_ model: GraphModel) {
        self.model = model
    }

    public var body: some View {
        Canvas { context, size in
            let interval = GraphModel.signposts.begin("Redraw", on: model.clock)
            draw(in: context, size: size)
            GraphModel.signposts.end(interval)
        }
        .background(GraphColors.ground)
        .clipped()
        .onGeometryChange(for: CGSize.self) {
            $0.size
        } action: {
            model.resize(to: $0)
        }
        .onAppear { model.appear() }
        .onDisappear { model.disappear() }
        .contentShape(Rectangle())
        .onTapGesture(count: 2) { model.restore() }
        .onTapGesture { model.tap(at: $0) }
        .graphGestures(model)
        .accessibilityElement()
        .accessibilityLabel(Text("Graph"))
        .accessibilityValue(Text(Self.spoken(model)))
        .accessibilityZoomAction { model.zoom(by: $0.direction == .zoomIn ? 2 : 0.5) }
        .accessibilityScrollAction { edge in
            model.pan(by: Self.scroll(toward: edge))
        }
        .accessibilityAction(named: Text("Show the starting window")) { model.restore() }
        // Before its points, some of which begin higher than it does, and its curves.
        .accessibilitySortPriority(2)
        .overlay {
            if let trace = model.trace, model.selected == nil {
                TraceReadout(trace: trace, place: model.place(of: trace))
            }
        }
        .overlay { TracedCurves(model: model) }
        .overlay { DotElements(model: model) }
        .clipped()
        // So that their order is among themselves.
        .accessibilityElement(children: .contain)
    }

    /// What VoiceOver reads: "x from minus 10 to 10, y from minus 5 to 5. 2
    /// curves, 1 region."
    static func spoken(_ model: GraphModel) -> String {
        let regions = model.planes.drawn.values.count { $0.plane.comparison != nil }
        let count = model.drawn.count + model.planes.drawn.count - regions
        let counts = [(count, "curve"), (regions, "region")].filter { $0.0 > 0 }.map {
            "\($0) \($1)\($0 == 1 ? "" : "s")"
        }
        let curves = counts.isEmpty ? "No curves" : counts.joined(separator: ", ")
        let names = model.namesAcross.map(\.text)
        let across = names.isEmpty ? GraphModel.usualName.text : names.joined(separator: " and ")
        return "\(model.window.spoken(across: across)). \(curves)."
    }

    /// What is written at the end of the horizontal axis: the names the
    /// curves are over, as "x, t", or `nil` when they are over x alone.
    static func axisName(_ model: GraphModel) -> String? {
        let names = model.namesAcross
        return names.allSatisfy { $0 == GraphModel.usualName } ? nil : names.map(\.text).joined(separator: ", ")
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

    /// The regions, the lowest there is, so that the grid and the numbers are
    /// read through them. A shade strong enough to be told from the ground would
    /// hide the curves on it, so with Increase Contrast each has thin lines across
    /// it as well.
    private func shade(in context: GraphicsContext, through projection: Projection) {
        let hatching = contrast == .increased ? projection.hatching() : nil
        for curve in model.curves {
            guard let region = model.planes.drawn[curve.id]?.curve.region, !region.isEmpty else { continue }
            let shape = projection.path(filling: region)
            context.fill(shape, with: .color(curve.style.color.opacity(CurveStyle.shade)))
            guard let hatching else { continue }
            var inside = context
            inside.clip(to: shape)
            inside.stroke(hatching, with: .color(curve.style.color.opacity(CurveStyle.hatch)), lineWidth: 1)
        }
    }

    /// A marked point that is in the view, with its dot.
    private struct Spot {
        let dot: PointDot
        let place: CGPoint
        let color: Color
        let isSelected: Bool
    }

    /// The dots that are in the view.
    private var spots: [Spot] {
        let selected = model.selectedPlace?.id
        return model.dots.compactMap { dot in
            guard let place = model.position(of: dot.point), let curve = model.curves(at: dot).first else { return nil }
            return Spot(
                dot: PointDot(dot.kinds), place: place, color: curve.style.color, isSelected: dot.id == selected)
        }
    }

    /// The numbers beside the axes, none under any of `spots`, and the text each is
    /// drawn from.
    private func labels(
        in context: GraphicsContext, through projection: Projection, clearOf spots: [Spot]
    ) -> (AxisLabels, [String: GraphicsContext.ResolvedText]) {
        // Each label is measured and drawn from one text, as to resolve it
        // again for each takes longer than to draw it.
        var texts: [String: GraphicsContext.ResolvedText] = [:]
        func isUnder(_ frame: CGRect) -> Bool {
            spots.contains { $0.dot.covers(frame, at: $0.place, isSelected: $0.isSelected) }
        }
        let name = Self.axisName(model)
        let (labels, scale) = AxisLabels.fitting(projection, name: name, growth: labelSize / 12, isUnder: isUnder) {
            let text = texts[$0] ?? context.resolve(Text($0).font(.caption).monospacedDigit())
            texts[$0] = text
            return text.measure(in: CGSize(width: 1_000, height: 1_000))
        }
        if scale < 1 {
            for label in labels.labels {
                let font = Font.system(size: labelSize * scale).monospacedDigit()
                texts[label.text] = context.resolve(Text(label.text).font(font))
            }
        }
        return (labels, texts)
    }

    private func draw(in context: GraphicsContext, size: CGSize) {
        guard size.width > 0, size.height > 0 else { return }
        let projection = Projection(window: model.window, size: size)
        let isStrong = contrast == .increased
        let spots = spots
        let (labels, texts) = labels(in: context, through: projection, clearOf: spots)
        let frame = CGRect(origin: .zero, size: size)
        shade(in: context, through: projection)
        let grid = Self.rules(labels.columns, labels.rows, in: frame)
        context.stroke(grid, with: .color(GraphColors.grid(isStrong: isStrong)))
        let axes = Self.rules(
            [labels.verticalAxis].compactMap(\.self), [labels.horizontalAxis].compactMap(\.self), in: frame)
        context.stroke(axes, with: .color(GraphColors.axis(isStrong: isStrong)), lineWidth: 1.5)
        // Under the curves, so none is broken at a label: a backing that keeps
        // the label readable over the grid.
        for label in labels.labels {
            let plate = Path(roundedRect: label.frame.insetBy(dx: -2, dy: 0), cornerRadius: 3)
            context.fill(plate, with: .color(GraphColors.ground.opacity(0.75)))
        }
        for layer in model.layers {
            let id = layer.curve.id
            guard let runs = model.planes.drawn[id]?.curve.runs ?? model.drawn[id]?.curve.runs else { continue }
            context.stroke(
                projection.path(of: runs), with: .color(layer.curve.style.color),
                style: layer.stroke)
        }
        // Over the curves, each with an edge as dark as the ground, which keeps
        // it readable there and hides no more of a curve than its own shape.
        for label in labels.labels {
            guard var text = texts[label.text] else { continue }
            text.shading = .color(GraphColors.ground)
            for turn in 0..<8 {
                let angle = Double(turn) * .pi / 4
                context.draw(text, in: label.frame.offsetBy(dx: 1.25 * cos(angle), dy: 1.25 * sin(angle)))
            }
            text.shading = .color(GraphColors.label(isStrong: isStrong))
            context.draw(text, in: label.frame)
        }
        for spot in spots { spot.dot.draw(in: context, at: spot.place, color: spot.color, isSelected: spot.isSelected) }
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
    let model = GraphModel { _, id in { points in points.map { id == 1 ? $0 * $0 / 4 - 3 : 1 / $0 } } }
    model.show(
        (1...2).map {
            PlottedCurve(
                id: $0, style: CurveStyle(slot: $0 - 1), line: .empty,
                height: .init(.name(GraphModel.usualName), over: GraphModel.usualName))
        })
    return GraphView(model)
}
