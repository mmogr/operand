import ExpressionCore
import Testing

@testable import Worksheet

/// What a line uses, and which lines above it say what that is.
struct LineUsesTests {
    @Test func aLineUsesItsFreeNamesAndTheFunctionsItCallsAndNoneOfItsOwn() async throws {
        let lines = try await Worksheet().keying("a:2b", "f(x):ax+c", "f(t)+1", "3+", "").typing(
            #"["sum",["mul","k","a"],"k",1,"n"]"#
        ).lines
        let uses = lines.map { $0.uses.map(\.text).sorted() }
        #expect(uses == [["b"], ["a", "c"], ["f", "t"], [], [], ["a", "n"]])
    }

    @Test func theDefinitionsALineUsesAreThoseItReachesAndNotASecondOfTheSameName() async throws {
        let worksheet = try await Worksheet().keying("a:1", "a:2", "z:9", "b:2a", "f(x):bx", "f(t)", "a:3")
        let section = worksheet.sections[0]
        #expect(section.definitions(usedBy: [5]).map(\.index) == [4, 3, 0])
        #expect(section.definitions(usedBy: [2]).isEmpty && section.definitions(usedBy: []).isEmpty)
        #expect(section.definitions(usedBy: [2, 3]).map(\.index) == [0])
    }
}
