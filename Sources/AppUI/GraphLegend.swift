import Editor
import ExpressionCore
import Graph
import SwiftUI
import Worksheet

/// Which curve is which line, in one row beneath the graph: for each line with
/// a curve, and each row of a system with one, in the worksheet's order, the mark it has
/// there, then the line or the row as it is typed, after the name of the operation that made it, which tells a
/// derivative from the line it is of. It scrolls sideways where the curves do
/// not fit, with one cut off at its end (`LegendRow`). It draws nothing with no curve, or in less height than it needs.
struct GraphLegend: View {
    let session: Session
    /// How wide the row is, between its margins.
    @State private var shown: Double?

    /// One curve in the legend.
    struct Entry: Identifiable {
        /// The curve's own, `PlottedCurve.id`.
        let id: Int
        let line: Worksheet::Line
        /// What it is of, as typed: the line, or a row of the system that is.
        let typed: ExpressionTree
        let mark: CurveMark

        /// What made the line, if a badge did, as "Differentiate by x".
        var maker: String? { line.origin.flatMap(OperationCaption.name) }

        /// What VoiceOver reads first, as "Legend, Curve, amber, solid", which
        /// is told from the mark at the line.
        @MainActor var label: String { "Legend, \(mark.spoken)" }

        /// What VoiceOver reads after the label.
        var spoken: String {
            [maker, typed.spokenForm()].compactMap(\.self).joined(separator: ", ")
        }
    }

    /// The curves of `session`, in the order of their lines.
    static func entries(_ session: Session) -> [Entry] {
        let lines = Dictionary(uniqueKeysWithValues: session.lines.map { ($0.id, $0) })
        return session.graph.curves.compactMap { curve in
            lines[LineID.ofCurve(curve.id)].map { line in
                Entry(
                    id: curve.id, line: line, typed: curve.line,
                    mark: CurveMark(
                        curve.style, isDrawn: !session.graph.isMissing(curve.id), comparison: curve.plane?.comparison))
            }
        }
    }

    var body: some View {
        let entries = Self.entries(session)
        ViewThatFits(in: .vertical) {
            if !entries.isEmpty {
                SidewaysScroll { _ in
                    LegendRow(shown: shown) {
                        ForEach(entries) { drawn($0) }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .onGeometryChange(for: Double.self) {
                    $0.size.width
                } action: {
                    shown = $0
                }
                .padding(.horizontal, GraphFrame.margin)
                .padding(.bottom, GraphFrame.margin)
            }
            Color.clear.frame(height: 0)
        }
    }

    /// VoiceOver has one element for it, over what is drawn, which is hidden: to
    /// ignore what is in it instead leaves an "Expression" there that reads as
    /// its line does, and a search for the line may find that.
    private func drawn(_ entry: Entry) -> some View {
        HStack(spacing: 8) {
            entry.mark
            if let maker = entry.maker { Text(maker).font(.caption).foregroundStyle(Quiet.words) }
            ExpressionView(entry.typed, rounded: entry.line.rounded, pointSize: 16)
        }
        .accessibilityHidden(true)
        .overlay {
            Color.clear
                .accessibilityElement()
                .accessibilityLabel(Text(entry.label))
                .accessibilityValue(Text(entry.spoken))
        }
        .allowsHitTesting(false)
    }
}
