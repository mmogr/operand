import EngineInterface
import ExpressionCore
import TestSupport
import Testing

/// What an answer says as an app that knows of one case alone says it, which is how it
/// is shown and saved, and what one saved so is read as.
struct LoneAnswerTests {
    private static func structure(_ text: String, ofAnAnswer: Bool = false) throws -> Structure {
        try Structure.decodeExpression(in: Array(text.utf8), at: 0, ofAnAnswer: ofAnAnswer).structure
    }

    private static func request(_ equation: String, for argument: String = #""x""#) throws -> EngineRequest {
        EngineRequest(operation: .solve, expression: try structure(equation), arguments: [try structure(argument)])
    }

    private static func result(
        _ form: String, _ remark: EngineResult.Remark = [], where condition: String? = nil
    ) throws -> EngineResult {
        EngineResult(
            .init(try structure(form)), check: .symbolic, remark: remark,
            onlyWhere: try condition.map {
                try EngineResult.Condition.decode(in: Array($0.utf8), at: 0, .before).condition
            })
    }

    /// The one form of the one case of a result, as a reply writes it.
    private func written(_ result: EngineResult) throws -> String? {
        guard result.cases.count == 1, case .forms(let forms, _, _) = result.cases[0].content else { return nil }
        return String(bytes: try forms[0].expression.encodedExpression())
    }

