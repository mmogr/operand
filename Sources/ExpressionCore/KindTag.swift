/// A node's kind without what it holds: the `kind` of a node in the encoded
/// form, which is the raw value.
///
/// `CaseIterable` lets a test fail when a kind has no case in the committed
/// fixture.
enum KindTag: String, CaseIterable {
    case digit
    case decimalPoint
    case name
    case constant
    case plus
    case minus
    case times
    case divide
    case equals
    case defines
    case less
    case greater
    case lessOrEqual
    case greaterOrEqual
    case factorial
    case degree
    case comma
    case fraction
    case power
    case root
    case function
    case absoluteValue
    case brackets
    case integral
    case sum
    case product
    case limit
    case derivative
    case matrix
    case system
}
