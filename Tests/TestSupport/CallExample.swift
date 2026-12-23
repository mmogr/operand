import EngineInterface
import ExpressionCore
import Operations

/// What the lines below `f(x) := x² + 1` ask the engine once the call in
/// them is replaced by what the function gives, with the result it is to
/// give. The worksheet's tests hold that typed lines ask exactly these, and
/// the engine's tests that the real engine answers them so: the two halves
/// meet here, as the engine's tests may not import the worksheet.
public struct CallExample: Sendable {
    public let request: EngineRequest
    /// The result's first form.
    public let result: Structure

    /// The integral of f(t) from 0 to 1 by t, which is 4/3.
    public static func integral() throws -> CallExample {
        CallExample(
            request: EngineRequest(
                operation: .simplify,
                expression: try structure(#"["integral",["add",["pow","t",2],1],"t",0,1]"#), arguments: []),
            result: try structure(#"["div",4,3]"#))
    }

    /// Solving f(x) = 5 for x, which gives −2 and 2.
    public static func equation() throws -> CallExample {
        CallExample(
            request: EngineRequest(
                operation: .solve, expression: try structure(#"["eq",["add",["pow","x",2],1],5]"#),
                arguments: [try structure(#""x""#)]),
            result: try structure(#"["list",["eq","x",-2],["eq","x",2]]"#))
    }

    private static func structure(_ expression: String) throws -> Structure {
        try Structure(encoded: Array(#"{"version":1,"expression":\#(expression)}"#.utf8))
    }
}
