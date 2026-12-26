import SwiftUI
import Testing

@testable import AppUI

/// The Licences screen lists what the app's own list has, and shows each licence
/// whole.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct LicencesScreenTests {
    /// The licences the repository holds, by their paths.
    nonisolated private static let files =
        ["LICENSE", "Sources/Editor/Resources/OFL.txt"]
        + [
            "OpenSSL-LICENSE.txt", "libffi-LICENSE", "XZ-COPYING.0BSD", "mpdecimal-COPYRIGHT.txt", "Zstandard-LICENSE",
            "Expat-COPYING", "HACL-LICENSE.txt", "mimalloc-LICENSE", "CPython-license.rst",
        ].map { "SymPyEngine/Notices/" + $0 }

    /// The words of `text`, but for a row of dashes, which is drawn as a rule or, among
    /// the lines of a table, kept.
    private static func words(_ text: String) -> [Substring] {
        text.split(whereSeparator: \.isWhitespace).filter { $0.count < 4 || !$0.allSatisfy("=-*".contains) }
    }

    /// The words the screen shows of `text`.
    private static func shown(_ text: String) -> [Substring] {
        LicenceText(text).blocks.flatMap { block -> [Substring] in
            switch block {
            case .words(let text), .table(let text): words(text)
            case .rule: []
            }
        }
    }

    @Test(arguments: files) func noWordOfALicenceIsLeftOutAddedOrMoved(file: String) throws {
        let text = try String(contentsOf: URL(filePath: file), encoding: .utf8)
        #expect(Self.shown(text) == Self.words(text))
    }

    /// The licences of CPython, SymPy and mpmath are not in the repository, so any
    /// text is to be shown whole: here the lines of all those that are, in orders in
    /// which a line follows any other.
    @Test(arguments: [1009, 2003, 4001, 7919]) func noWordOfAnyTextIsLeftOutAddedOrMoved(step: Int) throws {
        let lines = try Self.files.flatMap { file in
            try String(contentsOf: URL(filePath: file), encoding: .utf8)
                .split(separator: "\n", omittingEmptySubsequences: false)
        }
        #expect(!lines.count.isMultiple(of: step), "The step misses some of the lines")
        let text = lines.indices.map { lines[$0 * step % lines.count] }.joined(separator: "\n")
        #expect(Self.shown(text) == Self.words(text))
    }

    @Test func aLineTheFileBrokeForItsWidthIsJoinedAndOneOfItsOwnIsNot() {
        let text = """
                              Version 3, 19 November 2007

            Copyright (C) 2007 Free Software Foundation, Inc. <https://fsf.org/>
            Everyone is permitted to copy and distribute verbatim copies
            of this license document, but changing it is not allowed.
            -----------------------------------------------------------
              a. Redistributions of source code must retain the above copyright notice,
                 this list of conditions and the following disclaimer.
              b. Redistributions in binary form must reproduce the above copyright

                Release         Derived
                1.6             1.5.2
            """
        #expect(
            LicenceText(text).blocks == [
                .words("Version 3, 19 November 2007"),
                .words(
                    """
                    Copyright (C) 2007 Free Software Foundation, Inc. <https://fsf.org/>
                    Everyone is permitted to copy and distribute verbatim copies of this license document, \
                    but changing it is not allowed.
                    """),
                .rule,
                .words(
                    """
                    a. Redistributions of source code must retain the above copyright notice, \
                    this list of conditions and the following disclaimer.
                    b. Redistributions in binary form must reproduce the above copyright
                    """),
                .table("    Release         Derived\n    1.6             1.5.2"),
            ])
    }

    @Test func theScreenReadsTheAppsListAndEachLicenceBesideIt() throws {
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: folder) }
        let held = folder.appending(path: "Acknowledgements")
        try FileManager.default.createDirectory(at: held, withIntermediateDirectories: true)
        #expect(Carried.list(in: folder).isEmpty, "An app with no list, as a preview is")
        try Data(
            """
            [{"part": "app", "name": "Operand", "version": "1.2.3", "file": "Acknowledgements/Operand-LICENSE"},
             {"part": "in CPython", "name": "HACL*", "version": "commit 8ba599b2", "file": "Acknowledgements/none"}]
            """.utf8
        ).write(to: held.appending(path: "carried.json"))
        try Data("AGPL".utf8).write(to: held.appending(path: "Operand-LICENSE"))
        let carried = Carried.list(in: folder)
        #expect(carried.map(\.part) == [.app, .inCPython])
        #expect(carried.map(\.name) == ["Operand", "HACL*"] && carried[0].version == "1.2.3")
        #expect(carried[0].licence(in: folder)?.blocks == [.words("AGPL")])
        #expect(carried[1].licence(in: folder) == nil)
        for view in [AnyView(LicencesScreen(folder: folder)), AnyView(LicenceView(name: "HACL*", text: nil))] {
            #expect(ImageRenderer(content: view.frame(width: 390, height: 844)).cgImage != nil)
        }
    }
}
