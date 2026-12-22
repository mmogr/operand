import ExpressionCore

extension OperationTable {
    /// The text of the badge that asks for `operation` with `arguments`, one
    /// for each of its parameters, as "Factor" or "Differentiate by x":
    /// what a line the badge made is called. `nil` when the table has no
    /// such operation.
    public static func badge(of operation: OperationID, arguments: [Structure]) -> String? {
        guard let row = operations.first(where: { $0.id == operation }) else { return nil }
        let variable = zip(row.parameters, arguments).first { $0.0 == .variable }?.1
        guard case .name(let name) = variable else { return row.name }
        return row.badge(for: name)
    }
}

extension Operation {
    /// The badge's text: the operation's name, then the variable's for one
    /// that takes a variable.
    func badge(for variable: Name?) -> String {
        variable.map { "\(name) \($0.text)" } ?? name
    }
}
