import EngineInterface
import ExpressionCore
import Graph
import Testing

@testable import AppUI

/// How the label of a marked point says a coordinate.
struct PointLabelTests {
    /// √2 to thirty digits, as the engine sends it.
    private static let decimal = EngineResult.Form(
        .decimal(WholeNumber(digits: "141421356237309504880168872421")!, scale: 29), isApproximate: true)
    private static let root = Structure.operation(.sqrt, [.whole(WholeNumber(digits: "2")!)])

    private static func said(_ value: EngineResult, turned: Int) throws -> String {
        PointLabel.spoken([try #require(PointLabel.row("x", value, turned: turned))])
    }

    @Test func aTurnShowsTheDecimalAndTheNextTheExactFormAgain() throws {
        let value = EngineResult(.init(Self.root), otherForms: [Self.decimal], check: .symbolic)
        #expect(try Self.said(value, turned: 0) == "x \(ExpressionTree(writing: Self.root, ids: .init()).spokenForm())")
        #expect(try Self.said(value, turned: 1) == "x approximately 1.414213562")
        #expect(try Self.said(value, turned: 2) == Self.said(value, turned: 0))
    }

    /// It has no exact form to turn to, and never one that says it is exact.
    @Test func aCoordinateFoundAsADecimalIsAlwaysApproximate() throws {
        let value = EngineResult(Self.decimal, check: .numeric)
        for turned in 0...2 { #expect(try Self.said(value, turned: turned) == "x approximately 1.414213562") }
    }

    /// As at the origin of x² and x, and then of a curve with one of its own
    /// that another only crosses.
    @Test func aPlaceOnTwoCurvesSaysWhatItIsOfEach() throws {
        func words(_ own: String?...) -> [PlacedCurve] {
            own.enumerated().map { PlacedCurve(id: $0.offset, style: CurveStyle(slot: $0.offset), words: $0.element) }
        }
        #expect(PointLabel.isShared(words("Root and minimum", "Root")) && PointLabel.isShared(words("Root", nil)))
        #expect(!PointLabel.isShared(words(nil, nil)) && !PointLabel.isShared(words("Root")))
        #expect(
            PointLabel.spokenTitle("Root", of: words("Root and minimum", "Root"), whichMeet: true)
                == "Intersection. Curve amber, solid: root and minimum. Curve blue, dashed: root.")
        #expect(
            PointLabel.spokenTitle("Root", of: words("Root", nil), whichMeet: true)
                == "Intersection. Curve amber, solid: root. Curve blue, dashed.")
        #expect(PointLabel.spokenTitle("Intersection", of: words(nil, nil), whichMeet: true) == "Intersection")
    }
}
