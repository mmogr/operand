import EngineInterface
import ExpressionCore
import Testing

/// A line is built once as the app reads its powers, and every operation but
/// solve works on that through the real engine: an odd root of a number below
/// 0 is the real root, and SymPy, which joins the powers of one thing by rules
/// that hold of principal roots alone, joins none with it.
@Suite(.serialized, .timeLimit(.minutes(5)))
struct OddRootTests {
    private static let owner = RequestOwner(1)
    private static let third = #"["root","a",3]"#
    private static let sixth = #"["root","a",6]"#

    private static func structure(_ expression: String) throws -> Structure {
        try Structure(encoded: Array(#"{"version":1,"expression":\#(expression)}"#.utf8))
    }

    @Test func simplifyingJoinsNoOddRootWithAPowerThatWouldBeReadOtherwise() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let (third, sixth, above) = (Self.third, Self.sixth, #"["add",["pow","a",2],1]"#)
        // SymPy has √a for the first, which the line is not where a is below 0, and a^(2/3) for the third.
        let lines = [
            (#"["mul",\#(third),\#(sixth)]"#, #"["mul",\#(sixth),\#(third)]"#),
            (#"["div",["sqrt","a"],\#(third)]"#, #"["div",["sqrt","a"],\#(third)]"#),
            (#"["mul",["sqrt","a"],\#(sixth)]"#, #"["pow",\#(sixth),4]"#),
            (#"["pow",["sqrt","a"],["div",2,3]]"#, #"["pow",\#(sixth),2]"#),
            (#"["add",["mul",\#(third),\#(sixth)],"a","a"]"#, #"["add",["mul",\#(sixth),\#(third)],["mul",2,"a"]]"#),
            // Each of these reads the same once its powers are joined.
            (#"["mul",["sqrt","a"],["sqrt","a"]]"#, #""a""#), (#"["mul",\#(third),\#(third),\#(third)]"#, #""a""#),
            (#"["mul",\#(third),["root","a",5]]"#, #"["pow","a",["div",8,15]]"#),
            (#"["root",["sqrt","a"],3]"#, sixth), (#"["root",["pow","a",3],3]"#, #""a""#),
            (#"["mul",["root",\#(above),3],["root",\#(above),6]]"#, #"["sqrt",\#(above)]"#),
        ]
        for (line, simplified) in lines {
            let request = EngineRequest(operation: .simplify, expression: try Self.structure(line), arguments: [])
            let result = try await queue.submit(request, for: Self.owner).result
            #expect(result.forms.first?.expression == (try Self.structure(simplified)), "\(line)")
        }
    }

    /// A request in its encoded form, read: the operation by its identifier.
    private static func request(
        _ operation: String, _ expression: String, _ arguments: String...
    ) throws -> EngineRequest {
        let asked = #""operation":"\#(operation)","expression":\#(expression)"#
        return try EngineRequest(
            encoded: Array(#"{"version":5,\#(asked),"arguments":[\#(arguments.joined(separator: ","))]}"#.utf8))
    }

    /// ∛a·⁶√a is √a to SymPy, and (⁶√(−1))², which is ½ + (√3/2)i, is ∛(−1)
    /// to it, which the app reads as −1.
    @Test func everyOperationWorksOnALineAsTheAppReadsItsRoots() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let (third, sixth, name) = (Self.third, Self.sixth, #""a""#)
        let (line, stays) = (#"["mul",\#(third),\#(sixth)]"#, #"["mul",\#(sixth),\#(third)]"#)
        let turned = #"["pow",["root",-1,6],2]"#
        let root = #"["sqrt",["mul",-1,"b"]]"#
        let (cubed, fifth) = (#"["pow",["add","a","b"],["div",3,2]]"#, #"["pow",["add","a","b"],["div",5,2]]"#)
        let asked = [
            (try Self.request("expand", line), stays), (try Self.request("factor", line), stays),
            (try Self.request("differentiate", line, name), #"["div",\#(third),["mul",2,["pow","a",["div",5,6]]]]"#),
            (try Self.request("substitute", line, name, "-64"), #"["mul",-8,["root",-1,6]]"#),
            (try Self.request("substitute", third, name, "-8"), "-2"),
            (try Self.request("expand", #"["pow",["sqrt","a"],["div",2,3]]"#), #"["pow",\#(sixth),2]"#),
            (try Self.request("simplify", turned), turned), (try Self.request("expand", turned), turned),
            (try Self.request("integrate", third, name), #"["div",["mul",3,["pow","a",["div",4,3]]],4]"#),
            (
                // SymPy's own has the line for its slope on one side of 0 alone.
                try Self.request("integrate", #"["mul","a",["sqrt",["add","a","b"]]]"#, name),
                #"["add",["div",["mul",-2,"b",\#(cubed)],3],["div",["mul",2,\#(fifth)],5]]"#
            ),
            (try Self.request("series", #"["root",["add","a",-1],3]"#, name, "1"), #"["add",["div","a",3],-1]"#),
            (
                // √(b²) is b to SymPy, and √(b(a − 1)) is i·√b·√(1 − a), which is so where b is above 0 alone.
                try Self.request("series", #"["pow",["add",["sqrt",["pow","b",2]],"a"],2]"#, name, "2"),
                #"["add",["pow","a",2],["mul",2,"a",["sqrt",["pow","b",2]]],["pow","b",2]]"#
            ),
            (
                try Self.request("series", #"["sqrt",["mul","b",["add","a",-1]]]"#, name, "1"),
                #"["add",["div",["mul",-1,"a",\#(root)],2],\#(root)]"#
            ),
        ]
        for (request, given) in asked {
            let result = try await queue.submit(request, for: Self.owner).result
            #expect(result.forms.first?.expression == (try Self.structure(given)), "\(request)")
        }
        // The other forms of a result are of the line as it is read, and it is its own first form.
        for (expression, first) in [(line, stays), (#"["pow",\#(sixth),4]"#, #"["pow",\#(sixth),4]"#)] {
            let forms = try await queue.submit(FormsRequest(try Self.structure(expression)), for: Self.owner).result
            #expect(forms.forms.map(\.expression) == [try Self.structure(first)], "\(expression)")
        }
        // SymPy's antiderivative of (a^(5/6) + 1)² is not one of the line.
        let squared = #"["pow",["add",["mul",\#(third),["sqrt","a"]],1],2]"#
        await #expect(throws: EngineError.failed(.checkFailed)) {
            try await queue.submit(try Self.request("integrate", squared, name), for: Self.owner).result
        }
    }

    /// SymPy makes a power of its own, the principal one, where a value is put
    /// into an exponent, where a series joins the powers of a name, and of
    /// what an integral came to or a number it has no sign for.
    @Test func aPowerSymPyMakesOnceTheLineIsBuiltIsReadAsTheLineIs() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let (third, square) = (#"["div",1,3]"#, #"["root",["pow","a",2],3]"#)
        let integral = #"["integral",["root","x",3],"x",-8,0]"#
        // −2, of which SymPy tells no sign as it stands.
        let below = #"["mul",["pow",["add",1,["constant","i"]],2],["constant","i"]]"#
        let less = #"["add",["exp","b"],-1]"#
        let asked = [
            (try Self.request("substitute", #"["pow","a","b"]"#, #""b""#, third), Self.third),
            (try Self.request("substitute", #"["root","a","b"]"#, #""b""#, "3"), Self.third),
            (try Self.request("substitute", #"["pow",-8,"b"]"#, #""b""#, third), "-2"),
            (
                try Self.request("series", #"["pow",["add","x",\#(square)],2]"#, #""x""#, "2"),
                #"["add",["pow","a",["div",4,3]],["mul",2,["pow","a",["div",2,3]],"x"],["pow","x",2]]"#
            ),
            (
                try Self.request("series", #"["div",1,["add",["root",["add","x",1],3],-1]]"#, #""x""#, "1"),
                #"["add",["div",["mul",-2,"x"],9],1,["div",3,"x"]]"#
            ),
            (try Self.request("simplify", #"["root",\#(integral),3]"#), #"["mul",-1,["root",12,3]]"#),
            (try Self.request("simplify", #"["root",\#(below),3]"#), #"["mul",-1,["root",2,3]]"#),
            // ¹²√(−1)·√a·¹²√(1 − eᵇ) to SymPy's simplify, which the line is not where b is above 0.
            (
                try Self.request("simplify", #"["mul",["root",["root",\#(less),4],3],["sqrt","a"]]"#),
                #"["mul",["sqrt","a"],["root",\#(less),12]]"#
            ),
        ]
        for (request, given) in asked {
            let result = try await queue.submit(request, for: Self.owner).result
            #expect(result.forms.first?.expression == (try Self.structure(given)), "\(request)")
        }
        // What is 0 at every value under an odd root is worked on as any other line.
        let nothing = #"["root",["add",["sqrt",["pow","x",4]],["mul",-1,["pow","x",2]]],3]"#
        let result = try await queue.submit(try Self.request("expand", nothing), for: Self.owner).result
        #expect(result.forms.count == 1)
    }

    /// SymPy takes a name for a number above 0, and has sinh⁻¹(1/a) for the
    /// first, which is minus the integral where a is below 0.
    @Test func aDefiniteIntegralWithAnotherNameIsTheLinesWhateverTheNamesSign() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let one = #"["div",1,["sqrt",["add",["pow","x",2],["pow","a",2]]]]"#
        let held = EngineResult(.init(try Self.structure(#"["asinh",["div",1,["abs","a"]]]"#)), check: .numeric)
        // The line has a pole between the ends where a is from −1 to 0, and this is held at values that are not.
        let pole = #"["div",1,["pow",["add","x","a"],2]]"#
        let over = EngineResult(
            .init(try Self.structure(#"["div",1,["mul","a",["add","a",1]]]"#)), check: .numeric)
        for (line, given) in [(one, held), (pole, over)] {
            let request = try Self.request("simplify", #"["integral",\#(line),"x",0,1]"#)
            let result = try await queue.submit(request, for: Self.owner).result
            #expect(result.forms.first == given.forms.first && result.check == given.check, "\(line)")
        }
        // Where this has a pole is not told, and what SymPy has for it has a value where there is one.
        let under = #"["add",["pow","x",3],["mul","a","x"],1]"#
        let line = #"["div",["add",["mul",3,["pow","x",2]],"a"],\#(under)]"#
        let request = try Self.request("simplify", #"["integral",\#(line),"x",0,1]"#)
        await #expect(throws: EngineError.failed(.checkFailed)) {
            try await queue.submit(request, for: Self.owner).result
        }
    }

    @Test func aDefiniteIntegralOfARealLineHasNoImaginaryPart() async throws {
        let line = #"["div",["ln","x"],["add","x",5]]"#
        let request = try Self.request("simplify", #"["integral",\#(line),"x",0,5]"#)
        let result = try await EngineQueue(EngineContractTests.engine).submit(request, for: Self.owner).result
        let squares = #"["mul",-1,["pow",["ln",5],2]],["div",["mul",-1,["pow",["constant","pi"],2]],12]"#
        let given = try Self.structure(#"["add",\#(squares),["mul",["ln",5],["ln",10]]]"#)
        #expect(result.forms.first == .init(given) && result.check == .unchecked)
    }
}
