import Editor
import ExpressionCore
import Graph
import Operations
import SwiftUI

/// One entry of Help, from the operation table: an operation's worked
/// examples, or Plot's, whose line is drawn with the mark of its curve.
enum HelpEntry: Identifiable {
    case operation(Operations.Operation)
    case plot

    /// Every operation in the table's order, then Plot.
    static let all = OperationTable.operations.map(HelpEntry.operation) + [.plot]

    var id: String {
        switch self {
        case .operation(let operation): operation.id.rawValue
        case .plot: name
        }
    }

    var name: String {
        switch self {
        case .operation(let operation): operation.name
        case .plot: OperationTable.plot.name
        }
    }
}

struct HelpEntryView: View {
    let entry: HelpEntry
    let pointSize: Double

    var body: some View {
        switch entry {
        case .operation(let operation): WorkedExampleView(operation: operation, pointSize: pointSize)
        case .plot:
            VStack(alignment: .leading, spacing: pointSize / 4) {
                OperationCaption(name: entry.name, replacement: nil)
                HStack(spacing: pointSize) {
                    CurveMark(CurveStyle(slot: 0), isDrawn: true)
                    if let line = try? ExpressionTree(writing: OperationTable.plot.example, ids: IdentitySource()) {
                        ExpressionView(line, pointSize: pointSize).allowsHitTesting(false)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .contain)
        }
    }
}
