import Foundation
import TestSupport

// `make fixtures`: writes fixtures/expressions.json from the Swift
// definitions, at the path given, or at the fixture's own path in the
// folder it is run from.
let path = CommandLine.arguments.dropFirst().first ?? EncodingFixture.path
try Data(EncodingFixture.bytes()).write(to: URL(fileURLWithPath: path))
