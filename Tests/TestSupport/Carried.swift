import Foundation

/// What the system does with a lifted thing between its place and the one it
/// is dropped on, as `CodableRepresentation` has it: written as JSON there and
/// read here.
public enum Carried {
    public static func read<Taken: Decodable>(_ lifted: some Encodable, as taken: Taken.Type) throws -> Taken {
        try JSONDecoder().decode(taken, from: JSONEncoder().encode(lifted))
    }
}
