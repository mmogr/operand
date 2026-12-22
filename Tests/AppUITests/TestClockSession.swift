import EngineInterface
import TestSupport

@testable import AppUI

extension Session {
    /// A session over `engine` whose clock never moves, so no line shows
    /// that it is working.
    convenience init(engine: any Engine) {
        self.init(engine: engine, clock: TestClock())
    }
}
