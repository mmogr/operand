import Foundation
import TestSupport
import Testing
import Worksheet

@testable import WorksheetStore

/// The saved worksheet's file never loses work: a change is saved once no
/// newer one has come for the delay, and read by the next launch; a write
/// cut short or refused by the disk leaves the last good file; and a file
/// that cannot be opened, as one of a newer version or a hostile one, is
/// kept aside, never over an earlier kept file, beside a new worksheet.
/// Each test has a folder of its own in the temporary folder.
@Suite(.timeLimit(.minutes(1)))
struct WorksheetStoreTests {
    static let fixture = "fixtures/worksheet-version-3.json"

    /// A new empty folder, which `body` is given and which is removed after.
    static func inFolder(_ body: (URL) async throws -> Void) async throws {
        let folder = FileManager.default.temporaryDirectory.appending(
            path: "WorksheetStoreTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer {
            try? FileManager.default.setAttributes(
                [.posixPermissions: 0o755], ofItemAtPath: folder.path(percentEncoded: false))
            try? FileManager.default.removeItem(at: folder)
        }
        try await body(folder)
    }

    static func bytes(_ url: URL) -> [UInt8]? {
        FileManager.default.contents(atPath: url.path(percentEncoded: false)).map(Array.init)
    }

    static func fixtureWorksheet() throws -> (worksheet: Worksheet, bytes: [UInt8]) {
        let bytes = try CommittedFile.bytes(fixture)
        return (try Worksheet(saved: bytes), bytes)
    }

    static func readOnly(_ folder: URL, _ readOnly: Bool) throws {
        try FileManager.default.setAttributes(
            [.posixPermissions: readOnly ? 0o555 : 0o755], ofItemAtPath: folder.path(percentEncoded: false))
    }

    @Test func withNoFileANewWorksheetOfOneEmptyLineIsOpenedAndNothingIsSaid() async throws {
        try await Self.inFolder { folder in
            let store = WorksheetStore(folder: folder.appending(path: "Not yet"), clock: TestClock())
            #expect(store.opening.worksheet == .started && store.opening.sentence == nil)
            #expect(Worksheet.started.sections.flatMap(\.lines).count == 1)
        }
    }

    @Test func aChangeIsSavedOnceNoNewerOneHasComeForTheDelayAndTheNextLaunchOpensIt() async throws {
        try await Self.inFolder { folder in
            let (worksheet, bytes) = try Self.fixtureWorksheet()
            let clock = TestClock()
            let store = WorksheetStore(folder: folder, clock: clock)
            let file = SavedFile(folder: folder).url
            await store.changed(.started)
            await clock.waitUntilBegun(1)
            await store.changed(worksheet)
            await clock.waitUntilBegun(2)
            await clock.waitUntilSleeping(1)
            await clock.move(by: WorksheetStore.delay - .milliseconds(1))
            #expect(Self.bytes(file) == nil)
            await clock.move(by: .milliseconds(1))
            while Self.bytes(file) == nil {
                try Task.checkCancellation()
                await Task.yield()
            }
            #expect(Self.bytes(file) == bytes)
            let next = WorksheetStore(folder: folder, clock: clock)
            #expect(try next.opening.worksheet.saved() == bytes && next.opening.sentence == nil)
        }
    }

    @Test func aWriteCutShortLeavesTheLastGoodFileAndTheNextSaveWritesOverIt() async throws {
        try await Self.inFolder { folder in
            let (worksheet, bytes) = try Self.fixtureWorksheet()
            let file = SavedFile(folder: folder)
            try file.write(bytes)
            let started = try Worksheet.started.saved()
            try file.stage(started)
            #expect(try WorksheetStore(folder: folder, clock: TestClock()).opening.worksheet.saved() == bytes)
            try Data(started.prefix(started.count / 2)).write(to: folder.appending(path: SavedFile.stagingName))
            let store = WorksheetStore(folder: folder, clock: TestClock())
            #expect(try store.opening.worksheet.saved() == bytes && store.opening.sentence == nil)
            await store.changed(try worksheet.removing())
            await store.saveNow()
            #expect(Self.bytes(file.url) == (try worksheet.removing().saved()))
            #expect(Self.bytes(folder.appending(path: SavedFile.stagingName)) == nil)
        }
    }

