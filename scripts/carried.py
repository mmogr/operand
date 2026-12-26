"""What the app carries and the licence of each, as the app's Licences screen
lists it.

  carried.py list             prints the list, which scripts/embed_engine.sh
                              keeps in the app as Acknowledgements/carried.json
  carried.py check <bundle>   for a thing the app carries that its list lacks

Nothing in the list is written here twice. Its versions are those of
Config/Version.xcconfig for the app, python.lock for CPython, SymPy and mpmath,
the table of docs/python-licences.md for what is built into CPython, and the
font's own file. A project of that table must have one notice in
SymPyEngine/Notices, fetched from the version the table gives, and the table
must be of the CPython python.lock pins.

`check` fails on:

- a list that is not the one `list` prints, or a licence it names that is not in
  the bundle, is not the file it is of, or is not text the screen can read;
- a file of Acknowledgements that is not listed, but for the three that say
  where the licences are from: this list, sources.txt and python-licences.md;
- a package beside the bridge in the site-packages, a font or a framework that
  is of nothing listed. A framework is CPython's when it is one of the modules
  `make app-engine` installed, and the app's own when it is a module of Sources;
- a Swift package that Package.swift or the app's project takes from elsewhere,
  whose code would be in the app's binary with nothing in the bundle to show it.

It does not read the binaries: what is built into CPython is found by hand, as
docs/python-licences.md says, when the pin moves.
"""

import glob
import json
import os
import re
import struct
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
INSTALL = ".build/python"
FOLDER = "Acknowledgements"
LIST = "carried.json"
FONTS = "Sources/Editor/Resources"
# Where the package manager puts the resources of the target Editor.
FONT_BUNDLE = "Operand_Editor.bundle"
# The archives of python.lock the app carries, each with its project's name and
# the name its licence has in the bundle. scripts/embed_engine.sh copies them.
PINNED = [("python", "CPython", "CPython-LICENSE.txt"), ("sympy", "SymPy", "SymPy-LICENSE"),
          ("mpmath", "mpmath", "mpmath-LICENSE")]
# The notice of the code CPython took into its own sources, of no one project.
INCORPORATED = "CPython-license.rst"
NOT_LICENCES = {LIST, "sources.txt", "python-licences.md"}


class Refused(Exception):
    """The files the list is made from do not agree."""


def read(path):
    with open(os.path.join(ROOT, path), encoding="utf-8") as handle:
        return handle.read()


def found(pattern, text, what):
    match = re.search(pattern, text, re.M)
    if not match:
        raise Refused("%s has no line the list can read its version from" % what)
    return match.group(1)


def pins():
    """The version of each archive python.lock pins."""
    return dict(line.split()[:2] for line in read("python.lock").splitlines() if line and line[0] != "#")


def built_in(python):
    """What the table of docs/python-licences.md says is built into CPython:
    each project's name, version and notice."""
    page = read("docs/python-licences.md")
    if found(r"XCframework of CPython\s+(\d+\.\d+\.\d+)", page, "docs/python-licences.md") != python:
        raise Refused("docs/python-licences.md is not of CPython %s, which python.lock pins" % python)
    notices = dict(line.split()[:2] for line in read("SymPyEngine/Notices/sources.txt").splitlines()
                   if line and line[0] != "#")
    if notices.pop(INCORPORATED, None) != "v" + python:
        raise Refused("SymPyEngine/Notices/%s is not of CPython %s, which python.lock pins" % (INCORPORATED, python))
    table = found(r"^## Built in\n((?:.*\n)*?)## ", page, "docs/python-licences.md")
    rows = []
    for line in re.findall(r"^\| (?!Project |---)(.*) \|$", table, re.M):
        project, _, version = [cell.strip().replace("`", "") for cell in line.split(" | ")][:3]
        ours = [name for name in notices if re.search(r"\b%s\b" % re.escape(name.split("-")[0]), project)]
        if len(ours) != 1:
            raise Refused("docs/python-licences.md has %s, which has %d notices in SymPyEngine/Notices and is to have one"
                          % (project, len(ours)))
        # A tag spells a version its own way: v3.4.7, openssl-3.5.10, R_2_11_0.
        tag = notices.pop(ours[0])
        number = version.split()[-1]
        if number != re.sub(r"^\D+(?=\d+\.)", "", tag.replace("_", ".")):
            raise Refused("SymPyEngine/Notices/%s was fetched at %s, and docs/python-licences.md has %s %s"
                          % (ours[0], tag, project, version))
        # A commit is told by its first eight digits.
        rows.append((project, re.sub(r"\b([0-9a-f]{8})[0-9a-f]{32}\b", r"\1", version), ours[0]))
    if notices:
        raise Refused("SymPyEngine/Notices/%s is of nothing docs/python-licences.md has" % sorted(notices)[0])
    return rows


def font_names(path):
    """The family and the version in the name table of the font at <path>."""
    with open(path, "rb") as handle:
        data = handle.read()
    tables = {data[at:at + 4]: struct.unpack(">L", data[at + 8:at + 12])[0]
              for at in range(12, 12 + 16 * struct.unpack(">H", data[4:6])[0], 16)}
    start = tables[b"name"]
    _, count, texts = struct.unpack(">3H", data[start:start + 6])
    names = {}
    for at in range(start + 6, start + 6 + 12 * count, 12):
        platform, _, _, name, length, offset = struct.unpack(">6H", data[at:at + 12])
        if platform == 3:
            begin = start + texts + offset
            names[name] = data[begin:begin + length].decode("utf-16-be")
    return names[1], re.sub(r"^Version ", "", names[5])


