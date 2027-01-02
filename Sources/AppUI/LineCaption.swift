import SwiftUI
import Worksheet

/// What made a line, above it: the operation, or the graph, and, for a system solved, which of
/// its letters are numbers from above. A line that was typed has nothing there.
struct LineCaption: View {
    let line: Worksheet::Line

    var body: some View {
        if let name = line.origin.flatMap(OperationCaption.name) {
            OperationCaption(name: name, replacement: line.origin?.replacement, note: line.valuesAbove)
        } else if line.isFromTheGraph {
            OperationCaption(name: "From the graph", replacement: nil)
        }
    }
}
