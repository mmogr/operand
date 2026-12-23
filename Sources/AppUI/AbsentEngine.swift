import EngineInterface

/// The engine of a build that has none: it has failed to load, so a line
/// that needs the engine says the engine could not be loaded, and the native
/// arithmetic works out the rest.
struct AbsentEngine: Engine {
    var state: EngineState {
        .failed(.engineDidNotLoad)
    }

    func states() -> AsyncStream<EngineState> {
        AsyncStream { states in
            states.yield(state)
            states.finish()
        }
    }

    func calculate(_ request: EngineRequest) async throws(EngineError) -> EngineResult {
        throw .failed(.engineDidNotLoad)
    }

    func heights(_ request: HeightsRequest) async throws(EngineError) -> [Double?] {
        throw .failed(.engineDidNotLoad)
    }

    func points(_ request: PointsRequest) async throws(EngineError) -> FoundPoints {
        throw .failed(.engineDidNotLoad)
    }

    func forms(_ request: FormsRequest) async throws(EngineError) -> EngineResult {
        throw .failed(.engineDidNotLoad)
    }
}
