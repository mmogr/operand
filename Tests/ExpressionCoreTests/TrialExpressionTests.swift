import Foundation
import Testing

@testable import ExpressionCore

/// Every expression in the engine trial's 27 requests, `fixtures/trial.json`,
/// built as a tree in `TreeNotation`. A range, such as an integral's
/// variable and limits, is built as the template whose slots hold it. A
/// matrix is `nil`: the matrix kind is not built yet.
///
/// What this holds: the 27 names and each request's count of answers match
/// the trial's file, and each of the 64 trees builds, is well formed, and
/// reads back from its encoded form as it was. Nothing here shows that a
/// tree means its trial expression; reading a row, issue #89, does that.
struct TrialExpressionTests {
    struct Request {
        let name: String
        let arguments: [String?]
        /// One tree, or one for each root when the request's answer is roots.
        let answers: [String?]
    }

    private static let expanded =
        "@pow(x;10)+10@pow(x;9)+45@pow(x;8)+120@pow(x;7)+210@pow(x;6)+252@pow(x;5)+210@pow(x;4)"
        + "+120@pow(x;3)+45@pow(x;2)+10x+1"
    private static let series =
        "1+x+@frac(@pow(x;2);2)+@frac(@pow(x;3);6)+@frac(@pow(x;4);24)+@frac(@pow(x;5);120)+@frac(@pow(x;6);720)"
    private static let factorial =
        "93326215443944152681699238856266700490715968264381621468592963895217599993229915608941463976156518"
        + "286253697920827223758251185210916864000000000000000000000000"

    static let requests: [Request] = [
        Request(
            name: "expand (x+1)^10", arguments: ["@pow(@br(x+1);10)"],
            answers: [expanded]),
        Request(
            name: "factor x^6 - 1", arguments: ["@pow(x;6)-1"],
            answers: ["@br(x-1)@br(x+1)@br(@pow(x;2)+x+1)@br(@pow(x;2)-x+1)"]),
        Request(name: "simplify sin^2 x + cos^2 x", arguments: ["@pow(@sin(x);2)+@pow(@cos(x);2)"], answers: ["1"]),
        Request(name: "solve x^2 - 5x + 6 = 0", arguments: ["@pow(x;2)-5x+6=0", "x"], answers: ["2", "3"]),
        Request(
            name: "solve x^3 - 2x + 1 = 0", arguments: ["@pow(x;3)-2x+1=0", "x"],
            answers: ["1", "@frac(-1+@sqrt(5);2)", "@frac(-1-@sqrt(5);2)"]),
        Request(
            name: "solve 2x + 3y = 8, x - y = -1", arguments: ["@br(2x+3y=8,x-y=-1)", "@br(x,y)"], answers: ["@br(1,2)"]
        ),
        Request(
            name: "solve sin x = 1/2", arguments: ["@sin(x)=@frac(1;2)", "x"],
            answers: ["@frac(π;6)+2nπ", "@frac(5π;6)+2nπ"]),
        Request(
            name: "partial fractions of 1/(x^3 - 1)", arguments: ["@frac(1;@pow(x;3)-1)", "x"],
            answers: ["@frac(1;3@br(x-1))-@frac(x+2;3@br(@pow(x;2)+x+1))"]),
        Request(name: "differentiate x sin x", arguments: ["@diff(x;x@sin(x))"], answers: ["@sin(x)+x@cos(x)"]),
        Request(
            name: "differentiate e^(x^2) ln x", arguments: ["@diff(x;@pow(ℯ;@pow(x;2))@ln(x))"],
            answers: ["2x@pow(ℯ;@pow(x;2))@ln(x)+@frac(@pow(ℯ;@pow(x;2));x)"]),
        Request(name: "integrate x^2", arguments: ["@int(@pow(x;2);x)"], answers: ["@frac(@pow(x;3);3)"]),
        Request(name: "integrate x e^x", arguments: ["@int(x@pow(ℯ;x);x)"], answers: ["@br(x-1)@pow(ℯ;x)"]),
        Request(name: "integrate 1/(1+x^2)", arguments: ["@int(@frac(1;1+@pow(x;2));x)"], answers: ["@atan(x)"]),
        Request(
            name: "integrate sqrt(1 - x^2)", arguments: ["@int(@sqrt(1-@pow(x;2));x)"],
            answers: ["@frac(x@sqrt(1-@pow(x;2));2)+@frac(@asin(x);2)"]),
        Request(name: "integrate sin x from 0 to pi", arguments: ["@int(0;π;@sin(x);x)"], answers: ["2"]),
        Request(
            name: "integrate e^(-x^2) over the line", arguments: ["@int(-∞;∞;@pow(ℯ;-@pow(x;2));x)"],
            answers: ["@sqrt(π)"]),
        Request(name: "limit of sin x / x at 0", arguments: ["@lim(x;0;@frac(@sin(x);x))"], answers: ["1"]),
        Request(
            name: "limit of (1 + 1/n)^n at infinity", arguments: ["@lim(n;∞;@pow(@br(1+@frac(1;n));n))"],
            answers: ["ℯ"]),
        Request(
            name: "sum of k^2 from 1 to n", arguments: ["@sum(k;1;n;@pow(k;2))"],
            answers: ["@frac(n@br(n+1)@br(2n+1);6)"]),
        Request(
            name: "sum of 1/k^2 from 1 to infinity", arguments: ["@sum(k;1;∞;@frac(1;@pow(k;2)))"],
            answers: ["@frac(@pow(π;2);6)"]),
        Request(
            name: "series of e^x to x^6", arguments: ["@pow(ℯ;x)", "x", "0", "6"],
            answers: [series]),
        Request(name: "determinant of a 3x3 of symbols", arguments: [nil], answers: ["aei+bfg+cdh-ceg-bdi-afh"]),
        Request(name: "inverse of a 3x3", arguments: [nil], answers: [nil]),
        Request(name: "eigenvalues of a 3x3", arguments: [nil], answers: ["2", "2+@sqrt(2)", "2-@sqrt(2)"]),
        Request(name: "row-reduced form of a 3x3", arguments: [nil], answers: [nil]),
        Request(
            name: "pi to 50 digits", arguments: ["π", "50"],
            answers: ["3.1415926535897932384626433832795028841971693993751"]),
        Request(
            name: "100 factorial", arguments: ["100", "100!"],
            answers: [factorial]),
    ]

