import EngineInterface
import ExpressionCore

/// Requests for a result's other forms, each with the reply the engine is
/// to give, which `fixtures/expressions.json` holds for the Swift tests and
/// the engine's own: a number that is not rational, with its decimal; a
/// polynomial with its factored form; a product with its expanded form; one
/// that has both; ones that have none; and solutions, with their decimals.
public struct FormsExample: Sendable {
    public let name: String
    public let request: FormsRequest
    public let result: EngineResult

    public static var all: [FormsExample] {
        get throws {
            [
                try example(
                    "a root that is not rational", #"["mul",2,["sqrt",2]]"#,
                    approximately: #"["decimal",282842712474619009760337744842,29]"#),
                try example(
                    "a polynomial", #"["add",["pow","x",2],-1]"#, #"["mul",["add","x",-1],["add","x",1]]"#),
                try example(
                    "a product", #"["mul",["add","x",1],["add","x",2]]"#,
                    #"["add",["pow","x",2],["mul",3,"x"],2]"#),
                try example(
                    "a sum of a product", #"["add",["mul","x",["add","x",1]],"x"]"#,
                    #"["mul","x",["add","x",2]]"#, #"["add",["pow","x",2],["mul",2,"x"]]"#),
                try example("a whole number", "7"),
                try example("an equation", #"["eq","x",2]"#),
                try example(
                    "solutions of which one is not rational", #"["list",["eq","x",2],["eq","x",["sqrt",2]]]"#,
                    approximately:
                        #"["list",["eq","x",2],["eq","x",["decimal",141421356237309504880168872421,29]]]"#),
            ]
        }
    }

    private static func example(
        _ name: String, _ first: String, approximately decimal: String? = nil, _ others: String...
    ) throws -> FormsExample {
        let expression = try structure(first)
        let approximate = try decimal.map { [EngineResult.Form(try structure($0), isApproximate: true)] } ?? []
        let exact = try others.map { EngineResult.Form(try structure($0)) }
        return FormsExample(
            name: name, request: FormsRequest(expression),
            result: EngineResult(.init(expression), otherForms: approximate + exact, check: .unchecked))
    }

    private static func structure(_ expression: String) throws -> Structure {
        try Structure(encoded: Array(#"{"version":1,"expression":\#(expression)}"#.utf8))
    }
}
