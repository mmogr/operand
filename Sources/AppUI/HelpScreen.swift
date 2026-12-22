import Operations
import SwiftUI

/// Help: every operation of the table, in its order, as its worked
/// examples. It holds no words of its own about an operation.
struct HelpScreen: View {
    static let title = "Help"

    var body: some View {
        List(OperationTable.operations) { operation in
            WorkedExampleView(operation: operation, pointSize: 22)
        }
        .navigationTitle(Self.title)
    }
}
