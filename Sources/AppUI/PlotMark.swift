import Graph
import SwiftUI
import Worksheet

/// The mark at the start of a plotted line: its curve's colour and dash. A
/// tap on it takes the curve away.
struct PlotMark: View {
    let session: Session
    let line: Worksheet::Line
    let plot: Int

    var body: some View {
        Button {
            session.unplot(line.id)
        } label: {
            CurveMark(CurveStyle(slot: plot), isDrawn: session.isDrawn(line))
                .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(Text("Takes the curve off the graph."))
        .accessibilityIdentifier("curve \(plot)")
    }
}
