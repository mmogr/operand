import Operations
import SwiftUI
import Worksheet

/// The name of the operation that made a line, or that an example is of, as
/// its badge gives it, small and quiet above what the line holds. It is an
/// element of its own, before the expression, so VoiceOver reads the name
/// first.
struct OperationCaption: View {
    let name: String

    var body: some View {
        Text(name).font(.caption).foregroundStyle(.secondary)
    }

    /// The name of the operation that made a line of `origin`, as
    /// "Differentiate by x".
    nonisolated static func name(_ origin: Origin) -> String? {
        OperationTable.badge(of: origin.operation, arguments: origin.arguments)
    }
}