def fonts():
    """The path of each font the editor bundles."""
    return sorted(glob.glob(os.path.join(ROOT, FONTS, "*.[ot]tf")))


def carried():
    """The list: the app, then what it carries, then what is built into
    CPython. `file` is the licence's place in the bundle."""
    pinned = pins()
    python = pinned["python"]
    app = found(r"^MARKETING_VERSION = (\S+)", read("Config/Version.xcconfig"), "Config/Version.xcconfig")
    rows = [("app", "Operand", app, FOLDER + "/Operand-LICENSE")]
    rows += [("carried", name, pinned[pin], "%s/%s" % (FOLDER, notice)) for pin, name, notice in PINNED]
    rows += [("carried",) + font_names(font) + (FONT_BUNDLE + "/OFL.txt",) for font in fonts()]
    rows += [("in CPython", name, version, "%s/%s" % (FOLDER, notice)) for name, version, notice in built_in(python)]
    rows += [("in CPython", "Other code in CPython", python, "%s/%s" % (FOLDER, INCORPORATED))]
    return [dict(zip(("part", "name", "version", "file"), row)) for row in rows]


def written(rows):
    return json.dumps(rows, indent=1, ensure_ascii=False) + "\n"


def same(bundled, source):
    try:
        with open(bundled, "rb") as one, open(os.path.join(ROOT, source), "rb") as other:
            return one.read() == other.read()
    except OSError:
        return False


def words(path):
    """The words of the file at <path>, or none where it is not text in UTF-8."""
    try:
        with open(path, encoding="utf-8") as handle:
            return handle.read().split()
    except UnicodeDecodeError:
        return []


def names(folder):
    return sorted(os.listdir(folder)) if os.path.isdir(folder) else []


def check(bundle):
    """What is wrong in <bundle>."""
    rows = carried()
    problems = []
    folder = os.path.join(bundle, FOLDER)
    try:
        with open(os.path.join(folder, LIST), encoding="utf-8") as handle:
            listed = handle.read()
    except OSError:
        listed = None
    if listed != written(rows):
        problems.append("%s/%s is not what scripts/carried.py lists" % (FOLDER, LIST))
    files = {row["file"] for row in rows}
    for path in sorted(files):
        if not os.path.isfile(os.path.join(bundle, path)):
            problems.append("%s is listed, and is not in the bundle" % path)
        elif not words(os.path.join(bundle, path)):
            problems.append("%s is not text in UTF-8, which the screen reads" % path)
    for bundled, source in ((FOLDER + "/Operand-LICENSE", "LICENSE"), (FONT_BUNDLE + "/OFL.txt", FONTS + "/OFL.txt")):
        if not same(os.path.join(bundle, bundled), source):
            problems.append("%s is not %s whole" % (bundled, source))
    for name in names(folder):
        if name not in NOT_LICENCES and "%s/%s" % (FOLDER, name) not in files:
            problems.append("%s/%s is carried and not listed" % (FOLDER, name))

    pinned = pins()
    ours = {"bridge"}
    for pin, _, _ in PINNED:
        ours |= {pin} | {"%s-%s.%s" % (pin, pinned[pin], kind) for kind in ("dist-info", "data")}
    for site in glob.glob(os.path.join(bundle, "python/lib/python3*/site-packages")):
        for name in names(site):
            if name not in ours and name != "__pycache__":
                problems.append("%s is carried and not listed" % os.path.relpath(os.path.join(site, name), bundle))

    known = {os.path.basename(font) for font in fonts()}
    for at, _, held in os.walk(bundle):
        for name in held:
            if name.lower().endswith((".otf", ".ttf", ".ttc", ".woff", ".woff2")) and name not in known:
                problems.append("%s is carried and not listed" % os.path.relpath(os.path.join(at, name), bundle))

    modules = {"Python"} | set(names(os.path.join(ROOT, "Sources")))
    for module in glob.glob(os.path.join(ROOT, INSTALL, "python/Python.xcframework/ios-*/lib-*/python3*/lib-dynload/*.so")):
        modules.add(os.path.basename(module).split(".")[0])
    for name in names(os.path.join(bundle, "Frameworks")):
        if name.split(".")[0] not in modules:
            problems.append("Frameworks/%s is carried and not listed" % name)

    if re.search(r"\.package\(", read("Package.swift")):
        problems.append("Package.swift takes a package from elsewhere, which is not listed")
    if "XCRemoteSwiftPackageReference" in read("App/Operand.xcodeproj/project.pbxproj"):
        problems.append("App/Operand.xcodeproj takes a package from elsewhere, which is not listed")
    return problems


def main(arguments):
    try:
        if arguments == ["list"]:
            sys.stdout.buffer.write(written(carried()).encode("utf-8"))
            return 0
        if len(arguments) == 2 and arguments[0] == "check":
            problems = check(arguments[1])
        else:
            sys.exit(__doc__)
    except Refused as refused:
        problems = [str(refused)]
    for problem in problems:
        print("carried: " + problem, file=sys.stderr)
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
