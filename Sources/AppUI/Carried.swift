import SwiftUI

/// The app itself or a thing it carries: its name, its version, and where in
/// the app its licence is. The app's build writes the list of them from the
/// versions that are pinned, and fails on a thing carried that is not in it
/// (`scripts/carried.py`), so nothing here names one.
struct Carried: Decodable, Hashable, Identifiable {
    enum Part: String, Decodable {
        /// Operand.
        case app
        /// What is in the app beside its own code.
        case carried
        /// What others wrote that is built into CPython.
        case inCPython = "in CPython"
    }

    let part: Part
    let name: String
    let version: String
    /// The licence's place in the app.
    let file: String

    var id: String { file }

    /// What the app in `folder` carries, or nothing where it has no list, as in
    /// a preview.
    static func list(in folder: URL) -> [Self] {
        guard let data = try? Data(contentsOf: folder.appending(path: "Acknowledgements/carried.json")) else {
            return []
        }
        return (try? JSONDecoder().decode([Self].self, from: data)) ?? []
    }

    /// Its licence whole, or `nil` where the app in `folder` has none to read.
    func licence(in folder: URL) -> LicenceText? {
        (try? String(contentsOf: folder.appending(path: file), encoding: .utf8)).map(LicenceText.init)
    }
}
