"""Reads the import declarations in a Swift file's code view, from
scripts/swift_source.py.

A declaration is one line: any of @testable, @preconcurrency and
@_implementationOnly; an access level if any (public, package, internal,
fileprivate, private); `import`; a kind if any (typealias, struct, class,
enum, protocol, let, var, func); and a dotted path whose first part is the
module, so `import struct Foundation.URL` and `import Foundation.NSURLSession`
import Foundation, and import `Network` imports Network. Imports are read in
every branch of #if, whatever the condition, and `canImport(...)` is not an
import. Every other line on which `import` is code is refused, unless the
word is an argument label `import:` or a member `.import`: among them an
attribute outside the three, an attribute with arguments, a path on the next
line, a second statement after a `;`, and a module whose name in backticks
is not a plain identifier. @_exported is refused wherever it is code,
because it gives a module's importers its imports too.
"""

import re

ATTRIBUTES = {"@testable", "@preconcurrency", "@_implementationOnly"}
IMPORT = re.compile(
    r"^\s*(?P<attributes>(?:@\w+\s+)*)"
    r"(?:(?:public|package|internal|fileprivate|private)\s+)?"
    r"import\s+(?:(?:typealias|struct|class|enum|protocol|let|var|func)\s+)?"
    r"(?P<module>[A-Za-z_]\w*)(?:\.[A-Za-z_]\w*)*\s*$"
)
IMPORT_WORD = re.compile(r"(?<![\w`.$])import(?![\w`])")
EXPORTED = re.compile(r"@_exported(?!\w)")


def imports(lines, name):
    """Each import on <lines>, a code view, as (line number, module), and a
    refusal for each line on which `import` cannot be read."""
    found, refused = [], []
    for number, line in enumerate(lines, 1):
        if EXPORTED.search(line):
            refused.append("%s:%d: @_exported, which gives a module's importers its imports too, is refused"
                           % (name, number))
        words = [w for w in IMPORT_WORD.finditer(line) if not re.match(r"\s*:", line[w.end():])]
        if not words:
            continue
        match = IMPORT.match(line)
        if not match:
            refused.append("%s:%d: cannot read the import: %s" % (name, number, line.strip()))
            continue
        unknown = [a for a in match.group("attributes").split() if a not in ATTRIBUTES | {"@_exported"}]
        if unknown:
            refused.append("%s:%d: cannot read the attribute %s before import" % (name, number, unknown[0]))
        found.append((number, match.group("module")))
    return found, refused
