#!/bin/sh
# For a `make check-reads` that passes a Swift file the source checks would
# read wrongly, or refuses one they read as the compiler does. The forms are
# planted in the fixture scripts/selftest_fixture.sh builds; three plants put
# a fault in the reader itself, which the comparison with the compiler must
# find. The plants are literal text, Swift's or Python's.
# shellcheck disable=SC2016
set -eu

selftest=check_swift_reads_selftest
# shellcheck source=scripts/selftest_fixture.sh
. "$(dirname "$0")/selftest_fixture.sh"

dir=Sources/ExpressionCore
hidden="$dir/Hidden.swift"

# Forms the reader reads as the compiler does, each of which could hide the
# code after it if read otherwise.
passes check-reads "raw, multi-line and nested strings, comments, regular expressions, names in backticks, divisions and imports" "$hidden" 'import Foundation
@preconcurrency import struct Foundation.URL
import `Foundation`
let quote = #"""#
let quoted = #"""a"# + ##"""##
let block = #"""
    \frac{1}{2} \#(quote) """ "
    """#
let nested = "\(quote + "\(quoted)") /* " /* and /* nested */ " */
let `planted /*` = "`"
func `1/2 is a fraction`() {}
let divided = 6/3 + (6)/2 / 2
let matched = [/a"b/, #/x"/*/#, /= \/* x/]
let spread = #/
    x # "
/#
var count = 8
count /= 2
let reduced = [2].reduce(1, /) + [3].reduce(1,/)
let halved = /count /
    2
let commented = /count//* planted */
#if canImport(UIKit)
import UIKit
#else
let other = 1
#endif
#if os(Linux)
#error("planted")
#endif
@available(*, deprecated, renamed: "after")
let before = `planted /*`
let tabbed = """
	planted
	"""
func deferred() { defer { _ = [1].map { $0 } } }
let returned = "a\r\nb"
typealias Listed = @Sendable () -> Void
let built = f { #/x "y" \\/# }
func slashed() {
    amount /= scale("km/h")
    value /= Double(text.split(separator: "/").count)
    planted[0] /= first/second
    count // km (
        /= scale("/")
    each /= scale("/")
    optional! /= scale("km/h")
    if ready {}
    /= \/* x/
}
struct Slashed {
    static func /= (lhs: inout E, rhs: E) { lhs = .call("/", lhs, rhs) }
    static func /(l: Self, r: Self) -> Self { F(l.n/r.n) }
}
let after = 1'

# What the reader refuses.
expect "$dir/Comment.swift" ':1: a block comment that does not end' '/* planted /* */'
expect "$dir/Line.swift" ':1: a string that does not end on its line' 'let planted = "planted'
expect "$dir/Block.swift" ':1: a string that does not end' 'let planted = """
planted'
expect "$dir/Interpolation.swift" ':1: an interpolation that does not end' 'let planted = "\(planted'
expect "$dir/Regex.swift" ':1: a regular expression literal that does not end' 'let planted = #/planted'
expect "$dir/Backtick.swift" ':1: a backtick with no partner on its line' 'let `planted = 0'
expect "$dir/Quotes.swift" ':1: three quotes with text after them' 'let planted = """planted"""'
expect "$dir/Statements.swift" ':1: cannot read the import: import Foundation; import Foundation' 'import Foundation; import Foundation'
expect "$dir/Split.swift" ':1: cannot read the import: import$' 'import
    Foundation'
expect "$dir/Spi.swift" ':1: cannot read the import' '@_spi(Planted) import Foundation'
expect "$dir/Weak.swift" ':1: cannot read the attribute @_weakLinked' '@_weakLinked import Foundation'
expect "$dir/Exported.swift" ':1: @_exported' '@_exported import Foundation'
expect "$dir/Raw.swift" ':1: cannot read the import' 'import `Found ation`'
expect "$dir/Label.swift" ':1: cannot read the import' 'func planted(import value: Int) {}'
expect "$dir/Skipped.swift" ':2: the compiler does not parse it, with its #if lines blanked' '#if compiler(>=99)
planted ) (
#endif'
printf 'let planted = 0\r\n' > "$fixture/$dir/Return.swift"
printf '%s\t%s\n' "$dir/Return.swift" ':1: a carriage return' >> "$scratch/expected"
printf 'let planted = "\377"\n' > "$fixture/$dir/Bytes.swift"
printf '%s\t%s\n' "$dir/Bytes.swift" ': not UTF-8' >> "$scratch/expected"
expect "$dir/Slash.swift" ':1: a string that does not end on its line, or the reader has misread a /' 'let planted = each/some/any + "planted'
refuses check-reads

# A compiler that hangs on a file fails it by name.
edit scripts/check_swift_reads.sh '^TIMEOUT = [0-9]+$' 'TIMEOUT = 1'
expect "$hidden" ': the compiler had not parsed it after 1 seconds' 'let planted = 0'
mkdir -p "$fixture/bin"
printf '#!/bin/sh\n[ "$1" = swiftc ] && exec sleep 30\nexec /usr/bin/xcrun "$@"\n' > "$fixture/bin/xcrun"
chmod +x "$fixture/bin/xcrun"
refuses check-reads

# A reader that takes a name in backticks for code, one that takes a regular
# expression for code, and one that reads every import as another module: the
# comparison with the compiler finds each.
edit scripts/swift_lexer.py '            elif c == "`":' '            elif c == "never":'
expect "$hidden" ':[0-9]+: the reader takes code the compiler reads for a comment' 'let planted = 0
let `planted /*` = 0
let alsoPlanted = 0 // */'
refuses check-reads
edit scripts/swift_lexer.py '        if j < 0 or text\[j\].isspace\(\) or i in self.comment_at:' '        if True:\n            return False\n        if False:'
expect "$hidden" ': the reader finds the regular expressions \[\] and the compiler' 'let planted = f(/`/, URLSession.shared, /`/)'
refuses check-reads
edit scripts/swift_imports.py 'found.append\(\(number, match.group\("module"\)\)\)' 'found.append((number, "Planted"))'
expect "$hidden" ': the reader finds the imports \[\(1, .Planted.\)\] and the compiler' 'import Foundation'
refuses check-reads

# Through make enforce, a file the reader refuses is reported once, and every
# other check that reads it says it was left unread.
printf '/* planted\n' > "$fixture/$hidden"
if make -C "$fixture" -s enforce > "$scratch/log" 2>&1; then
	echo "$selftest: make enforce passed a file the reader refuses" >&2
	failed=1
elif [ "$(grep -cF "$hidden" "$scratch/log")" != 1 ]; then
	echo "$selftest: make enforce did not report $hidden once:" >&2
	cat "$scratch/log" >&2
	failed=1
elif grep '^check_.* Swift files' "$scratch/log" | grep -v '; 1 not read here, left to check-reads$' >&2; then
	echo "$selftest: a check in make enforce does not say it left $hidden unread" >&2
	failed=1
else
	echo "make enforce reports a file the reader refuses once, and no other check counts it"
fi
reset_fixture

find "$fixture" -name '*.swift' ! -path "$fixture/.build/*" -exec rm {} +
judge check-reads 'check_swift_reads: git lists no Swift file' "no Swift file at all"
plant check-reads 'check_swift_reads: git cannot list the files' bin/git '#!/bin/sh
exit 1'

finish
