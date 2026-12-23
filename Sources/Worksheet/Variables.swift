import ExpressionCore

/// The names a section defines, as the Variables panel lists them
/// (docs/spec.md, Worksheet): the section, its title, and each name its
/// lines define, in the order they are defined.
public struct SectionNames: Hashable, Sendable {
    public let section: SectionID
    public let title: String
    public let names: [Variable]
}

/// A name a line typed as `name := expression` defines, with its value or
/// why it has none.
public struct Variable: Hashable, Sendable {
    /// The name, or the function's name for a function's definition.
    public let name: Name
    /// The parameters of a function's definition; none for a value's.
    public let parameters: [Name]
    /// The line that defines it, the first in its section to.
    public let line: LineID
    /// Its value: the first form of the line's answer, or what it, or the
    /// function, is defined as when the line asks nothing and is shown as
    /// typed, approximate if that is a point with a rounded coordinate;
    /// `nil` while the line waits, or when it failed.
    public let value: AnswerForm?
    /// Why the definition failed, as its line says, or `nil`.
    public let sentence: String?
}

extension Worksheet {
    /// Each section with the names its lines define, in order. A name is
    /// listed once, from the first line in the section that defines it,
    /// which is the definition that stands; a second is an error on its own
    /// line and is not listed. A line that does not read, or that an
    /// operation made, defines nothing.
    public var variables: [SectionNames] {
        sections.map { section in
            var seen: Set<Name> = []
            let names = section.lines.compactMap { line -> Variable? in
                guard line.origin == nil,
                    case .operation(.define, let parts)? = try? line.expression.read(with: line.names),
                    let (name, parameters) = Self.defined(by: parts[0]), seen.insert(name).inserted
                else { return nil }
                return Variable(
                    name: name, parameters: parameters, line: line.id, value: Self.value(of: line, as: parts[1]),
                    sentence: line.state.sentence)
            }
            return SectionNames(section: section.id, title: section.title, names: names)
        }
    }

    /// The name a definition's left side defines: a name, or a function's
    /// with its parameters.
    private static func defined(by left: Structure) -> (Name, [Name])? {
        switch left {
        case .name(let name): (name, [])
        case .function(let name, let parameters):
            (name, parameters.compactMap { if case .name(let parameter) = $0 { parameter } else { nil } })
        default: nil
        }
    }

    private static func value(of line: Line, as right: Structure) -> AnswerForm? {
        guard line.state == .asTyped else { return line.state.forms.first }
        return (try? ExpressionTree(writing: right, ids: IdentitySource())).map {
            AnswerForm(content: .maths($0), isApproximate: !line.rounded.isEmpty)
        }
    }
}
