import EngineInterface
import ExpressionCore
import Operations
import Testing

@testable import Worksheet

/// A system is solved for the letters its badge names, or for others of its letters, by one
/// question to the engine; a letter with a value above is that number, and the line says so.
struct SolvedSystemTests {
    private static let system = #"["system",["eq",["add","x","y"],3],["eq",["add","x",["mul",-1,"y"]],1]]"#
    private static let line = #"["system",["eq","y",["add",["mul","m","x"],"c"]],["eq","y",0]]"#

    private static func whole(_ line: Line) throws -> SelectionLevel {
        let whole = Selection(slot: .root, range: 0..<line.expression.root.nodes.count)
        return try #require(line.expression.path(from: whole, with: line.names).first)
    }

    /// The worksheet with its last line solved for what its badge names, or for `letters`.
    private static func solved(_ worksheet: Worksheet, for letters: String? = nil) throws -> Worksheet {
        let line = try #require(worksheet.lines.last)
        let level = try whole(line)
        var offer = try #require(line.offers(for: level).first)
        if let letters {
            var choice = try #require(LetterChoice(on: level, in: line))
            for name in choice.letters where choice.chosen.contains(name) != letters.contains(name.text) {
                choice.toggle(name)
            }
            offer = try #require(choice.offer)
        }
        return try worksheet.applying(try worksheet.operating(offer, on: level.selection, in: line.id))
    }

    private static func asks(_ line: Line?) -> EngineRequest? {
        if case .waiting(let request)? = line?.state { request } else { nil }
    }

