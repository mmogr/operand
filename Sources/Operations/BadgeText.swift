import ExpressionCore

extension OperationTable {
    /// The text of the badge that asks for `operation` with `arguments`, one
    /// for each of its parameters, as "Factor", "Differentiate by x" or
    /// "Solve for x and y": what a line the badge made is called. `nil`
    /// when the table has no such operation.
    public static func badge(of operation: OperationID, arguments: [Structure]) -> String? {
        guard let row = operations.first(where: { $0.id == operation }) else { return nil }
        return row.badge(for: row.names(taken: arguments))
    }
}

extension Operation {
    /// The names that `arguments`, one for each parameter, give the operation as its
    /// variable or as its unknowns.
    public func names(taken arguments: [Structure]) -> [Name] {
        zip(parameters, arguments).flatMap { parameter, argument -> [Name] in
            guard parameter == .variable || parameter == .unknowns else { return [] }
            let items = if case .operation(.list, let items) = argument { items } else { [argument] }
            return items.compactMap { if case .name(let name) = $0 { name } else { nil } }
        }
    }

    /// The badge's text: the operation's name, then that of its variable or of each unknown.
    func badge(for names: [Name]) -> String {
        names.isEmpty ? name : "\(name) \(Said.listed(names.map(\.text)))"
    }
}
