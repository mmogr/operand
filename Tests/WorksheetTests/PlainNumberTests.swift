import ExpressionCore
import Testing

@testable import Worksheet

/// A plain number is exactly the number typed, and what it writes reads back
/// as the same number.
struct PlainNumberTests {
    @Test func aNumberIsReadFromAStructureOrTextAndWrittenBackTheSame() throws {
        for (structure, text) in [
            ("0", "0"), ("7", "7"), ("-10", "-10"), (#"["decimal",-3,1]"#, "-0.3"), (#"["decimal",25,1]"#, "2.5"),
            (#"["decimal",5,9]"#, "0.000000005"), ("999999999", "999999999"),
            (#"["decimal",-999999999999999999,9]"#, "-999999999.999999999"),
        ] {
            let number = try #require(PlainNumber(try Typed.structure(structure)), "\(structure)")
            #expect(number.text == text && PlainNumber(text: text) == number)
            #expect(number.structure == (try Typed.structure(structure)))
            #expect(PlainNumber(ticks: number.ticks) == number && number.value == Double(text))
        }
        let short = PlainNumber(text: "2.5")
        #expect(
            PlainNumber(try Typed.structure(#"["decimal",2500,3]"#)) == short && PlainNumber(text: "02.50") == short)
        #expect(PlainNumber(text: "−3") == PlainNumber(text: "-3") && PlainNumber(text: "-0.0")?.text == "0")
    }

    @Test func whatIsNotOneNumberOrIsTooLongIsNone() throws {
        for structure in [
            #"["div",1,2]"#, #"["mul",-1,0]"#, #""b""#, #"["constant","pi"]"#, "1000000000",
            #"["decimal",12345678901,10]"#, "1" + String(repeating: "0", count: 5_000),
        ] {
            #expect(PlainNumber(try Typed.structure(structure)) == nil, "\(structure.prefix(20))")
        }
        #expect(PlainNumber(.decimal(WholeNumber(digits: "2")!, scale: -3)) == nil)
        for text in ["", "-", ".", "1.", ".5", "1.2.3", "1e3", "+1", "--1", " 1", "1,5", "a", "1000000000", "٣"] {
            #expect(PlainNumber(text: text) == nil, "\(text)")
        }
    }

    /// What the slider writes is typed as a line and read again.
    @Test func whatIsWrittenAsADefinitionReadsBackAsTheSameNumber() throws {
        for text in ["-0.3", "0", "0.3", "-10", "10", "-0.000000001", "999999999.999999999", "2.4"] {
            let number = try #require(PlainNumber(text: text))
            let tree = try #require(Worksheet.definition(of: Name("a")!, as: number))
            #expect(try tree.read() == .operation(.define, [.name(Name("a")!), number.structure]), "\(text)")
        }
    }
}