    @Test func aWriteTheDiskRefusesLeavesTheFileAndSaysSoUntilASaveSucceeds() async throws {
        try await Self.inFolder { folder in
            let (_, bytes) = try Self.fixtureWorksheet()
            let file = SavedFile(folder: folder)
            try file.write(bytes)
            let store = WorksheetStore(folder: folder, clock: TestClock())
            var sentences = await store.sentences().makeAsyncIterator()
            #expect(await sentences.next() == .some(nil))
            await store.changed(.started)
            try Self.readOnly(folder, true)
            await store.saveNow()
            #expect(await sentences.next() == WorksheetStore.notSaved)
            #expect(Self.bytes(file.url) == bytes)
            try Self.readOnly(folder, false)
            await store.saveNow()
            #expect(await sentences.next() == .some(nil))
            #expect(Self.bytes(file.url) == (try Worksheet.started.saved()))
        }
    }

    @Test func aFileOfANewerVersionIsKeptBesideANewWorksheetAndNotWrittenOver() async throws {
        try await Self.inFolder { folder in
            let newer = Array(#"{"version":\#(SavedForm.version + 1),"next":2,"sections":[]}"#.utf8)
            let file = SavedFile(folder: folder)
            try file.write(newer)
            let store = WorksheetStore(folder: folder, clock: TestClock())
            #expect(store.opening.worksheet == .started)
            #expect(
                store.opening.sentence
                    == "This worksheet was saved by a newer version of the app, so it is not opened. "
                    + "It is kept as \u{201C}Worksheet (not opened).json\u{201D}.")
            await store.changed(.started)
            await store.saveNow()
            #expect(Self.bytes(folder.appending(path: SavedFile.keptName(1))) == newer)
            #expect(Self.bytes(file.url) == (try Worksheet.started.saved()))
        }
    }

    @Test func aFileOfAnEarlierVersionIsOpenedAndSavedAgainInTheLatestVersion() async throws {
        let earlier = try (1...2).map { try CommittedFile.bytes("fixtures/worksheet-version-\($0).json") }
        let worksheet = try Worksheet(saved: earlier[1])
        for bytes in earlier {
            try await Self.inFolder { folder in
                let file = SavedFile(folder: folder)
                try file.write(bytes)
                let store = WorksheetStore(folder: folder, clock: TestClock())
                #expect(store.opening.worksheet == worksheet && store.opening.sentence == nil)
                await store.changed(store.opening.worksheet)
                await store.saveNow()
                #expect(Self.bytes(file.url) == (try worksheet.saved()))
                #expect(Self.bytes(file.url)?.starts(with: Array(#"{"version":3,"#.utf8)) == true)
                #expect(Self.bytes(folder.appending(path: SavedFile.keptName(1))) == nil)
            }
        }
    }

    @Test func aHostileFileIsKeptAndNeverOverAnEarlierKeptFile() async throws {
        try await Self.inFolder { folder in
            let earlier = Array("kept before".utf8)
            try Data(earlier).write(to: folder.appending(path: SavedFile.keptName(1)))
            let file = SavedFile(folder: folder)
            let deep =
                Array(#"{"version":1,"next":9,"sections":[{"id":1,"title":"","lines":[{"id":2,"tree":"#.utf8)
                + Array(repeating: UInt8(ascii: "["), count: 100_000)
            for (count, hostile) in [(2, deep), (3, [0xFF, 0xFE, 0x00])] {
                try file.write(hostile)
                let store = WorksheetStore(folder: folder, clock: TestClock())
                #expect(store.opening.worksheet == .started)
                #expect(store.opening.sentence?.hasSuffix("\u{201C}\(SavedFile.keptName(count))\u{201D}.") == true)
                #expect(Self.bytes(folder.appending(path: SavedFile.keptName(count))) == hostile)
            }
            #expect(Self.bytes(folder.appending(path: SavedFile.keptName(1))) == earlier)
            #expect(SavedFile.keptName(2) == "Worksheet (not opened 2).json")
        }
    }

    @Test func aFileThatCannotBeKeptAsideIsNeverWrittenOver() async throws {
        try await Self.inFolder { folder in
            let damaged = Array("{\"version\":1,".utf8)
            let file = SavedFile(folder: folder)
            try file.write(damaged)
            try Self.readOnly(folder, true)
            let store = WorksheetStore(folder: folder, clock: TestClock())
            try Self.readOnly(folder, false)
            #expect(
                store.opening.sentence
                    == "This worksheet's file is damaged, so it is not opened. "
                    + "It could not be kept aside, so nothing is saved.")
            await store.changed(.started)
            await store.saveNow()
            #expect(Self.bytes(file.url) == damaged)
        }
    }
}

extension Worksheet {
    /// The worksheet with its first line removed.
    fileprivate func removing() throws -> Worksheet {
        try applying(.removeLine(try #require(sections.flatMap(\.lines).first).id))
    }
}
