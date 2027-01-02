import ExpressionCore
import Testing

@testable import Operations

/// The letters a system is solved for as it is typed.
struct SystemUnknownsTests {
    private static func letters(_ rows: String, above: String = "") throws -> SystemLetters? {
        SystemLetters(
            of: try SystemToSolve(rows: rows, wanted: "").system, besides: Set(SystemToSolve.names(above)))
    }

    private static func unknowns(_ rows: String) throws -> [String] {
        try #require(try letters(rows)).unknowns.map(\.text)
    }

    /// Those the rule misses say what it gives in place of what is wanted, so that a change
    /// of the rule that mends one, or breaks another, is seen.
    @Test func theRulePicksWhatAPersonWants() throws {
        #expect(SystemToSolve.sixty.count == 60)
        for one in SystemToSolve.sixty {
            let letters = try #require(
                SystemLetters(of: try one.system, besides: Set(SystemToSolve.names(one.above))), "\(one.rows)")
            #expect(Set(letters.unknowns) == Set(SystemToSolve.names(one.ruleGives ?? one.wanted)), "\(one.rows)")
            #expect(one.ruleGives != one.wanted, "\(one.rows)")
        }
        #expect(SystemToSolve.sixty.filter { $0.ruleGives != nil }.count <= 4)
    }

    /// x, y and z, then those alone on a left side as their rows come, then the others.
    @Test func theyComeInTheOrderAnAnswerIsWritten() throws {
        #expect(try Self.unknowns("y+x=3;y-x=1") == ["x", "y"])
        #expect(try Self.unknowns("C=500+3n;R=8n;C=R") == ["C", "R", "n"])
        #expect(try Self.unknowns("s=t+u;y=x+t;x=1;t=2") == ["x", "y", "s", "t"])
        let letters = try #require(try Self.letters("y=mx+c;y=0"))
        #expect(letters.all.map(\.text) == ["x", "y", "m", "c"])
    }

    /// A row with nothing to find in it could only be true or false.
    @Test func eachRowHasAnUnknownOfItsOwn() throws {
        #expect(try Self.unknowns("a+b=5;c+d=1") == ["a", "c"])
        #expect(try Self.unknowns("x+c=1;a+b=5") == ["x", "a"])
        #expect(try Self.unknowns("Q=a-bP;Q=10+P") == ["Q", "P"])
    }

    @Test func aLetterWithAValueAboveIsNotFound() throws {
        let letters = try #require(try Self.letters("x+y=3;x+2y=a", above: "x"))
        #expect(letters.all.map(\.text) == ["y", "a"] && letters.unknowns.map(\.text) == ["y", "a"])
        #expect(try Self.letters("x+y=3;x=2", above: "x y") == nil)
        #expect(try Self.letters("1+1=2;2=2") == nil)
    }

    @Test func onlyASystemOfEquationsHasThem() throws {
        #expect(try Self.letters("x+y=3;x<2") == nil)
        #expect(try Self.letters("x+y=3;0<x<2") == nil)
        #expect(SystemLetters(of: try Spelt.structure(#"["eq",["add","x","y"],3]"#)) == nil)
    }

    /// As many as a brace holds, each with a letter of its own.
    @Test func tenRowsHaveTen() throws {
        let ten = (0..<10).map { "\(Array("abcdghjklm")[$0])+\(Array("bcdghjklma")[$0])=1" }.joined(separator: ";")
        #expect(try Self.unknowns(ten).count == 10)
    }
}
