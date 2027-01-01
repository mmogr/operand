import EngineInterface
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
    /// Its value, in the form the line is turned to (`ShownForms.value(of:wholeNumber:)`),
    /// or what it, or the function, is defined as when the line asks nothing and is
    /// shown as typed, approximate if that is a point with a rounded coordinate;
    /// `nil` while the line waits, or when it failed.
    public let value: AnswerForm?
    /// Whether `value` is one exact number, and its decimal if that is known, which
    /// is shown for it where the number is too wide.
    public let isExactNumber: Bool
    public let decimal: AnswerForm?
    /// What the line says beside its value and where it says the value holds, with
    /// the letter in it for any whole number.
    public let remark: EngineResult.Remark
    public let condition: ConditionForm?
    public let wholeNumber: Name?
    /// Why the definition failed, as its line says, or `nil`.
    public let sentence: String?
}

extension Worksheet {
    /// Each section with the names its lines define, in order, each value in the form
    /// `shown` has its line in. A name is listed once, from the first line in the
    /// section that defines it, which is the definition that stands; a second is an
    /// error on its own line and is not listed. A line that does not read, or that an
    /// operation made, defines nothing.
    public func variables(in shown: ShownForms = ShownForms()) -> [SectionNames] {
        sections.map { section in
            var seen: Set<Name> = []
            let names = section.lines.compactMap { line -> Variable? in
                guard line.origin == nil,
                    case .operation(.define, let parts)? = try? line.expression.read(with: line.names),
                    let (name, parameters) = Self.defined(by: parts[0]), seen.insert(name).inserted
                else { return nil }
                let wholeNumber = wholeNumberName(for: line)
                let value =
                    line.state == .asTyped
                    ? Self.typed(line, as: parts[1])
                    : shown.value(of: line, wholeNumber: wholeNumber, avoiding: namesToAvoid(for: line))
                return Variable(
                    name: name, parameters: parameters, line: line.id, value: value,
                    isExactNumber: value?.isApproximate == false && line.isAnsweredByAnExactNumber,
                    decimal: line.state.forms.first(where: \.isApproximate), remark: line.state.remark,
                    condition: line.state.condition, wholeNumber: wholeNumber, sentence: line.state.sentence)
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

    private static func typed(_ line: Line, as right: Structure) -> AnswerForm? {
        (try? ExpressionTree(writing: right, ids: IdentitySource())).map {
            AnswerForm(content: .maths($0), isApproximate: !line.rounded.isEmpty)
        }
    }
}
