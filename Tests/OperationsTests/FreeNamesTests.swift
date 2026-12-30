import ExpressionCore
import Testing

@testable import Operations

/// The names free in a structure, which are the variables an operation is
/// offered for.
struct FreeNamesTests {
    private func free(_ expression: String) throws -> [String] {
        try Spelt.structure(expression).freeNames.map(\.text)
    }

    @Test func eachNameComesOnceInTheOrderItFirstAppears() throws {
        #expect(try free(#"["add",["mul","y","x"],"y",["pow","z","x"]]"#) == ["y", "x", "z"])
        #expect(try free(#"["eq",["sin","t"],["matrix",["a","b"]]]"#) == ["t", "a", "b"])
        #expect(try free(#"["system",["eq","y","x"],["le",["lt",0,"z"],"y"]]"#) == ["y", "x", "z"])
    }

    @Test func aFunctionsNameAndAConstantAreNotNames() throws {
        #expect(try free(#"["sin",["constant","pi"]]"#).isEmpty)
        #expect(try free(#"["f","x"]"#) == ["x"])
    }

    @Test func aVariableWithLimitsIsBoundInItsBodyAndFreeInItsLimits() throws {
        #expect(try free(#"["integral",["mul","a","x"],"x",0,"x"]"#) == ["a", "x"])
        #expect(try free(#"["integral",["mul","a","x"],"x",0,1]"#) == ["a"])
        #expect(try free(#"["sum",["pow","k","m"],"k",1,"n"]"#) == ["m", "n"])
        #expect(try free(#"["product","k","k",1,"k"]"#) == ["k"])
        #expect(try free(#"["limit",["div","h","x"],"h","x"]"#) == ["x"])
    }

    @Test func theVariableOfAnIndefiniteIntegralOrADerivativeIsFree() throws {
        #expect(try free(#"["integral",["pow","x",2],"x"]"#) == ["x"])
        #expect(try free(#"["derivative",["mul","a","t"],"t"]"#) == ["a", "t"])
        #expect(try free(#"["derivative",["mul","a","t"],"x"]"#) == ["a", "t", "x"])
    }

    @Test func aStructureAtTheDepthBoundIsWalked() throws {
        var structure = try Spelt.structure(#""x""#)
        for _ in 1..<Structure.maximumDepth { structure = .operation(.abs, [structure]) }
        #expect(try Structure(encoded: try structure.encoded()) == structure)
        #expect(structure.freeNames.map(\.text) == ["x"])
    }
}
