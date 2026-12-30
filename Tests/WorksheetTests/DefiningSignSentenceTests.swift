import EngineInterface
import ExpressionCore
import Testing

@testable import Worksheet

/// What a line says of the `=` after `f(x)`, which is drawn the same whether it
/// defines or equates. Each line is typed key by key as the app types it, and
/// `:` is the key `:=`.
struct DefiningSignSentenceTests {
    private static let above = "f(x)=x^2"

    /// What each of `lines` says where an answer would be, with the native
    /// arithmetic worked out and nothing asked of the engine.
    private static func said(_ lines: String...) async throws -> [String?] {
        try await Worksheet().pressing(lines).settled.lines.map(\.sentence)
    }

    @Test func aDefinitionAndAnEquationSayWhichTheyAreAndNoOtherLineDoes() async throws {
        #expect(try await Self.said(Self.above, "f(3)", "f(x)=4") == ["defines f", nil, "equation"])
        #expect(try await Self.said("g(x,y)=x+y", "g(x,y)=3", "h(t):t") == ["defines g", "equation", "defines h"])
        #expect(try await Self.said("a:5", "a(x)=6", "b(x)=6") == [nil, "equation", "defines b"])
        // None of these starts as f(x) and =, or could be taken for a definition.
        for line in ["y=x^2", "a=5", "a:5", "y=f(x)", "f(2)=4", "2f(x)=8", "f(x)<4", "$x>=1", "f(3)", ""] {
            let said = try await Self.said(Self.above, line)
            #expect(said == ["defines f", nil], "\(line)")
        }
    }

    /// The first of the two is refused as its right side is not there yet.
    @Test func aLineThatIsRefusedSaysWhyAndNotWhatItsSignMeans() async throws {
        #expect(try await Self.said("f(x)=") == ["This operator has nothing on one side of it."])
        #expect(try await Self.said("f(x)=f(x)+1") == ["The name f is defined in terms of itself."])
        let worksheet = try Worksheet().pressing([Self.above, "f(x)=4"])
        let alone = try worksheet.applying(.removeLine(worksheet.lines[0].id))
        #expect(
            alone.lines.map(\.sentence) == [
                "No line above defines f. To define it here, delete the = and type it again."
            ]
        )
    }

    /// `f(x) := 7` is drawn as the equation is, so a second one says how it can be
    /// one, and typed so it is; `a := 5` and `f := 5` are drawn as they are.
    @Test func aSecondDefinitionDrawnAsAnEquationSaysHowToMakeItOne() async throws {
        let twice = "The name f is defined already in this section."
        let how = " To make this an equation, delete the = and type it again."
        for first in [Self.above, "f(x):x^2", "f:3"] {
            let worksheet = try Worksheet().pressing([first, "f(x):7"])
            #expect(await worksheet.settled.lines[1].sentence == twice + how, "\(first)")
            let equated = try worksheet.pressing("~=", on: worksheet.lines[1].id, from: Cursor(slot: .root, offset: 3))
            #expect(await equated.settled.lines[1].sentence == "equation", "\(first)")
        }
        #expect(try await Self.said(Self.above, "f:5").last == twice)
        #expect(try await Self.said("f:3", "f:5").last == twice)
    }

    /// `a := √2` waits for the engine, and a definition that uses a says already
    /// that it is one, so its row stays as it is as the value comes.
    @Test func aDefinitionThatWaitsForANameSaysItIsOne() throws {
        let lines = try Worksheet().pressing(["a:√2", "f(x)=ax", "f(x)=a", "f(3)"]).lines
        #expect(lines.map(\.state.isWaiting) == [true, true, true, true])
        #expect(lines.map(\.sentence) == [nil, "defines f", "equation", nil])
    }

    /// The line Solve adds holds the equation too, and has an answer to come.
    @Test func aLineAnOperationMadeSaysNothingOfItsSign() throws {
        let worksheet = try Worksheet().pressing([Self.above, "f(x)=4"])
        let equation = worksheet.lines[1]
        let variable = try #require(Name("x"))
        let origin = Origin(operation: .solve, arguments: [.name(variable)], source: equation.id)
        let solved = try worksheet.applying(
            .insertLine(equation.expression, origin: origin, section: worksheet.sections[0].id, index: 2))
        #expect(solved.lines[2].state.isWaiting && solved.lines.map(\.sentence) == ["defines f", "equation", nil])
    }
}
