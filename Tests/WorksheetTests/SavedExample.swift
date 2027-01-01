import EngineInterface
import ExpressionCore
import TestSupport

@testable import Worksheet

/// The worksheet `fixtures/worksheet-version-5.json` saves, and that file,
/// and the same worksheet saved in version 6, with an inequality, and in each
/// earlier version, without what that version does not have. In version 7 what is
/// said beside an answer is what no earlier one has a name for, in version 8 it
/// says where it holds too, of letters its question has none of, version 9 has a chain
/// and two systems, and version 10 has an answer of every kind there is
/// (`ReplyCases.held`), each on a line of its own.
enum SavedExample {
    /// What the answer to the equation says in version 7.
    static let unnamed: EngineResult.Remark = [.realSolutionsOnly, .notWhereARootIsNegative]
    /// Where the answer to the equation holds in version 8.
    static let condition = #"[["le",["lt",0,"a"],["div",["constant","pi"],2]],["ne","b",0]]"#
    /// The system of version 9, whose second row is a chain.
    static let system = #"["system",["eq",["add","x","y"],3],["lt",["le",["div",1,2],"x"],["add","y",1]]]"#
    /// The same worksheet in version 6, with the inequality `y ≤ x + 1`.
    static let versionSixPath = "fixtures/worksheet-version-6.json"
    /// The file's path from the root of the repository.
    static let path = "fixtures/worksheet-version-5.json"
    /// The same worksheet in version 4, which has no point of the graph.
    static let versionFourPath = "fixtures/worksheet-version-4.json"
    /// The same worksheet in version 3, which has no slider's range.
    static let versionThreePath = "fixtures/worksheet-version-3.json"
    /// The same worksheet in version 2, which has no plotted line.
    static let versionTwoPath = "fixtures/worksheet-version-2.json"
    /// The same worksheet in version 1, which said only whether an answer
    /// was checked.
    static let versionOnePath = "fixtures/worksheet-version-1.json"

    /// The committed file's bytes.
    static func committed() throws -> [UInt8] {
        try CommittedFile.bytes(path)
    }

    /// The committed version 6 file's bytes.
    static func versionSix() throws -> [UInt8] {
        try CommittedFile.bytes(versionSixPath)
    }

    /// The committed version 1 file's bytes.
    static func versionOne() throws -> [UInt8] {
        try CommittedFile.bytes(versionOnePath)
    }

    /// The committed version 4 file's bytes.
    static func versionFour() throws -> [UInt8] {
        try CommittedFile.bytes(versionFourPath)
    }

    /// The committed version 3 file's bytes.
    static func versionThree() throws -> [UInt8] {
        try CommittedFile.bytes(versionThreePath)
    }

    /// The committed version 2 file's bytes.
    static func versionTwo() throws -> [UInt8] {
        try CommittedFile.bytes(versionTwoPath)
    }

