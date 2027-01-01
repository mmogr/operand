import ExpressionCore
import Testing

@testable import Worksheet

/// The Variables panel's list: each section's names and values, in order,
/// a failed definition with its sentence, and a name once.
struct VariablesTests {
    static func maths(_ expression: String) throws -> AnswerForm {
        AnswerForm(content: .maths(try Typed.tree(expression)), isApproximate: false)
    }

    @Test func eachSectionListsItsNamesInOrderWithTheirValues() async throws {
        let worksheet = try await Worksheet().typing(
            #"["define","x",["div",1,3]]"#, #"["add","x",1]"#, #"["define","y",["mul","x",3]]"#
        ).applying(.insertSection(title: "Second", index: 1)).typing(#"["define","x","pi"]"#)
        let listed = worksheet.variables()
        #expect(listed.map(\.title) == ["", "Second"])
        #expect(listed[0].names.map(\.name.text) == ["x", "y"])
        #expect(listed[0].names.map(\.line) == [worksheet.lines[0].id, worksheet.lines[2].id])
        #expect(listed[0].names.map(\.value) == [try Self.maths(#"["div",1,3]"#), try Self.maths("1")])
        #expect(listed[1].names.map(\.value) == [try Self.maths(#""pi""#)])
        #expect(listed.flatMap(\.names).allSatisfy { $0.sentence == nil })
    }

    @Test func aFailedDefinitionIsListedWithItsSentenceAndASecondIsNotListed() async throws {
        let worksheet = try await Worksheet().typing(
            #"["define","x",["div",1,0]]"#, #"["define","x",2]"#, #"["define","z",["add","z",1]]"#,
            #"["define",["sin","x"],"x"]"#)
        let names = worksheet.variables()[0].names
        #expect(names.map(\.name.text) == ["x", "z", "sin"])
        #expect(names.map(\.line) == [worksheet.lines[0].id, worksheet.lines[2].id, worksheet.lines[3].id])
        #expect(names.allSatisfy { $0.value == nil })
        #expect(
            names.map(\.sentence) == [
                "This divides by zero.", "z is defined in terms of itself.",
                "sin is a function already. Use another name.",
            ])
    }

    /// Each value is in the form its line was turned to, and only a number says that
    /// it is one, which its decimal can take the place of.
    @Test func aValueIsInTheFormItsLineIsTurnedTo() async throws {
        let worksheet = try await Worksheet().typing(
            #"["define","a",["div",1,3]]"#, #"["define","b",["mul",2,"x"]]"#, #"["define","c",["matrix",[1,2]]]"#)
        var shown = ShownForms()
        func names() -> [Variable] { worksheet.variables(in: shown)[0].names }
        #expect(names()[0].value == (try Self.maths(#"["div",1,3]"#)))
        #expect(names().map(\.isExactNumber) == [true, false, false])
        #expect(names()[0].decimal == worksheet.lines[0].state.forms[1])
        shown.turn(worksheet.lines[0])
        #expect(names()[0].value == worksheet.lines[0].state.forms[1] && !names()[0].isExactNumber)
        shown.turn(worksheet.lines[0])
        #expect(names()[0].value == (try Self.maths(#"["div",1,3]"#)))
    }

    @Test func aDefinitionStillWaitingHasNoValueAndNoSentence() throws {
        let worksheet = try Worksheet().applying(
            .insertLine(
                try Typed.tree(#"["define","w",["sqrt",2]]"#), origin: nil, section: Worksheet().sections[0].id,
                index: 0))
        let name = try #require(worksheet.variables()[0].names.first)
        #expect(name.value == nil && name.sentence == nil)
    }

    @Test func aLineThatDoesNotReadOrThatAnOperationMadeDefinesNothing() async throws {
        let typed = try await Worksheet().typing(#"["define","x",2]"#)
        let source = typed.lines[0]
        let made = try typed.applying(
            .insertLine(
                source.expression, origin: Origin(operation: .simplify, arguments: [], source: source.id),
                section: typed.sections[0].id, index: 1)
        ).applying(.insertLine(try Typed.unfinished(), origin: nil, section: typed.sections[0].id, index: 2))
        #expect(made.variables()[0].names.map(\.line) == [source.id])
        #expect(Worksheet().variables().map(\.names) == [[]])
    }
}