    @Test func everyRequestOfTheTrialIsHereWithEachOfItsAnswers() throws {
        let trial = try JSONDecoder().decode(TrialFile.self, from: TreeFixture.bytes(of: "trial.json"))
        #expect(trial.requests.map(\.name) == Self.requests.map(\.name))
        for (written, request) in zip(trial.requests, Self.requests) {
            #expect(request.answers.count == written.answers, "\(request.name)")
            #expect(!request.arguments.isEmpty, "\(request.name)")
        }
    }

    @Test func everyExpressionButAMatrixIsBuiltAsAWellFormedTree() throws {
        var built = 0
        for request in Self.requests {
            for notation in (request.arguments + request.answers).compactMap(\.self) {
                let tree = try TreeNotation.tree(notation)
                #expect(tree.malformation == nil, "\(request.name): \(notation)")
                #expect(try ExpressionTree(encoded: tree.encoded) == tree, "\(request.name): \(notation)")
                built += 1
            }
        }
        #expect(built == 64)
    }

    @Test func onlyTheMatrixRequestsHaveAnExpressionNotYetBuilt() {
        let waiting = Self.requests.filter { ($0.arguments + $0.answers).contains(nil) }.map(\.name)
        #expect(
            waiting == [
                "determinant of a 3x3 of symbols", "inverse of a 3x3", "eigenvalues of a 3x3",
                "row-reduced form of a 3x3",
            ])
    }
}

/// A request of `fixtures/trial.json`: its name, and how many trees its
/// answer is.
private struct TrialRequest: Decodable {
    let name: String
    let answers: Int

    enum Key: String, CodingKey { case name, match, answer }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: Key.self)
        name = try container.decode(String.self, forKey: .name)
        let roots = try container.decode(String.self, forKey: .match) == "roots"
        answers = roots ? try container.nestedUnkeyedContainer(forKey: .answer).count ?? 0 : 1
    }
}

private struct TrialFile: Decodable {
    let requests: [TrialRequest]
}
