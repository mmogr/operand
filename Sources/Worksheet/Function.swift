import ExpressionCore

/// A function a definition above gives, as `f(x) = x² + a`: its
/// parameters, and what it is, with the names in it that are not its
/// parameters already replaced by the values they have at the definition.
struct Function {
    let parameters: [Name]
    let body: Structure
    /// The names in the body that are not parameters and have no value.
    let free: Set<Name>

    init(parameters: [Name], body: Structure) {
        self.parameters = parameters
        self.body = body
        free = Set(Measure(body).free).subtracting(parameters)
    }
}
