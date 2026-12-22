import Operations
import SwiftUI
import Worksheet

/// The name of the operation that made a line, as its badge gave it, small
/// and quiet above what the line holds. It is an element of its own, before
/// the expression, so VoiceOver reads the name first.
struct OperationCaption: View {
    let origin: Origin

    var body: some View {
        if let name = Self.name(origin) {
            Text(name).font(.caption).foregroundStyle(.secondary)
        }
    }

    /// The name shown, and what VoiceOver reads, as "Differentiate by x".
    nonisolated static func name(_ origin: Origin) -> String? {
        OperationTable.badge(of: origin.operation, arguments: origin.arguments)
    }
}
