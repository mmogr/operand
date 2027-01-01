import ExpressionCore
import Testing

@testable import AppUI
@testable import Keypad

/// Lines typed key by key, each key one the keypad shows when it is
/// pressed, and what each line then reads as.
@MainActor
struct TypedLineTests {
    /// The line after the keys and the tabs named, each key found on the tab
    /// that shows by then, or offered by one on it.
    private static func typed(_ names: [String]) throws -> Line {
        var line = Line()
        for name in names {
            if let tab = KeypadTab.allCases.first(where: { $0.name == name }) {
                line.choose(tab)
                continue
            }
            let shown = KeypadArrangement.tall.rows(line.face).flatMap { $0 }.compactMap(\.key)
            line.press(
                try #require((shown + shown.flatMap(KeyTable.held)).first { $0.name == name }, "\(name) is not shown")
                    .action)
        }
        return line
    }

    @Test(arguments: [
        (["Letters", "a", "Basic", "defined as", "5"], #"["define","a",5]"#),
        (["e to a power", "x"], #"["pow",["constant","e"],"x"]"#),
        (["the constant e", "power", "x"], #"["pow",["constant","e"],"x"]"#),
        (["natural log", "x", "next slot", "plus", "the constant e"], #"["add",["ln","x"],["constant","e"]]"#),
        (["Letters", "e", "Basic", "power", "x"], #"["pow","e","x"]"#),
        (["Calculus", "the imaginary unit i", "Basic", "power", "2"], #"["pow",["constant","i"],2]"#),
        (["5", "Calculus", "factorial"], #"["factorial",5]"#),
        (
            [
                "Calculus", "sum", "Letters", "k", "next slot", "Calculus", "1", "next slot", "infinity", "next slot",
                "Basic", "fraction", "1", "next slot", "Letters", "k", "Basic", "power", "2",
            ], #"["sum",["div",1,["pow","k",2]],"k",1,["constant","infinity"]]"#
        ),
        (
            [
                "Calculus", "limit", "x", "next slot", "infinity", "next slot", "Basic", "fraction", "1", "next slot",
                "x",
            ], #"["limit",["div",1,"x"],"x",["constant","infinity"]]"#
        ),
        (
            [
                "Calculus", "limit", "x", "next slot", "0", "Basic", "power", "plus", "next slot", "next slot",
                "fraction", "1", "next slot", "x",
            ], #"["limit-right",["div",1,"x"],"x",0]"#
        ),
        (
            ["Trigonometry", "inverse sine", "Basic", "fraction", "1", "next slot", "2"],
            #"["asin",["div",1,2]]"#
        ),
        (["More functions", "Bessel function", "0", "Basic", "comma", "x"], #"["besselj",0,"x"]"#),
        (["Letters", "a", "b", "shift", "capital C", "d"], #"["mul","a","b","C","d"]"#),
        (["2", "Trigonometry", "sine", "Letters", "theta"], #"["mul",2,["sin","θ"]]"#),
    ])
    func aLineTypedKeyByKeyReadsAsWhatItSays(_ names: [String], _ meaning: String) throws {
        #expect(try Self.typed(names).tree.read() == SessionTests.structure(meaning))
    }

    /// A tab, or shift, leaves the selection for the key pressed next, which
    /// holds it or takes its place.
    @Test func choosingATabKeepsTheLineAndItsSelection() throws {
        let typed = try Self.typed(["x"])
        for tab in KeypadTab.allCases {
            var line = typed
            line.tap(line.cursor)
            let selected = try #require(line.selection)
            line.choose(tab)
            if tab == .letters { line.press(try LineTests.key("shift")) }
            #expect(line.selection == selected && !line.path.isEmpty, "\(tab)")
            #expect(line.tree == typed.tree && line.cursor == typed.cursor, "\(tab)")
        }
        var line = typed
        line.tap(line.cursor)
        line.choose(.trigonometry)
        line.press(try LineTests.key("inverse sine"))
        #expect(try line.tree.read() == SessionTests.structure(#"["asin","x"]"#))
        #expect(line.selection == nil)
    }
}
