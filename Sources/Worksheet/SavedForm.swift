import EngineInterface
import ExpressionCore

/// The saved form of a worksheet: UTF-8 JSON in one spelling, with no
/// white space and the keys in the order below. It is the one form a
/// worksheet is stored in.
///
///     {"version":10,"next":9,"sections":[S,...]}
///     S: {"id":1,"title":"Forces","lines":[L,...]}
///     L: {"id":2,"tree":T}
///        {"id":3,"tree":T,"plot":0,"range":"-10:10","origin":O,"answer":A}
///        {"id":4,"tree":T,"point":[{"value":E,"rounded":false},{"value":E,"rounded":true}]}
///     O: {"operation":"solve","arguments":[E,...],"source":2}
///     A: {"asked":E,"cases":[{"where":[["ge",E,E]],"checked":"symbolically","forms":[...]},...],"others":"not-given"}
///        {"asked":E,"failed":"cannot-solve"}
///
/// A version before 10 writes in place of the last two:
///
///        {"asked":E,"forms":[{"expression":E,"approximate":false},...],"checked":"symbolically"}
///        {"asked":E,"forms":[...],"checked":"symbolically","remarks":["any-whole-number","real-solutions-only"]}
///        {"asked":E,"forms":[...],"checked":"symbolically","only-where":[["ge",E,E]]}
///        {"asked":E,"failed":"no-solution"}
///
/// `T` is the line's tree in the tree's own encoded form, with its own
/// version (`TreeCoding.swift`), read back by the tree's strict reader with
/// its bounds. `E` is a structure as `StructureCoding.swift` writes the
/// expression inside its version, with none of its own here. A title is a
/// string in which `"` is written `\"` and `\` is written `\\`, and no
/// other character is escaped; `Section.isTitle(_:)` allows no control
/// character in one. `plot`, `range`, `point`, `origin` and `answer` are left out when
/// a line has none. `plot` is the number that gives a plotted line's curve its
/// colour (`Line.plot`); two lines may have the same one. `range` is the two ends of its slider's
/// range (`Line.range`), each as `PlainNumber.text` writes it. `point` is what
/// the graph gave for a line that holds a point of it: its two coordinates,
/// and whether each is rounded (`PointMark`). It is kept for a line edited to
/// say something else if one was rounded.
///
/// An answer keeps the forms it has: its first, and the others once a tap
/// asked the engine for them (`LineState.formsToAsk`), or, kept before the
/// engine gave them on a request of their own, the decimal it gave with
/// it; the form is the same either way. `cases` is written as in a reply of the
/// engine's (`EngineCases.swift`). A version before 10 has the one case there then
/// was: `remarks` is what is said beside a
/// result, if anything is, as `EngineResult.Remark` writes its kinds. A version
/// before 7 writes `"remark":"real-solutions-only"` in its place, one name for
/// all of them, and has a name for only some sets (`SavedRemark.swift`).
/// `only-where`, after it, is where a result holds, if not wherever it has a
/// value, as `EngineResult.Condition` writes it. Such an answer is drawn as it was, and
/// not asked for again. It did not say whether it is all there is, so one to an
/// equation with another letter in it is read as not known to be, and nothing takes it
/// for the whole (`EngineResult.saidBefore(of:)`).
///
/// The answers kept are the engine's: its result, or the sentence it said,
/// by its key, with the expression it was asked about. A sentence about the
/// engine rather than the question (`SavedForm.notKept`), as that it could
/// not load, is not kept, so the line asks again; nor is the answer to an
/// operation asked with a name in its arguments replaced by its value, as
/// the arguments are saved as they were given. What the native
/// arithmetic answers and why a line is refused are worked out again when
/// the worksheet is read, as is any line that waited, but not by the
/// reader: it only reads and checks, in time bounded by the bytes, and
/// every line it reads that is not answered, and is not one plain number,
/// waits for `Recalculation`. An answer is taken
/// back only if the line, read again, asks the engine the same thing; one
/// that does not, or that this reader does not read, as a sentence's key or a
/// kind of remark the table does not have, or a condition that is none, is let go, and the line waits for the engine
/// again. A `plot` that is not a whole number below
/// `Worksheet.maximumLines` is let go too, and the line is not plotted,
/// and so is a `range` that is not one, and the line's slider has the one
/// it starts with.
/// Nothing else is let go: the reader refuses the whole file, and leaves it
/// as it is, rather than read something close to it.
///
/// The reader refuses more than `maximumEncodedBytes` before it reads
/// anything, then reads the version, and refuses one above `version` as
/// newer before it reads anything else. It holds each count and identity to
/// the worksheet's own bounds as it reads, an origin to one argument for
/// each of its operation's parameters,
/// and every nesting it reads is counted, so no file it is given takes it
/// deeper than the tree's and the structure's own readers go.
///
/// Versions follow the tree's policy (`TreeCoding.swift`): until the app's
/// first release, a version may gain an operation or a sentence, and version 7
/// a kind of remark (`EngineResult.Remark.Kind`). After it,
/// a change to this form, or to the structure's form inside it, is a new
/// version. The reader goes on reading every earlier one. A worksheet is
/// written in version 10, 9, 8, 7, 6 or 5 when it holds what that adds, and otherwise in
/// version 4. Version 10 adds the cases of an answer, and Solve asked for more than one
/// name. An answer that a version before it reads back as the same is no reason to
/// write it, and is written as cases only beside one that is. Version 9 adds a system,
/// and a line that is a chain, in a line's tree. The tree holds a chain in nodes that
/// version 6 has, so a file of version 6 to 8 may hold one, kept by its app as a line that does not read: it is opened,
/// and the line reads. Version 8 adds `only-where`, and version 7 the sets of
/// remarks that no earlier one has a name
/// for, and writes them all by their kinds. Version 6 adds the signs of an inequality in a line's tree,
/// version 5 `point`, version 4 `range` and version 3 `plot`, which no
/// earlier version has. Version 2 says how an answer was checked, as
/// `EngineResult.Check`'s raw value writes it; version 1 said only whether,
/// with `true` or `false`, and every check was then symbolic, so it is read
/// as that. `fixtures/worksheet-version-1.json`, `-2.json`, `-3.json`,
/// `-4.json`, `-5.json`, `-6.json`, `-7.json`, `-8.json`, `-9.json` and `-10.json` are a worksheet of each
/// version, which `SavedFormTests`, `SavedConditionTests`, `SavedSystemTests` and `SavedCasesTests` read, and
/// `fixtures/worksheet-version-4-remarks.json` is one with every remark that has
/// a name, which `SavedRemarkTests` does.
public enum SavedForm {
    /// The latest version, which this reader reads up to.
    public static let version = 10
    /// The version a worksheet with a chain or a system in a line is written in, where
    /// every answer in it is of one case that an earlier version says.
    static let versionWithNoCases = 9
    /// The version a worksheet with an answer that says where it holds is written
    /// in, where no line is a chain or holds a system.
    static let versionWithNoSystem = 8
    /// The version a worksheet with a remark that has no name is written in, where
    /// no answer in it says where it holds.
    static let versionWithNoCondition = 7
    /// The version a worksheet with an inequality is written in, where every
    /// remark in it has a name.
    static let versionWithNamedRemarks = 6
    /// The version a worksheet with a `point` and no inequality is written in.
    static let versionWithNoInequality = 5
    /// The version a worksheet with no `point` to keep and no inequality is
    /// written in, as it holds nothing a later one adds, so an app that reads no later one
    /// opens it.
    static let versionWithNoPoint = 4
    /// The most bytes a saved worksheet may take.
    public static let maximumEncodedBytes = 32_000_000
    /// The sentences that say something of the engine at the time it was
    /// asked, not of the question, and are not kept: it could not load, or
    /// it named no sentence of the table.
    static let notKept: Set<Sentence> = [.engineDidNotLoad, .couldNotDoThis]
}

/// Why a saved worksheet was refused, or a worksheet could not be saved.
public enum SavedFormRefusal: Error, Hashable, Sendable {
    /// More bytes than `SavedForm.maximumEncodedBytes`.
    case tooManyBytes(Int)
    /// Saved in a version of the form later than this reader's.
    case newerVersion(Int)
    /// Not the JSON of this form, at this byte offset: a version that is
    /// not one, a key or a value out of place, a count or an identity past
    /// the worksheet's bounds, or the file cut short.
    case unreadable(Int)
    /// The tree of the line that starts at this byte offset is refused by
    /// the tree's reader.
    case tree(TreeDecodingError, offset: Int)
    /// An identity given twice, or not below the count of identities.
    case identities
    /// A structure in the worksheet is past its encoded form's bounds, so
    /// the worksheet is not saved.
    case structureTooLarge

    /// What is said when a worksheet is not opened or saved.
    public var sentence: String {
        switch self {
        case .tooManyBytes, .structureTooLarge: "This worksheet is too large to save or open."
        case .newerVersion: "This worksheet was saved by a newer version of the app, so it is not opened."
        case .unreadable, .tree, .identities: "This worksheet's file is damaged, so it is not opened."
        }
    }
}
