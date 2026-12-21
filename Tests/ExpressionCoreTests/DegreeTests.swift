import TestSupport
import Testing

@testable import ExpressionCore

/// A number marked as degrees: how the mark is typed, read, written back,
/// spoken and sent to the engine, and that the native arithmetic leaves it
/// to the engine. The reading fixture holds a case of every way it reads and
/// is refused (`degree`, `degreeNotOnANumber`).
struct DegreeTests {
    static func structure(_ text: String) throws -> Structure {
        try Structure(encoded: StructureCodingTests.wrapped(text))
    }

    static func encoded(_ structure: Structure) throws -> String {
        let bytes = try structure.encoded()
        let prefix = #"{"version":1,"expression":"#.utf8.count
        return String(bytes: bytes.dropFirst(prefix).dropLast(), encoding: .utf8) ?? ""
    }

    @Test func theMarkIsTypedAfterANumberAndReadsAsItsAngle() throws {
        let (tree, cursor) = try TreeNotation.place("@sin(30|)")
        let edited = try tree.applying(.insert(.degree), at: cursor, ids: IdentitySource(after: tree))
        #expect(TreeNotation.text(edited.tree, cursor: edited.cursor) == "@sin(30°|)")
        #expect(try Self.encoded(edited.tree.read()) == #"["sin",["degrees",30]]"#)
    }

    @Test func thePowerKeyTakesTheNumberWithItsMark() throws {
        let (tree, cursor) = try TreeNotation.place("2+30°|")
        #expect(tree.operand(before: cursor)?.range == 2..<5)
        let edited = try tree.applying(.insertTemplateOverOperand(.power), at: cursor, ids: IdentitySource(after: tree))
        #expect(TreeNotation.text(edited.tree, cursor: edited.cursor) == "2+@pow(30°;|)")
    }

    /// An angle is written as its number and the mark, and reads back as the
    /// same structure; a minus before it is −1 times it.
    @Test func anAngleIsWrittenAsTypedAndReadsBack() throws {
        let cases: [(structure: String, row: String)] = [
            (#"["degrees",30]"#, "30°"), (#"["degrees",["decimal",225,1]]"#, "22.5°"),
            (#"["degrees",["decimal",5,1]]"#, "0.5°"), (#"["mul",-1,["degrees",30]]"#, "-30°"),
            (#"["mul",2,["degrees",30]]"#, "2*30°"), (#"["mul",["degrees",30],5]"#, "30°*5"),
            (#"["mul","x",["degrees",30]]"#, "x*30°"), (#"["mul",["degrees",30],"x"]"#, "30°*x"),
            (#"["sin",["degrees",30]]"#, "@sin(30°)"), (#"["pow",["degrees",30],2]"#, "@pow(30°;2)"),
        ]
        for (text, row) in cases {
            let structure = try Self.structure(text)
            let tree = try ExpressionTree(writing: structure, ids: IdentitySource())
            #expect(TreeNotation.text(tree) == row, "\(text)")
            #expect(try tree.read() == structure, "\(text)")
        }
    }

    /// Reading never gives an angle of anything but a number with no sign,
    /// nor a factorial of an angle, and writing refuses each, since no row
    /// reads back as it.
    @Test func anAngleOfAnythingButANumberWithNoSignIsNotWritten() throws {
        for text in [
            #"["degrees",-30]"#, #"["degrees","x"]"#, #"["degrees",["add",1,2]]"#, #"["degrees",["degrees",1]]"#,
        ] {
            #expect(throws: WritingRefusal.degreeNotOnANumber, "\(text)") {
                try ExpressionTree(writing: Self.structure(text), ids: IdentitySource())
            }
        }
        #expect(throws: WritingRefusal.factorialOfAnAngle) {
            try ExpressionTree(writing: Self.structure(#"["factorial",["degrees",30]]"#), ids: IdentitySource())
        }
    }

    @Test func anAngleIsSpokenInDegrees() throws {
        #expect(try TreeNotation.tree("@sin(30°)").spokenForm() == "sine of 30 degrees")
        #expect(try TreeNotation.tree("1°").spokenForm() == "1 degree")
        #expect(try TreeNotation.tree("-45°").spokenForm() == "negative 45 degrees")
        #expect(try TreeNotation.tree("x°").spokenForm() == "x degrees")
    }

    /// The form for the engine writes each angle as its number times π/180,
    /// wherever it stands, and changes nothing else.
    @Test func theFormForTheEngineWritesEachAngleAsItsNumberTimesPiOver180() throws {
        let cases: [(typed: String, sent: String)] = [
            (#"["sin",["degrees",30]]"#, #"["sin",["mul",30,["div",["constant","pi"],180]]]"#),
            (#"["degrees",["decimal",225,1]]"#, #"["mul",["decimal",225,1],["div",["constant","pi"],180]]"#),
            (
                #"["add",["degrees",1],["matrix",[["degrees",2]]]]"#,
                #"["add",["mul",1,["div",["constant","pi"],180]],["matrix",[["mul",2,["div",["constant","pi"],180]]]]]"#
            ),
            (#"["add","x",["pow",2,10]]"#, #"["add","x",["pow",2,10]]"#),
        ]
        for (typed, sent) in cases {
            #expect(try Self.encoded(Self.structure(typed).inRadians) == sent, "\(typed)")
        }
    }

    /// The form for the engine adds one level for a mark, so an angle at
    /// the depth bound is refused by name when it is encoded, never cut
    /// short; the form is written on a phone's small secondary stack.
    @Test func anAngleAtTheDepthBoundIsRefusedWhenSent() throws {
        let angle = try Self.structure(#"["degrees",30]"#)
        let deepest = (0..<Structure.maximumDepth - 2).reduce(angle) { inner, _ in .operation(.abs, [inner]) }
        #expect(throws: Never.self) { try deepest.encoded() }
        #expect(throws: StructureCodingError.tooDeep) { try deepest.inRadians.encoded() }
        #expect(SmallStack.run { deepest.inRadians != deepest })
    }

    /// There is no angle mode: a number with no mark is radians, and an
    /// angle needs the engine, as π does.
    @Test func theNativeArithmeticLeavesAnAngleToTheEngine() throws {
        for row in ["30°", "@sin(30°)", "30°+1", "2*30°"] {
            #expect(throws: ArithmeticRefusal.needsEngine, "\(row)") { try TreeNotation.tree(row).read().exactValue() }
        }
        #expect(throws: ArithmeticRefusal.needsEngine) { try Self.structure(#"["degrees",30]"#).inRadians.exactValue() }
        #expect(try Self.structure(#"["add",30,1]"#).inRadians.exactValue() == FractionTests.whole("31"))
    }
}
