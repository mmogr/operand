import Graph
import SwiftUI
import Worksheet

/// The mark at the start of a plotted line: its curve's colour and dash, or a
/// square of its region, or a system's one for each row, from the top down. A tap on it
/// takes what it is of away.
struct PlotMark: View {
    let session: Session
    let line: Worksheet::Line
    let plot: Int

    var body: some View {
        let marks = session.marks(of: line)
        let region = marks.allSatisfy { $0.comparison != nil } ? "region" : "curve"
        Button {
            session.unplot(line.id)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(Array(marks.enumerated()), id: \.offset) { $0.element }
            }
            .frame(minWidth: 44, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(Text("Takes the \(region)\(marks.count == 1 ? "" : "s") off the graph."))
        .accessibilityIdentifier("curve \(plot)")
    }
}