    /// Two sections: the first titled with a quote, a backslash and a
    /// letter that is not ASCII, holding a definition the native arithmetic
    /// answers, two lines the engine answered, one it failed, one that does
    /// not read, one that waits and an empty line; the second untitled,
    /// holding an equation, shown as typed, and two lines operations made
    /// from it, one with an approximate answer. One line was removed, so
    /// the identities have a gap. `y + 1`, which waits, is plotted if
    /// the worksheet is as `version` holds it, and `a`, which was a plain
    /// number before it was √2, has a slider's range, and the last line holds a
    /// point of the graph, its height rounded. In version 6 an inequality
    /// is typed below it, and in version 9 a function defined with `=`, a chain, a
    /// system of an equation and a chain, and one with a blank row, and in version 10
    /// each question of `ReplyCases.held` with its answer.
    static func worksheet(asIn version: Int = 5) async throws -> Worksheet {
        var worksheet = try await Worksheet().typing(
            #"["define","x",["div",1,2]]"#, #"["define","a",["sqrt",2]]"#, #"["add","a","x"]"#, "7",
            #"["ln",0]"#, "1", #"["add","y",1]"#)
        let first = worksheet.sections[0].id
        worksheet = try await worksheet.applying(.removeLine(worksheet.lines[3].id))
            .applying(.editLine(worksheet.lines[5].id, try Typed.unfinished()))
            .applying(.insertLine(.empty, origin: nil, section: first, index: 6))
            .applying(.retitleSection(first, title: #"Kräfte "net" \ N"#))
            .applying(.insertSection(title: "", index: 1))
            .typing(#"["eq",["add",["mul",2,"y"],3],7]"#)
        let equation = worksheet.lines[7]
        let second = worksheet.sections[1].id
        worksheet = try worksheet.applying(
            .insertLine(
                equation.expression,
                origin: Origin(operation: .solve, arguments: [try Typed.structure(#""y""#)], source: equation.id),
                section: second, index: 1)
        ).applying(
            .insertLine(
                try Typed.tree(#"["sin",["degrees",30]]"#),
                origin: Origin(operation: .approximate, arguments: [try Typed.structure("10")], source: equation.id),
                section: second, index: 2))
        var unanswered: Set<LineID> = []
        while let (line, request) = worksheet.asking.first(where: { !unanswered.contains($0.line) }) {
            guard let reply = try reply(to: request, asIn: version) else {
                unanswered.insert(line)
                continue
            }
            worksheet = worksheet.answering(line, request, with: reply)
        }
        if version >= 4 {
            worksheet.sections[0].lines[1].range = try SliderRange(from: "-2.5", to: "4")
        }
        if version >= 3 { worksheet = try worksheet.applying(.plotLine(worksheet.lines[5].id)) }
        if version >= 5 {
            worksheet = try worksheet.applying(
                .insertPoint(
                    across: .init(try Typed.structure(#"["sqrt",2]"#)),
                    height: .init(try Typed.structure(#"["decimal",-7390851332151607,16]"#), isApproximate: true),
                    below: worksheet.lines[9].id))
        }
        if version >= 6 { worksheet = try await worksheet.typing(#"["le","y",["add","x",1]]"#) }
        if version >= 9 {
            worksheet = try await worksheet.typing(
                #"["define",["f","x"],["pow","x",2]]"#, #"["le",["lt",0,"x"],3]"#, system, system)
            let last = worksheet.lines[worksheet.lines.count - 1]
            worksheet = try await worksheet.changing(.editLine(last.id, try Typed.withABlankRow(system)))
        }
        return try version >= 10
            ? ReplyCases.held.reduce(await worksheet.settled) { try $0.answered($1) } : await worksheet.settled
    }

    /// The engine's answer to each request of the example, but `y + 1`'s,
    /// which waits.
    private static func reply(to request: EngineRequest, asIn version: Int) throws -> Answer? {
        let exact = { (expression: String) in EngineResult.Form(try Typed.structure(expression)) }
        let spelt = { (expression: String) in Array(expression.utf8) }
        switch try request.expression.encodedExpression() {
        case spelt(#"["sqrt",2]"#):
            return .result(
                EngineResult(
                    try exact(#"["sqrt",2]"#),
                    otherForms: [.init(try Typed.structure(#"["decimal",1414213562,9]"#), isApproximate: true)],
                    check: .unchecked))
        case spelt(#"["add",["sqrt",2],["div",1,2]]"#):
            return .result(EngineResult(try exact(#"["add",["div",1,2],["sqrt",2]]"#), check: .unchecked))
        case spelt(#"["ln",0]"#): return .failed(.notDefined)
        case spelt(#"["eq",["add",["mul",2,"y"],3],7]"#):
            return .result(
                EngineResult(
                    try exact(#"["eq","y",2]"#), check: .symbolic, remark: version >= 7 ? unnamed : [],
                    onlyWhere: 8...9 ~= version ? try Typed.condition(condition) : nil))
        case spelt(#"["sin",["degrees",30]]"#):
            return .result(
                EngineResult(.init(try Typed.structure(#"["decimal",5,1]"#), isApproximate: true), check: .unchecked))
        default: return nil
        }
    }

    static func text(_ bytes: [UInt8]) -> String {
        AnswerReader.text(bytes[...]) ?? ""
    }

    static func bytes(_ text: String) -> [UInt8] { Array(text.utf8) }

    /// The kind of refusal of `bytes`, or `read` if they are read.
    static func refusal(_ bytes: [UInt8]) -> String {
        do throws(SavedFormRefusal) {
            _ = try Worksheet(saved: bytes)
            return "read"
        } catch {
            return switch error {
            case .tooManyBytes: "tooManyBytes"
            case .newerVersion: "newerVersion"
            case .unreadable: "unreadable"
            case .tree: "tree"
            case .identities: "identities"
            case .structureTooLarge: "structureTooLarge"
            }
        }
    }
}

extension Worksheet {
    /// The worksheet with what `example` asks typed last, and, where it is asked of an
    /// operation, a line the operation made below it, which has its answer.
    func answered(_ example: ReplyCases.Case) throws -> Worksheet {
        let request = try EngineRequest(encoded: example.request)
        guard case .result(let result) = try EngineReply(encoded: example.reply, to: request) else { return self }
        return try answered(request, with: result)
    }

    /// The same of what `request` asks and its `result`.
    func answered(_ request: EngineRequest, with result: EngineResult) throws -> Worksheet {
        let last = sections.count - 1
        let tree = try ExpressionTree(writing: request.expression, ids: IdentitySource())
        var made = try applying(
            .insertLine(tree, origin: nil, section: sections[last].id, index: sections[last].lines.count))
        if request.operation != .simplify {
            let source = made.lines[made.lines.count - 1].id
            made = try made.applying(
                .insertLine(
                    tree, origin: Origin(operation: request.operation, arguments: request.arguments, source: source),
                    section: sections[last].id, index: made.sections[last].lines.count))
        }
        let index = made.sections[last].lines.count - 1
        made.sections[last].lines[index].state = .answered(.result(result), for: request)
        return made
    }
}
