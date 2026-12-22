import EngineInterface
import TestSupport

@testable import AppUI
@testable import Worksheet

/// The sessions the tests make: each over a test clock, which never moves
/// unless the test moves it, so no line shows that it is working unless the
/// test makes it.
extension Session {
    /// A new worksheet over `engine`, with nowhere to save.
    convenience init(engine: any Engine) {
        self.init(.started, engine: engine, clock: TestClock(), saving: UnsavedWorksheet())
    }

    /// A new worksheet over `engine`, its delays measured on `clock`, with
    /// nowhere to save.
    convenience init(engine: any Engine, clock: TestClock) {
        self.init(.started, engine: engine, clock: clock, saving: UnsavedWorksheet())
    }

    /// The worksheet `opening` holds, over `engine`, saved through `saving`.
    convenience init(_ opening: Opening, engine: any Engine, saving: any WorksheetSaving) {
        self.init(opening, engine: engine, clock: TestClock(), saving: saving)
    }
}
