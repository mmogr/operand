import ExpressionCore
import Keypad
import Testing

@testable import AppUI

/// Lines typed key by key, each key one the keypad shows when it is
/// pressed, and what each line then reads as.
@MainActor
struct TypedLineTests {
    /// The line after the keys named, each found on the face the keypad
    /// shows by then.
    private static func typed(_ names: [String]) throws -> Line {
        var line = Line()
        for name in names {
            let face = line.face
            let shown: [KeyPlace.Part] = [
                .grid(face.layer), .templates(page: face.page), .besideTemplates(face.layer),
            ]
            let key = try #require(
                KeyTable.keys.first { $0.name == name && shown.contains($0.place.part) }, "\(name) is not shown")
            line.press(key.action)
        }
        return line
    }

    @Test(arguments: [
        (["letters", "a", "digits", "defined as", "5"], #"["define","a",5]"#),
        (["e to a power", "x"], #"["pow",["constant","e"],"x"]"#),
        (["functions", "the constant e", "power", "x"], #"["pow",["constant","e"],"x"]"#),
        (["letters", "e", "digits", "power", "x"], #"["pow","e","x"]"#),
        (["functions", "the imaginary unit i", "power", "2"], #"["pow",["constant","i"],2]"#),
        (["5", "functions", "factorial"], #"["factorial",5]"#),
        (
            [
                "more templates", "sum", "letters", "k", "next slot", "digits", "1", "next slot", "functions",
                "infinity", "next slot", "fraction", "1", "next slot", "letters", "k", "digits", "power", "2",
            ], #"["sum",["div",1,["pow","k",2]],"k",1,["constant","infinity"]]"#
        ),
        (
            [
                "more templates", "limit", "x", "next slot", "functions", "infinity", "next slot", "fraction", "1",
                "next slot", "x",
            ], #"["limit",["div",1,"x"],"x",["constant","infinity"]]"#
        ),
        (
            [
                "more templates", "limit", "x", "next slot", "0", "power", "plus", "next slot", "next slot", "fraction",
                "1", "next slot", "x",
            ], #"["limit-right",["div",1,"x"],"x",0]"#
        ),
        (["functions", "inverse sine", "fraction", "1", "next slot", "2"], #"["asin",["div",1,2]]"#),
        (
            [
                "more templates", "more templates", "more templates", "more templates", "Bessel function", "0",
                "functions", "comma", "x",
            ], #"["besselj",0,"x"]"#
        ),
        (["letters", "a", "b", "shift", "capital C", "d"], #"["mul","a","b","C","d"]"#),
    ])
    func aLineTypedKeyByKeyReadsAsWhatItSays(_ names: [String], _ meaning: String) throws {
        #expect(try Self.typed(names).tree.read() == SessionTests.structure(meaning))
    }

    /// A key that only turns the keypad leaves the selection for the key it
    /// turns to, which holds it or takes its place.
    @Test func turningTheKeypadKeepsTheSelection() throws {
        for turn in ["more templates", "letters", "functions"] {
            var line = try Self.typed(["x"])
            line.tap(line.cursor)
            let selected = try #require(line.selection)
            line.press(try LineTests.key(turn))
            #expect(line.selection == selected && !line.path.isEmpty, "\(turn)")
        }
        var line = try Self.typed(["x"])
        line.tap(line.cursor)
        for name in ["functions", "inverse sine"] { line.press(try LineTests.key(name)) }
        #expect(try line.tree.read() == SessionTests.structure(#"["asin","x"]"#))
        #expect(line.selection == nil)
    }
}
