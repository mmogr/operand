import ExpressionCore

extension OperationTable {
    /// The text of the badge that asks for `operation` with `arguments`, one
    /// for each of its parameters, as "Factor", "Differentiate by x" or
    /// "Solve for x and y", or "Solve for matrix X (2 × 2)": what a line the badge made is called. `nil`
    /// when the table has no such operation.
    public static func badge(of operation: OperationID, arguments: [Structure]) -> String? {
        operations.first { $0.id == operation }?.badge(taking: arguments)
    }
}

extension Operation {
    /// The names that `arguments`, one for each parameter, give the operation as its
    /// variable or as its unknowns.
    public func names(taken arguments: [Structure]) -> [Name] { taken(arguments).map(\.name) }

    /// The badge's text: the operation's name, then what its variable or each unknown is
    /// called, which for a matrix has its size.
    func badge(taking arguments: [Structure]) -> String {
        let words = taken(arguments).map(\.words)
        return words.isEmpty ? name : "\(name) \(Said.listed(words))"
    }

    private func taken(_ arguments: [Structure]) -> [(name: Name, words: String)] {
        zip(parameters, arguments).flatMap { parameter, argument -> [(name: Name, words: String)] in
            guard parameter == .variable || parameter == .unknowns else { return [] }
            let items = if case .operation(.list, let items) = argument { items } else { [argument] }
            return items.compactMap { item in
                switch item {
                case .name(let name): (name, name.text)
                case .operation(.matrixOf, let parts):
                    if case .name(let name) = parts[0], case .whole(let rows) = parts[1],
                        case .whole(let columns) = parts[2]
                    {
                        (name, Said.matrix(name.text, rows: rows.text, columns: columns.text))
                    } else {
                        nil
                    }
                default: nil
                }
            }
        }
    }
}
