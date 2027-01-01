import EngineInterface
import ExpressionCore
import SwiftUI
import TestSupport
import Testing

@testable import AppUI
@testable import Worksheet

/// An answer of several cases or unknowns as it is drawn, turned and opened.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct CasesViewTests {
    /// The width of the lines on a phone 375 points wide, less the room of the edited
    /// line's button, and the size of maths there at the usual size of text and the largest.
    private static let width: CGFloat = 305
    private static let sizes = [27.0, 44]

    private static func view(_ state: LineState, isOpen: Bool, pointSize: Double) -> AnswerView {
        AnswerView(
            form: state.forms(wholeNumber: Name("k")).first, sentence: state.sentence, remark: state.remark,
            condition: state.condition, wholeNumber: Name("k"), others: .init(isShown: isOpen) {},
            pointSize: pointSize
        ) {}
    }

    /// How large a view is with no more width than there is.
    private static func size(_ view: some View, in width: CGFloat? = Self.width) throws -> CGSize {
        var size = CGSize.zero
        let measured = view.onGeometryChange(for: CGSize.self) {
            $0.size
        } action: {
            size = $0
        }
        _ = try #require(ImageRenderer(content: measured.frame(width: width, alignment: .trailing)).cgImage)
        return size
    }

    /// Each answer written by hand is in the row's width, and its other cases take room
    /// beneath it once they are opened.
    @Test func everyAnswerIsDrawnInTheWidthOfANarrowPhone() throws {
        var withOthers = 0
        for example in ReplyCases.held {
            let state = try CasesSpeechTests.state(example)
            for pointSize in Self.sizes {
                let closed = try Self.size(Self.view(state, isOpen: false, pointSize: pointSize))
                let open = try Self.size(Self.view(state, isOpen: true, pointSize: pointSize))
                #expect(closed.width <= Self.width + 0.5 && open.width <= Self.width + 0.5, "\(example.name)")
                #expect(closed.height > 10, "\(example.name)")
                let hasOthers = state.forms.first?.hasOthers == true
                #expect((open.height > closed.height + pointSize) == hasOthers, "\(example.name)")
                if hasOthers { withOthers += 1 }
            }
        }
        #expect(withOthers == 12)
    }

    /// An answer is measured with all the room it asks for, and then given just that: it is
    /// drawn the same there, whatever is lost in adding its widths up.
    @Test func anAnswerGivenTheRoomItAskedForIsDrawnAsItAsked() throws {
        for example in ReplyCases.held {
            let state = try CasesSpeechTests.state(example)
            for pointSize in stride(from: 16.0, through: 32, by: 1.3) {
                let view = Self.view(state, isOpen: true, pointSize: pointSize)
                let asked = try Self.size(view, in: nil)
                let given = try Self.size(view, in: asked.width)
                #expect(abs(given.width - asked.width) < 0.6 && given.height == asked.height, "\(example.name)")
            }
        }
    }

    /// x = 1 and y = 2 are on one row, and the next solution on another; and where they are
    /// too wide the row scrolls, and is no taller.
    @Test func whatOneSolutionGivesIsOnOneRow() throws {
        let one = try CasesSpeechTests.form(
            #""cases":[{"checked":"symbolically","forms":[{"expression":["system",["eq","x",1],["eq","y",2]],"#
                + #""approximate":false}]}]"#)
        let two = try CasesSpeechTests.state(#require(ReplyCases.held.first))
        for pointSize in Self.sizes {
            func drawn(_ form: AnswerForm?) -> AnswerView {
                AnswerView(form: form, sentence: nil, pointSize: pointSize) {}
            }
            let row = try Self.size(drawn(one), in: nil)
            #expect(row.height < pointSize * 1.5)
            #expect(try Self.size(drawn(one), in: row.width / 2) == CGSize(width: row.width / 2, height: row.height))
            let rows = try Self.size(drawn(two.forms.first), in: nil)
            #expect(rows.height > 2 * row.height && rows.height < 5 * row.height)
        }
    }

    /// The button is 44 points tall and more than that wide, and its name fits beside where
    /// the usual case holds.
    @Test func theButtonTakesATouchFortyFourPointsTall() throws {
        let button = try Self.size(OtherCasesButton(isShown: false) {}, in: nil)
        #expect(button.height >= 44 && button.width >= 44)
    }

    /// The maths of the edited line's answer is amber and of any other white, and where a
    /// case holds is grey in both.
    @Test func whereACaseHoldsIsQuiet() async throws {
        let example = try #require(ReplyCases.held.first { $0.name == "one unknown of a system" })
        guard case .cases(let cases) = try CasesSpeechTests.state(example).forms.first?.content else {
            Issue.record("It has no cases")
            return
        }
        let condition = try #require(cases.shown[0].condition)
        let quiet = ConditionView(condition: condition, isOfACase: true)
        #expect(try await LineGroundTests.inks(of: quiet) == [false, false])
        #expect(try await LineGroundTests.inks(of: ConditionView(condition: condition))[0])
        let solution = cases.others[0]
        for isAccent in [true, false] {
            let view = CaseView(one: solution, isAccent: isAccent, strength: 1, pointSize: 27)
            #expect(try await LineGroundTests.inks(of: view) == [isAccent, !isAccent])
        }
    }

    /// What is above solutions on rows of their own.
    @Test func solutionsOnRowsAreCounted() throws {
        func counted(_ expression: String, _ remarks: String = "", to name: String) throws -> String {
            let form = try CasesSpeechTests.form(
                #""cases":[{"checked":"symbolically","forms":[{"expression":\#(expression),"approximate":false}]"#
                    + remarks + "}]", to: name)
            guard case .cases(let cases) = form.content else { return "" }
            return cases.shown[0].counted
        }
        let pairs = #"["list",["system",["eq","x",1],["eq","y",2]],["system",["eq","x",2],["eq","y",1]]]"#
        #expect(try counted(pairs, to: "a pair, or another") == "2 solutions")
        #expect(
            try counted(pairs, #","remarks":["real-solutions-only"]"#, to: "a pair, or another") == "2 solutions listed"
        )
        let free = pairs.replacing(#"["eq","y",1]"#, with: #"["eq","y",["free",1]]"#)
        #expect(try counted(free, to: "a pair, or another") == "2 families of solutions")
    }
}
