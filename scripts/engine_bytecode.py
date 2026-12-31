"""For Python in the app that the interpreter compiles at each start, or whose
bytecode is not of its source:

  engine_bytecode.py <bundle>

scripts/check_engine_bundle.sh runs it with the interpreter python.lock pins,
so what is asked here of a file is asked of the interpreter that will read it:
where it looks for a source's bytecode, the number that begins bytecode of its
version, and its hash of a source.

It fails on:

- a source with no bytecode where the interpreter looks for it;
- bytecode of another version of Python, or cut short;
- bytecode that counts by its source's date, which an install can change, or
  that the interpreter would compare with its source at each start: each is to
  be marked unchecked-hash;
- bytecode whose hash is not its source's. The interpreter would run it and say
  nothing;
- bytecode the interpreter never reads: of no source beside it, or for
  Python's -O and -OO.
"""

import importlib.util
import os
import sys

# The flags of bytecode that holds its source's hash and is not checked.
UNCHECKED_HASH = 1
SHOWN = 20


def wrong(source, bytecode):
    """What is wrong in the bytecode at <bytecode>, of the source at <source>."""
    try:
        with open(bytecode, "rb") as handle:
            header = handle.read(16)
    except FileNotFoundError:
        return "has no bytecode, so each start would compile it"
    if len(header) < 16:
        return "has bytecode that is cut short"
    if header[:4] != importlib.util.MAGIC_NUMBER:
        return "has bytecode of another version of Python"
    if int.from_bytes(header[4:8], "little") != UNCHECKED_HASH:
        return "has bytecode that is not marked unchecked-hash"
    with open(source, "rb") as handle:
        if header[8:] != importlib.util.source_hash(handle.read()):
            return "has bytecode made from another source"
    return None


def problems(bundle):
    """What is wrong in <bundle>, and how many sources it has."""
    held = [os.path.join(at, name) for at, _, names in os.walk(bundle) for name in names]
    sources = {importlib.util.cache_from_source(path, optimization=""): path
               for path in held if path.endswith(".py")}
    found = []
    for bytecode, source in sources.items():
        problem = wrong(source, bytecode)
        if problem:
            found.append("%s %s" % (os.path.relpath(source, bundle), problem))
    for path in held:
        if path.endswith(".pyc") and path not in sources:
            found.append("%s is bytecode the interpreter never reads" % os.path.relpath(path, bundle))
    if not sources:
        found.append("the bundle holds no Python")
    return sorted(found), len(sources)


def main(bundle):
    found, count = problems(bundle)
    for problem in found[:SHOWN]:
        print("engine_bytecode: " + problem, file=sys.stderr)
    if len(found) > SHOWN:
        print("engine_bytecode: and %d more" % (len(found) - SHOWN), file=sys.stderr)
    if not found:
        print("engine_bytecode: each of the %d sources of Python has bytecode of its own" % count)
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1]))
