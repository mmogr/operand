import Editor
import Graph
import SwiftUI
import Worksheet

/// What is in the graph's place: the graph with the label of the point selected
/// over it, the legend beneath, and beneath that a slider for each name its curves
/// use that is a plain number. A line let go over the graph is sent to `drop`, and
/// Add point on the label shows the line it makes with `reveal`.
struct GraphPane: View {
    let session: Session
    let drop: ([LiftedLine]) -> Bool
    let reveal: (LineID?) -> Void

    var body: some View {
        let sliders = session.sliders
        GraphOverSliders(rows: sliders.count) {
            GraphView(session.graph)
                .dropDestination(for: LiftedLine.self) { lines, _ -> Bool in drop(lines) }
                .overlay {
                    SelectedPoint(session.graph) { place, curves in
                        PointLabel(place: place, curves: curves) { reveal(session.add(place.point)) }
                    }
                }
                .modifier(GraphFrame())
            GraphLegend(session: session)
            if !sliders.isEmpty { SliderList(session: session, sliders: sliders) }
        }
    }
}
