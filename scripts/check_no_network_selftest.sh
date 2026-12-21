#!/bin/sh
# For a `make check-network` that passes source that opens a network
# connection, or passes with nothing to read; or that takes a comment, a
# string, a declaration or a member of an instance for a network API. Each
# list the check refuses is read from the check itself, so every entry is
# planted. Each plant changes the fixture scripts/selftest_fixture.sh builds.
# The plants are literal text, Swift's or Python's.
# shellcheck disable=SC2016
set -eu

selftest=check_no_network_selftest
# shellcheck source=scripts/selftest_fixture.sh
. "$(dirname "$0")/selftest_fixture.sh"

dir=Sources/ExpressionCore
app=App/Operand/OperandApp.swift
c='check_no_network: '

# listed <name>: the entries of the list <name> in scripts/check_no_network.sh,
# one a line; none is a failure.
listed() {
	xcrun python3 -I -c 'import ast, re, sys
source = open(sys.argv[1]).read()
found = re.search(r"^%s = (\[.*?\])$" % re.escape(sys.argv[2]), source, re.M | re.S)
print("\n".join(ast.literal_eval(found.group(1))))' "$root/scripts/check_no_network.sh" "$1"
}

for module in $(listed IMPORTS); do
	expect "$dir/Import$module.swift" ":1: imports $module" "import $module"
done
expect $app ':11: imports Network' '@preconcurrency import Network'
for name in $(listed NAMES); do
	expect "$dir/Name$name.swift" ":1: names $name" "let planted: $name? = nil"
done
expect $app ':12: names URLSession' 'let planted = URLSession.shared'
expect $dir/Qualified.swift ':1: names URLSession' 'let planted = Foundation.URLSession.shared'
expect $dir/Backticks.swift ':1: names URLSession' 'let planted = `URLSession`.shared'
for call in $(listed SOCKETS); do
	expect "$dir/Call$call.swift" ":1: calls $call" "let planted = $call(0)"
done
expect $dir/Switch.swift ':2: calls socket' 'switch planted {
case other, socket(0): break
}'
expect $dir/First.swift ':2: calls socket' 'switch planted {
    case socket(2, 1, 0): return true
}'
expect $dir/Where.swift ':2: calls socket' 'switch planted {
    case socket(2, 1, 0)
    where planted: return true
}'
expect $dir/SwitchLines.swift ':2: calls socket' 'switch planted {
    case socket(2, 1, 0),
        other: return true
}'
expect $dir/IfCase.swift ':2: calls connect' 'if
    case connect(0) = planted {}'
expect $dir/RawValue.swift ':1: calls bind' 'enum Planted { case other = bind(0) }'
expect $dir/GuardCase.swift ':1: calls listen' 'guard case listen(0) = planted
else { return }'
expect $dir/Darwin.swift ':1: calls socket' 'let planted = Darwin.socket (0, 0, 0)'
expect $dir/Spaced.swift ':1: calls connect' 'let planted = Foundation . connect(0, nil, 0)'
expect $dir/Lines.swift ':2: calls socket' 'let planted = Darwin
    .socket(0, 0, 0)'
expect $dir/Os.swift ':1: calls socket' 'let planted = os.socket(0, 0, 0)'
expect $dir/BacktickCall.swift ':1: calls socket' 'let planted = `Darwin`.`socket`(0, 0, 0)'
for module in $(listed PYTHON); do
	expect "bridge/import_$module.py" ":1: imports $module" "import $module"
done
expect bridge/from_socket.py ':1: imports socket' 'from socket import create_connection'
expect bridge/from_logging.py ':1: imports logging.handlers' 'from logging import handlers'
expect bridge/submodule.py ':1: imports urllib' 'import urllib.request as planted'
for module in $(listed DYNAMIC_MODULES); do
	expect "bridge/dynamic_$module.py" ":1: imports $module, which imports or runs code" "import $module"
done
for name in $(listed DYNAMIC_NAMES); do
	expect "bridge/name_$name.py" ":1: $name imports or runs code" "planted = $name"
done
for name in $(listed DYNAMIC_ATTRIBUTES); do
	expect "bridge/attribute_$name.py" ":1: $name imports or runs code" "planted = planted.$name"
done
expect bridge/syntax.py ':1: cannot be parsed' 'def planted('
expect bridge/later.py ':1: cannot be parsed' 'match 1:
    case 1: pass'
expect bridge/planted.txt ': not Python, and this check does not read it' 'planted'
printf 'planted = "\377"\n' > "$fixture/bridge/bytes.py"
printf '%s\t%s\n' bridge/bytes.py ': not UTF-8' >> "$scratch/expected"
refuses check-network

# A refusal of the reader is this check's own failure when it is run alone.
expect $dir/Comment.swift ':1: a block comment that does not end' '/* URLSession'
expect $dir/Statements.swift ':1: cannot read the import' 'import Foundation; import Network'
refuses check-network

# Comments, strings, declarations, members of an instance and longer names
# are not network APIs; the tests are outside the rule.
passes check-network "network names in comments, strings, declarations, members of an instance and longer names" $dir/Planted.swift '// URLSession.shared
/* socket(0) */
let plantedString = "URLSession \(1) socket(0)"
let plantedBlock = """
    import Network
    """
let plantedMember = planted.connect(1)
let plantedMemberOnTheNextLine = planted
    .connect(1)
let plantedLonger = socketCount(URLSessionName)
enum Planted {
    case accept(Int), listen(Int)
    indirect case other(planted: [String: Int] = [:]),
        another = 1,  // planted
        bind(Int)
    func bind(_ name: String) {}
}
enum OnOneLine { case send, connect(Int) }'
passes check-network "URLSession in a test" Tests/ExpressionCoreTests/Planted.swift 'let planted = URLSession.shared'
passes check-network "Python that imports no network module, and the names in a comment and a string" bridge/planted.py '# import socket
import math
import re
from . import planted
planted = re.compile("import socket")'

# An entry ADR 0001 names, taken out of its list.
for entry in telnetlib URLSession recvfrom compile; do
	edit scripts/check_no_network.sh "\"$entry\", |, \"$entry\"" ''
	judge check-network "${c}docs/adr/0001-[a-z-]*\.md names $entry, which no list here holds" "a list without $entry"
done

edit docs/adr/0001-the-app-opens-no-network-connection.md '^- No Swift file' '- Planted'
judge check-network "${c}docs/adr/0001-[a-z-]*\.md: cannot find the names it lists" "an ADR whose names cannot be found"

# Nothing to read.
find "$fixture/bridge" -name '*.py' -exec rm {} +
plant check-network "${c}bridge/ holds no Python file" bridge/README 'planted'
rm -r "$fixture/App"
judge check-network "${c}App does not exist" "no App folder"
rm -r "$fixture/Sources"
judge check-network "${c}Sources does not exist" "no Sources folder"
rm "$fixture"/Sources/*/Fixture.swift
judge check-network "${c}git lists no Swift file under Sources" "no Swift file under Sources"
rm "$fixture/$app"
judge check-network "${c}git lists no Swift file under App" "no Swift file under App"

# Through make enforce: this check runs, and runs after another that fails.
expect $dir/Planted.swift ':1: names URLSession' 'let planted = URLSession.shared'
expect $dir/Import.swift ':1: ExpressionCore imports SwiftUI' 'import SwiftUI'
refuses enforce

finish