    @Test func theEngineIsAskedForTheLettersTogetherOrForOneByItsName() async throws {
        let typed = try await Worksheet().typing(Self.system)
        #expect(typed.lines[0].state == .asTyped && typed.lines[0].sentence == nil)
        let made = try Self.solved(typed)
        #expect(made.lines[1].origin?.arguments == [try Typed.structure(#"["list","x","y"]"#)])
        #expect(
            Self.asks(made.lines[1])
                == EngineRequest(
                    operation: .solve, expression: try Typed.structure(Self.system),
                    arguments: [try Typed.structure(#"["list","x","y"]"#)]))
        let named = try await Worksheet().typing(Self.line)
        let one = try Self.solved(named, for: "c")
        #expect(Self.asks(one.lines[1])?.arguments == [try Typed.structure(#""c""#)])
        let three = try Self.solved(named, for: "ymc")
        #expect(Self.asks(three.lines[1])?.arguments == [try Typed.structure(#"["list","y","m","c"]"#)])
    }

    /// There is nothing to choose where every letter is found already.
    @Test func otherLettersAreForASystemThatHasThem() async throws {
        let typed = try await Worksheet().typing(Self.system)
        #expect(LetterChoice(on: try Self.whole(typed.lines[0]), in: typed.lines[0]) == nil)
        let wide = try await Worksheet().typing(
            #"["system",["eq",["add","x","y","z"],6],["eq",["add","x",["mul",-1,"y"]],2]]"#)
        #expect(LetterChoice(on: try Self.whole(wide.lines[0]), in: wide.lines[0])?.letters.count == 3)
        let named = try await Worksheet().typing(Self.line)
        var choice = try #require(LetterChoice(on: try Self.whole(named.lines[0]), in: named.lines[0]))
        #expect(
            choice.letters.map(\.text) == ["x", "y", "m", "c"] && choice.chosen == Set(["x", "y"].map { Name($0)! }))
        for name in choice.chosen { choice.toggle(name) }
        #expect(choice.offer == nil)
        choice.toggle(Name("w")!)
        #expect(choice.chosen.isEmpty)
    }

    @Test func aLetterWithAValueAboveIsThatNumberAndTheLineSaysSo() async throws {
        for (above, said) in [
            ([#"["define","x",2]"#], "x is 2, from above"),
            ([#"["define","x",["div",-1,2]]"#, #"["define","c",4]"#], "x is −1/2 and c is 4, from above"),
            ([#"["define","x","a"]"#], "x has a value above"),
            ([#"["define","x",123456789]"#, #"["define","m",1]"#], "m and x have values above"),
        ] {
            var worksheet = Worksheet()
            for line in above { worksheet = try await worksheet.typing(line) }
            worksheet = try await worksheet.typing(Self.line)
            #expect(worksheet.lines.last?.sentence == said, "\(above)")
            let made = try Self.solved(worksheet)
            let solve = try #require(made.lines.last)
            #expect(solve.valuesAbove == said && !solve.origin!.variables.contains(Name("x")!), "\(above)")
            #expect(Self.asks(solve)?.expression.freeNames.contains(Name("x")!) == false, "\(above)")
        }
        // Not of an equation, or of a system that uses none.
        let plain = try await Worksheet().typing(#"["define","a",2]"#, #"["eq","a","x"]"#, Self.system)
        #expect(plain.lines.map(\.valuesAbove) == [nil, nil, nil])
    }

    /// The equation is left to say so, as one solved for a letter is.
    @Test func anUnknownThatIsDefinedLaterRefusesTheLine() async throws {
        let made = try Self.solved(try await Worksheet().typing(Self.system))
        let defined = try await made.changing(
            .insertLine(
                try Typed.tree(#"["define","y",1]"#), origin: nil, section: made.sections[0].id, index: 0))
        #expect(defined.lines[2].state.sentence == "y is defined above, so it cannot be the variable here.")
        #expect(defined.lines[2].valuesAbove == nil && defined.lines[1].sentence == "y is 1, from above")
    }

    @Test func aFunctionInARowIsWhatItIsDefinedAs() async throws {
        let worksheet = try await Worksheet().typing(
            #"["define",["f","t"],["mul",2,"t"]]"#, #"["system",["eq","y",["f","x"]],["eq","x",3]]"#)
        let made = try Self.solved(worksheet)
        #expect(
            Self.asks(made.lines.last)?.expression
                == (try Typed.structure(#"["system",["eq","y",["mul",2,"x"]],["eq","x",3]]"#)))
    }

    /// A row not typed yet says what is missing, and an inequality that it stays as it is.
    @Test func aSystemThatCannotBeSolvedIsOfferedNothing() async throws {
        let blank = Worksheet()
        let worksheet = try blank.applying(
            .insertLine(
                try Typed.withABlankRow(Self.system), origin: nil, section: blank.sections[0].id, index: 0))
        #expect(worksheet.lines[0].offers(for: try Self.whole(worksheet.lines[0])).isEmpty)
        #expect(worksheet.lines[0].state.sentence != nil)
        let open = try await Worksheet().typing(#"["system",["eq","x","y"],["lt","x",2]]"#)
        let level = try Self.whole(open.lines[0])
        #expect(open.lines[0].offers(for: level).isEmpty && LetterChoice(on: level, in: open.lines[0]) == nil)
        #expect(open.lines[0].sentence(for: level) == "A brace with an inequality is not solved.")
        let given = try await Worksheet().typing(#"["define","x",2]"#, #"["system",["eq","x",2],["eq","x",3]]"#)
        #expect(given.lines[1].sentence(for: try Self.whole(given.lines[1])) == "Every letter here has a value above.")
    }

    /// Only a letter of the line is solved for.
    @Test func anOfferForWhatTheSystemHasNotIsRefused() async throws {
        let worksheet = try await Worksheet().typing(Self.system)
        let other = try await Worksheet().typing(Self.line)
        let offer = try #require(other.lines[0].offers(for: try Self.whole(other.lines[0])).first)
        let level = try Self.whole(worksheet.lines[0])
        // The same letters are, whatever line they were offered on.
        #expect(throws: Never.self) { try worksheet.operating(offer, on: level.selection, in: worksheet.lines[0].id) }
        var choice = try #require(LetterChoice(on: try Self.whole(other.lines[0]), in: other.lines[0]))
        choice.toggle(Name("m")!)
        let withM = try #require(choice.offer)
        #expect(throws: ChangeRefusal.notOffered) {
            try worksheet.operating(withM, on: level.selection, in: worksheet.lines[0].id)
        }
    }

    /// What it is solved for, and its answer: for several letters in version 10, and for one
    /// in 9, whose apps kept an answer to a system.
    @Test func aSystemSolvedIsSavedAndReadBackWithItsAnswer() async throws {
        let answers = [
            ("", #"["system",["eq","x",2],["eq","y",1]]"#, 10),
            ("x", #"["eq","x",2]"#, 9),
        ]
        for (letters, answer, version) in answers {
            var typed = try await Worksheet().typing(Self.system)
            if !letters.isEmpty {
                typed = try await Worksheet().typing(#"["define","y",1]"#, Self.system)
            }
            let made = try Self.solved(typed)
            let line = try #require(made.lines.last)
            let request = try #require(Self.asks(line))
            let result = EngineResult(EngineResult.Form(try Typed.structure(answer)), check: .symbolic)
            let answered = made.answering(line.id, request, with: .result(result))
            let saved = try answered.saved()
            #expect(SavedExample.text(saved).hasPrefix(#"{"version":\#(version),"#), "\(letters)")
            let read = await Settling.natively(try Worksheet(saved: saved))
            #expect(read == answered && read.lines.last?.state == .answered(.result(result), for: request))
        }
    }
}