    @Test func aFamilySaysItsWholeNumberInItsFormAndIsReadAsItAlwaysWas() throws {
        let family = #"["eq","x",["mul",["constant","whole-number"],["constant","pi"]]]"#
        let numbered = #"["eq","x",["mul",["whole-number",1],["constant","pi"]]]"#
        let butZero = #"["where",\#(numbered),["ne",["whole-number",1],0]]"#
        let cases: [(said: (String, EngineResult.Remark), expected: String)] = [
            ((family, [.anyWholeNumber]), numbered), ((family, [.anyWholeNumberButZero, .realSolutionsOnly]), butZero),
            ((#"["list",\#(family),["eq","x",1]]"#, [.anyWholeNumber]), #"["list",\#(numbered),["eq","x",1]]"#),
            ((#"["list",["eq","x",1],\#(family)]"#, [.anyWholeNumberButZero]), #"["list",["eq","x",1],\#(butZero)]"#),
            ((#"["eq","x",3]"#, [.realSolutionsOnly]), #"["eq","x",3]"#),
        ]
        for ((form, remark), expected) in cases {
            let result = try Self.result(form, remark)
            #expect(try written(result) == expected)
            #expect(result.forms == [.init(try Self.structure(form))], "\(form)")
            #expect(result.remark == remark && result.check == .symbolic && result.isWhole, "\(form)")
            #expect(try EngineReply(encoded: try EngineReply.result(result).encoded()) == .result(result), "\(form)")
        }
    }

    /// What such an app has no way to say is no form at all, never part of the answer.
    @Test func anAnswerOfSeveralCasesOrWithNumbersOfItsOwnHasNoFormsToShow() throws {
        let shown = Set(
            [
                "a whole number but 0", "an integral at all but one value of a letter",
                "only for some values of two letters", "not where a root is negative", "a matrix",
                "not where it divides by 0, for some values of a letter",
                "a case between two values of a letter", "every number but 0, of an equation",
            ])
        for example in ReplyCases.held {
            guard case .result(let result) = try EngineReply(encoded: example.reply) else { continue }
            #expect(result.forms.isEmpty == !shown.contains(example.name), "\(example.name)")
            #expect((result.sentence != nil) == (example.name == "every number, of two unknowns"), "\(example.name)")
        }
    }

    @Test func aNameStandsForAnAnswerOnlyWhereItHoldsAlwaysAndIsAllThereIs() throws {
        let one = EngineResult.Case(.forms([.init(try Self.structure("1"))], .symbolic, []))
        let there = try #require(EngineResult(cases: [one], isWhole: false))
        #expect(try Self.result("1").standsForItsLine?.expression == Self.structure("1"))
        #expect(there.standsForItsLine == nil && there.forms.count == 1)
        #expect(try Self.result("1", where: #"[["ne","a",0]]"#).standsForItsLine == nil)
        #expect(try Self.result("1", where: #"["a"]"#).standsForItsLine == nil)
        #expect(EngineResult(.noSolution).standsForItsLine == nil)
        for example in ReplyCases.held {
            guard case .result(let result) = try EngineReply(encoded: example.reply) else { continue }
            let isLone = result.cases.count == 1 && result.isWhole && result.cases[0].condition == nil
            #expect(result.standsForItsLine == (isLone ? result.forms.first : nil), "\(example.name)")
        }
    }

    /// An answer saved before cases does not say whether it is all there is, and is not
    /// taken to be where the equation has another letter. What is shown of it is the same.
    @Test func anAnswerOfBeforeToAnEquationWithAnotherLetterIsNotKnownToBeWhole() throws {
        let (alone, other) = (try Self.request(#"["eq","x",2]"#), try Self.request(#"["eq",["mul","a","x"],"b"]"#))
        let integral = EngineRequest(
            operation: .simplify, expression: try Self.structure(#"["integral",["mul","a","x"],"x"]"#), arguments: [])
        let (plain, held) = (
            try Self.result(#"["eq","x",2]"#), try Self.result(#"["eq","x",2]"#, where: #"[["ne","a",0]]"#)
        )
        #expect(plain.saidBefore(of: alone) == plain && plain.saidBefore(of: integral) == plain)
        #expect(!plain.saidBefore(of: other).isWhole && plain.saidBefore(of: other).onlyWhere == nil)
        #expect(!held.isWhole && held.saidBefore(of: other) == held && held.saidBefore(of: integral) == held)
        #expect(!EngineResult(.noSolution).saidBefore(of: other).isWhole)
        #expect(EngineResult(.noSolution).saidBefore(of: alone).isWhole)
        // One that divides by 0 somewhere says it by its remark alone.
        let why = try Self.result(#"["eq","x",["div","b","a"]]"#, [.notWhereItDividesByZero])
        let some = why.saidBefore(of: other)
        #expect(some.onlyWhere == nil && !some.isWhole && some.remark == why.remark && some.forms == why.forms)
        // With no other letter there is no value to say it of.
        #expect(why.saidBefore(of: alone) == why)
        // What it says beside that of where it holds is kept, of every letter too.
        let both = try [#"[["gt","b",0]]"#, #"["a","b"]"#, #"["b"]"#].map {
            try Self.result(#"["eq","x",1]"#, [.notWhereItDividesByZero], where: $0)
        }
        for one in both { #expect(one.saidBefore(of: other) == one && one.onlyWhere != nil) }
        for result in [plain, held, EngineResult(.noSolution), why] + both {
            #expect(result.saidBefore(of: other).isSaidBefore(of: other))
            #expect(EngineReply.result(result.saidBefore(of: other)).answersWhenRead(other))
        }
        // What is known to be whole is not what an earlier version says.
        #expect(!plain.isSaidBefore(of: other) && plain.isSaidBefore(of: alone))
    }

    @Test func whatIsAskedForIsNamesEachOnceOrAMatrix() throws {
        let names = ["x", "y"].compactMap(Name.init)
        #expect(Unknowns(try Self.structure(#""x""#)) == .names([names[0]]))
        #expect(Unknowns(try Self.structure(#"["list","x","y"]"#)) == .names(names))
        #expect(Unknowns(try Self.structure(#"["matrix-of","x",2,10]"#)) == .matrix(names[0], rows: 2, columns: 10))
        for argument in [
            "1", #"["list","x","x"]"#, #"["list","x",1]"#, #"["tuple","x","y"]"#, #"["matrix-of","x",0,2]"#,
            #"["matrix-of","x",2,11]"#, #"["matrix-of",1,2,2]"#, #"["matrix-of","x",-1,2]"#,
        ] {
            #expect(Unknowns(try Self.structure(argument)) == nil, "\(argument)")
            #expect(throws: EngineCodingError.argumentsDoNotFit) {
                try Self.request(#"["eq","x",2]"#, for: argument).encoded()
            }
        }
        let request = try Self.request(#"["eq",["sum",["mul","k","b"],"k",1,"n"],["mul","x","a"]]"#)
        #expect(request.letters.map(\.text) == ["b", "n", "a"])
    }
}

extension EngineReply {
    /// Whether it is read back as what answers `request`.
    fileprivate func answersWhenRead(_ request: EngineRequest) -> Bool {
        guard let bytes = try? encoded() else { return false }
        return (try? EngineReply(encoded: bytes, to: request)) == self
    }
}

extension String {
    /// The text of bytes in ASCII.
    fileprivate init(bytes: [UInt8]) {
        self = String(String.UnicodeScalarView(bytes.map { Unicode.Scalar($0) }))
    }
}
