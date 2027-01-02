import EngineInterface
import ExpressionCore
import TestSupport
import Testing

@testable import AppUI
@testable import Worksheet

/// What VoiceOver reads of each answer written by hand: a case whole, where it holds
/// first, and what is said of those that are not shown.
struct CasesSpeechTests {
    /// The state of a line asked what an example is, with its answer.
    static func state(_ example: ReplyCases.Case) throws -> LineState {
        let request = try EngineRequest(encoded: example.request)
        let reply = try EngineReply(encoded: example.reply, to: request)
        guard case .result(let result) = reply else {
            Issue.record("\(example.name) is no result")
            return .empty
        }
        return .answered(.result(result), for: request)
    }

    /// What is read of each as it comes, and then on a line each case the button opens.
    private static let read = [
        "a pair, or another": """
        x equals 1, y equals 2, or x equals 2, y equals 1
        """,
        "a line of solutions where k is 2, and none elsewhere": """
        Where k is not equal to 2. There is no solution. There are other cases.
        Where k equals 2. x equals 1 minus t, y equals t. Here t is any number.
        """,
        "a line of solutions where c is 3": """
        Where c is not equal to 3. There is no solution. There are other cases.
        Where c equals 3. x equals t, y equals 2 t plus 3. Here t is any number.
        """,
        "a number held to one side": """
        x equals open bracket 3 minus t close bracket squared, y equals t, for which t is less than or equal \
        to 3
        """,
        "a number held to two things": """
        x equals open bracket 3 minus t close bracket squared, y equals t, for which t is less than or equal \
        to 3 and t is not equal to 1
        """,
        "two whole numbers": """
        x equals pi over 2 plus 2 pi k, y equals pi over 2 plus pi m. Here k and m are any whole numbers.
        """,
        "a case that splits again": """
        Where a is not equal to b and a is not equal to negative b. x equals start fraction, 1, over a plus \
        b, end fraction, y equals start fraction, 1, over a plus b, end fraction. There are other cases.
        Where a equals b and b is not equal to 0. x equals 1 over b minus t, y equals t. Here t is any \
        number.
        Where a equals negative b. There is no solution.
        """,
        "a matrix": """
        X equals the 2 by 2 matrix, row 1: negative 2 comma negative 2, row 2: 3 comma 4, end matrix
        """,
        "a matrix with numbers left free": """
        X equals the 2 by 1 matrix, row 1: 1 minus t, row 2: t, end matrix. Here t is any number.
        """,
        "two stretches": """
        1 is less than x, which is less than or equal to 3, or x is greater than 5
        """,
        "a value or a stretch": """
        x equals 2, or x is greater than or equal to 5
        """,
        "a stretch at each whole number": """
        pi over 4 plus k pi is less than x, which is less than pi over 2 plus k pi. Here k is any whole \
        number.
        """,
        "a whole number but 0": """
        x equals k pi. Here k is any whole number except 0.
        """,
        "an integral at all but one value of a letter": """
        start fraction, the constant e to the power a x, end power, over a, end fraction. Only where a is \
        not equal to 0.
        """,
        "only for some values of two letters": """
        x equals b over a. This holds only for some values of a and b.
        """,
        "not where a root is negative": """
        x equals a squared. A value that needs a square root to be negative is not a solution.
        """,
        "not where it divides by 0, for some values of a letter": """
        r equals negative start fraction, a, over a plus 1, end fraction. This holds only for some values of a. \
        A value that makes the equation divide by 0 is not a solution.
        """,
        "no value where a is 0": """
        Where a is not equal to 0. x equals a. There are other cases.
        Where a equals 0. This is not defined.
        """,
        "the real solutions of one case": """
        Where a is greater than 0. x equals start fraction, natural log of a, over natural log of 2, end \
        fraction. Only the real solutions are listed. There may be complex ones. Where a is less than or \
        equal to 0. There is no real solution.
        """,
        "a case where any number is one": """
        Where a is not equal to 0. x equals b over a. There are other cases.
        Where a equals 0 and b is not equal to 0. There is no solution.
        Where a equals 0 and b equals 0. Every number is a solution.
        """,
        "a case between two values of a letter": """
        x equals sine of a. Only where 0 is less than a is less than or equal to 1.
        """,
        "every number but 0, of an inequality": """
        x is less than 0, or x is greater than 0
        """,
        "every number but 0, of an equation": """
        Every number except x equals 0.
        """,
        "every number, of two unknowns": """
        Every number is a solution.
        """,
        "one unknown of a system": """
        Where y is not equal to 2. There is no solution. There are other cases.
        Where y equals 2. x equals 1.
        """,
        "a case where any matrix is one": """
        Where a is not equal to 0. X equals the 1 by 2 matrix, row 1: 0 comma 0, end matrix. There are \
        other cases.
        Where a equals 0. X equals the 1 by 2 matrix, row 1: t comma s, end matrix. Here t and s are any \
        numbers.
        """,
    ]

    @Test func eachAnswerIsReadWholeWithWhereItHoldsFirst() throws {
        #expect(Self.read.count == ReplyCases.held.count)
        let letter = Name("k")
        for example in ReplyCases.held {
            let state = try Self.state(example)
            let form = state.forms(wholeNumber: letter).first
            let said = form.map {
                AnswerView.spoken($0, remark: state.remark, condition: state.condition, wholeNumber: letter)
            }
            let others = if case .cases(let cases) = form?.content { cases.others } else { [CaseForm]() }
            let read = [said ?? state.sentence ?? ""] + others.map(\.spokenForm)
            #expect(read.joined(separator: "\n") == Self.read[example.name], "\(example.name)")
        }
    }

    /// What is not shown and not known is said of an answer that has a button for the rest
    /// and of one that has none.
    @Test func anAnswerThatIsNotAllThereIsSaysSo() throws {
        let one = #"{"where":[["ne","k",2]],"failed":"no-solution"}"#
        let other = #"{"where":[["eq","k",2]],"failed":"every-number"}"#
        let first = "Where k is not equal to 2. There is no solution."
        for (cases, rest) in [(one, "Other cases are not given."), ("\(one),\(other)", "There are other cases.")] {
            let form = try Self.form(#""cases":[\#(cases)],"others":"not-given""#)
            #expect(AnswerView.spoken(form) == "\(first) \(rest)")
            guard case .cases(let answer) = form.content else {
                Issue.record("\(form)")
                return
            }
            #expect(answer.leavesSomeOut)
        }
    }

    /// A number rounded is read as one, wherever it is in a solution.
    @Test func eachRoundedNumberIsReadAsOne() throws {
        let stretch = #"["list",["le",["lt",["decimal",15,1],"x"],["decimal",25,1]],["gt","x",["decimal",35,1]]]"#
        let form = try Self.form(
            #""cases":[{"checked":"symbolically","forms":[{"expression":\#(stretch),"approximate":true}]}]"#,
            to: "two stretches")
        #expect(
            AnswerView.spoken(form)
                == "approximately 1 point 5 is less than x, which is less than or equal to approximately 2 point 5, "
                + "or x is greater than approximately 3 point 5")
    }

    /// The first form of a reply to what is asked in an example.
    static func form(
        _ body: String, to name: String = "a line of solutions where k is 2, and none elsewhere"
    ) throws -> AnswerForm {
        let example = try #require(ReplyCases.held.first { $0.name == name })
        let reply = Array(#"{"version":\#(EngineCoding.version),\#(body)}"#.utf8)
        return try #require(try state(.init(name: name, request: example.request, reply: reply)).forms.first)
    }
}
