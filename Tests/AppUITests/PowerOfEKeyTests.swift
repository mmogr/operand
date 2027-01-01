import EngineInterface
import ExpressionCore
import TestSupport
import Testing

@testable import AppUI
@testable import Worksheet

/// The key eˣ, the e it offers and ln beside it type as the keys that Basic and More
/// had for them did, each in one step to undo.
@MainActor struct PowerOfEKeyTests {
    @Test func eachTypesWhatItShowsAnywhereInALineInOneStep() throws {
        for (key, edit) in [
            ("e to a power", Edit.insertPowerOfE), ("the constant e", .insert(.constant(.euler))),
            ("natural log", .insertTemplate(.function(try #require(Name("ln"))))),
        ] {
            for before in [[], ["2"], ["fraction"]] {
                let session = try SessionTests.typed(before)
                let (editor, steps) = (session.editor, session.history.depth)
                let typed = try editor.tree.applying(edit, at: editor.cursor, ids: IdentitySource(after: editor.tree))
                try FunctionKeyTests.press([key], in: session)
                #expect(session.lines[0].expression.hasSameContent(as: typed.tree), "\(key) after \(before)")
                #expect(session.history.depth == steps + 1)
                session.undo()
                #expect(session.lines[0].expression.hasSameContent(as: editor.tree), "\(key) after \(before)")
            }
        }
    }

    @Test func lnAndThePowerOfETakeTheSelection() throws {
        for (key, start) in [("natural log", #"["ln","#), ("e to a power", #"["pow",["constant","e"],"#)] {
            let session = try SessionTests.typed(["x", "plus", "1"])
            try SessionTests.selectAll(session)
            try FunctionKeyTests.press([key], in: session)
            let meaning = try SessionTests.structure(start + #"["add","x",1]]"#)
            #expect(try session.lines[0].expression.read() == meaning, "\(key)")
        }
    }

    /// No key types it, and it reads, is said and asks what it did.
    @Test func aSavedLineWithExpOpensAsItWas() throws {
        let exponential = try SessionTests.structure(#"["exp","x"]"#)
        let empty = Worksheet()
        let worksheet = try empty.applying(
            .insertLine(
                try ExpressionTree(writing: exponential, ids: IdentitySource()), origin: nil,
                section: empty.sections[0].id, index: 0))
        let read = try Worksheet(saved: worksheet.saved())
        #expect(read == worksheet)
        let line = read.sections[0].lines[0]
        #expect(try line.expression.read() == exponential && line.expression.spokenForm() == "exponential of x")
        #expect(line.state == .waiting(EngineRequest(operation: .simplify, expression: exponential, arguments: [])))
    }
}
