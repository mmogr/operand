#!/bin/sh
# For an import a module may not make, which would let the layers in the
# module table of docs/spec.md depend in more than one direction. Each rule
# exists for a failure:
#
# - A module imports only what its row below allows. A test target,
#   Tests/<module>Tests, may import its module, Testing, and what its module
#   may. Otherwise a module reaches a module below it, or a UI framework
#   reaches a module that is to build and test without one.
# - Only a test target, or a program that writes a committed fixture such as
#   Tests/FixtureWriter, imports a module of test support, such as the
#   scripted engine in Tests/TestSupport, and a module's row may not allow
#   one. Otherwise code that ships is built on a fake.
# - Only SymPyEngine imports CPython (its module of the CPython API),
#   Python or PythonKit, and only Intelligence imports a model framework,
#   FoundationModels or CoreML, whatever a row allows: a row that allows one
#   elsewhere fails as well. Otherwise the interpreter spreads past the one
#   module that can be replaced whole (ADR 0002), or a model reaches code
#   that computes a result (ADR 0004). SymPyEngine is the one module that
#   links Python, and the app target only embeds the framework;
#   App/project.yml builds it, as it is iOS alone.
# - SymPyEngine's folder holds Sources, its Swift; CPython, the C it needs;
#   and Notices, the licences the app carries, which is data.
# - Every C, Objective-C or C++ source, header and module map git lists,
#   outside Trial, is a file NATIVE names, and includes only what NATIVE
#   lists for it, read once comments are taken out: so only SymPyEngine's
#   shim.h, and scripts/engine_python.c, the program the bridge's tests run
#   in, include Python.h, and the module map names shim.h and links Python,
#   and nothing else. Otherwise C that this check does not read could reach
#   the interpreter from elsewhere.
# - Neither SymPyEngine's C nor its Swift names PyRun_ or Py_CompileString,
#   which run Python given as text: the engine calls the bridge's functions
#   and gives them bytes.
# - The app target, App/Operand, holds exactly one Swift file, its @main, so
#   no code sits where the package's tests do not reach it.
# - Every Swift file is in the folder of a row, and every folder of Sources
#   and Tests has a row, so no code is outside the table. Two things are
#   outside the rule: Package.swift, the package's manifest, and the folder
#   Trial, the engine trial. The trial is a scratch app of its own, which is
#   not in the spec's table and embeds the interpreter; scripts/check_trial.py
#   holds it apart from the app. The exclusion fails once git lists no file
#   under Trial, so it leaves with the folder.
# - A module's row names a folder that exists and holds Swift. A row lands
#   with its module, in the change that adds the folder, so the table never
#   names a module that is not there and no rule checks nothing. A module
#   need not have a test target; a test folder that exists holds Swift.
# - Every file under Sources, Tests, App/Operand and SymPyEngine/Sources,
#   the folders the package and the app compile, is Swift, because this
#   check does not read what another language includes or imports. A kind of
#   file a target needs joins ALLOWED in the change that needs it. The app's
#   icon is in none of them: App/project.yml names it by itself, beside
#   App/Operand. A file that
#   is data and not code joins RESOURCES by its path, as the editor's maths
#   font and its licence do (ADR 0001, amended 2026-12-21).
#
# The files are those scripts/tree.py lists. Swift is read by
# scripts/swift_source.py and its imports by scripts/swift_imports.py. The
# check reads imports only: a dependency declared in Package.swift or
# App/project.yml and never imported is not seen. Python is the one in the
# selected Xcode.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
exec xcrun python3 -I - "$root" <<'PY'
import os
import re
import sys

root = sys.argv[1]
sys.path.insert(0, os.path.join(root, "scripts"))
import swift_imports  # noqa: E402
import swift_source  # noqa: E402
import tree  # noqa: E402

# The rows of the module table in docs/spec.md for the modules that exist:
# each module, its folder, and what it may import. The app's one file uses
# SwiftUI's App and WindowGroup, and shows AppUI's first view over
# SymPyEngine's interpreter, with the clock it gives the engine, and over the
# worksheet WorksheetStore saves.
MODULES = [
    ("ExpressionCore", "Sources/ExpressionCore", ["Foundation"]),
    ("MathLayout", "Sources/MathLayout", ["ExpressionCore"]),
    ("Operations", "Sources/Operations", ["ExpressionCore"]),
    ("EngineInterface", "Sources/EngineInterface", ["ExpressionCore", "Operations"]),
    # The signposted intervals, each of which a debug build also writes to
    # the app's log: os gives the signposts and the log.
    ("Intervals", "Sources/Intervals", ["os"]),
    # The engine over an interpreter it is given: os gives the lock an
    # interrupt is sent under, and Intervals marks the engine's loading.
    ("EngineHost", "Sources/EngineHost", ["os", "Intervals", "EngineInterface", "Operations", "ExpressionCore"]),
    ("Worksheet", "Sources/Worksheet", ["ExpressionCore", "MathLayout", "Operations", "EngineInterface"]),
    # Foundation reads and writes the saved worksheet's file, and os marks
    # its reading at launch with a signpost.
    ("WorksheetStore", "Sources/WorksheetStore", ["Foundation", "os", "Worksheet"]),
    ("Plotting", "Sources/Plotting", ["ExpressionCore", "EngineInterface"]),
    ("Keypad", "Sources/Keypad", ["SwiftUI", "ExpressionCore", "Operations"]),
    # The editor reads its bundled maths font with Core Text, which SwiftUI
    # does not expose: the glyphs' outlines and metrics and the font's MATH
    # table; Foundation gives the bundle the font is in.
    ("Editor", "Sources/Editor", ["SwiftUI", "CoreText", "Foundation", "MathLayout", "ExpressionCore"]),
    # Observation makes the window and the curves observable. Intervals marks
    # each redraw and each sampling of a curve, and os each sampling of an
    # equation in x and y, with a signpost.
    ("Graph", "Sources/Graph",
     ["SwiftUI", "Observation", "os", "Intervals", "ExpressionCore", "EngineInterface", "Plotting"]),
    # Observation makes the state the views draw observable without SwiftUI.
    ("AppUI", "Sources/AppUI",
     ["SwiftUI", "Observation", "ExpressionCore", "MathLayout", "Operations", "EngineInterface", "Worksheet", "Keypad", "Editor", "Graph"]),
    # The CPython API behind EngineHost's interpreter: Foundation gives the
    # thread the interpreter runs on and the bundle its home is in, os the
    # lock its jobs wait under.
    ("SymPyEngine", "SymPyEngine/Sources", ["CPython", "Foundation", "os", "EngineHost"]),
    # The app target makes the store of its worksheet, and Intervals marks
    # its first frame.
    ("the app target", "App/Operand", ["SwiftUI", "AppUI", "SymPyEngine", "EngineHost", "WorksheetStore", "Intervals"]),
]
# SymPyEngine's tests run the engine's contract in the app, against the real
# interpreter.
ENGINE_TESTS = ("SymPyEngineTests", "Tests/SymPyEngineTests",
                ["Testing", "SymPyEngine", "EngineHost", "EngineInterface", "ExpressionCore"])
# The tests of touch drive the app from outside it, through what VoiceOver
# reads, so they import none of its modules.
TOUCH_TESTS = ("TouchTests", "Tests/TouchTests", ["XCTest"])
# The modules of test support: what the tests share, each with its folder and
# what it may import. Every test target may import each of them.
SUPPORT = [
    # Foundation reads and writes the committed fixtures.
    ("TestSupport", "Tests/TestSupport", ["Foundation", "ExpressionCore", "Operations", "EngineInterface"]),
]
# The programs a make target runs to write a committed file, each with its
# folder and what it may import. Nothing imports one.
TOOLS = [
    ("FixtureWriter", "Tests/FixtureWriter", ["Foundation", "TestSupport"]),
    # The app's icon: Core Graphics and Image I/O make a PNG of its pixels.
    ("IconWriter", "Tests/IconWriter", ["CoreGraphics", "Foundation", "ImageIO"]),
]
APP = "App/Operand"
ONLY = {"CPython": "SymPyEngine", "Python": "SymPyEngine", "PythonKit": "SymPyEngine",
        "FoundationModels": "Intelligence", "CoreML": "Intelligence"}
EXCLUDED = "Trial"
COMPILED = ("Sources/", "Tests/", APP + "/", "SymPyEngine/Sources/", "SymPyEngine/CPython/")
ENGINE = "SymPyEngine"
ENGINE_FOLDERS = {"SymPyEngine/Sources", "SymPyEngine/CPython", "SymPyEngine/Notices"}
# The C of SymPyEngine, each file by its path with what it may include. The
# module map's lines, less comments, are MODULE_MAP's.
NATIVE = {
    "SymPyEngine/CPython/shim.h": {"Python/Python.h", "stdbool.h"},
    "SymPyEngine/CPython/interrupt.c": {"shim.h", "signal.h"},
    "SymPyEngine/CPython/module.modulemap": set(),
    "scripts/engine_python.c": {"Python/Python.h"},
}
NATIVE_KINDS = (".c", ".h", ".m", ".mm", ".cc", ".cpp", ".hpp", ".modulemap")
MODULE_MAP = ["module CPython [system] {", 'header "shim.h"', 'link framework "Python"', "export *", "}"]
# What runs Python given as text, which the engine never does.
RUNS_TEXT = re.compile(r"\b(PyRun_\w*|Py_CompileString\w*)")
ALLOWED = (".swift",)
# Each file a target copies into its bundle as data, by its path.
RESOURCES = {"Sources/Editor/Resources/STIXTwoMath-Regular.otf", "Sources/Editor/Resources/OFL.txt"}

problems = []


def problem(message):
    problems.append("check_boundaries: " + message)


def folders(parent):
    path = os.path.join(root, parent)
    if not os.path.isdir(path):
        return []
    return sorted(parent + "/" + f for f in os.listdir(path) if os.path.isdir(os.path.join(path, f)))


support = {module for module, _, _ in SUPPORT}
tested = {module for module, _, _ in MODULES}
rows = []
for module, folder, allowed in MODULES + SUPPORT + TOOLS:
    if not os.path.isdir(os.path.join(root, folder)):
        problem("the table names %s for %s, which does not exist; a row lands with its module's folder"
                % (folder, module))
    for name in allowed:
        if name in ONLY and ONLY[name] != module:
            problem("the row for %s allows %s, which only %s may import" % (module, name, ONLY[name]))
        if name in support and module in tested:
            problem("the row for %s allows %s, which only a test target may import" % (module, name))
    rows.append((module, folder, set(allowed)))
    if folder.startswith("Sources/"):
        rows.append((module + "Tests", "Tests/%sTests" % module, set(allowed) | {module, "Testing"} | support))
rows.append((ENGINE_TESTS[0], ENGINE_TESTS[1], set(ENGINE_TESTS[2]) | support))
rows.append((TOUCH_TESTS[0], TOUCH_TESTS[1], set(TOUCH_TESTS[2])))
row_folders = {folder for _, folder, _ in rows}
for folder in folders("Sources") + folders("Tests"):
    if folder not in row_folders:
        problem("%s: no row in the table in scripts/check_boundaries.sh" % folder)
for folder in folders(ENGINE):
    if folder not in ENGINE_FOLDERS:
        problem("%s: SymPyEngine holds Sources, CPython and Notices, and nothing else" % folder)


def without_comments(path):
    """The C file <path> with its comments blanked, its lines kept."""
    text = open(os.path.join(root, path), encoding="utf-8").read()
    text = re.sub(r"/\*.*?\*/", lambda m: re.sub(r"[^\n]", " ", m.group(0)), text, flags=re.S)
    return re.sub(r"//[^\n]*", "", text)


def includes(path):
    """Each file the C file <path> includes, as (line, name), and each line
    that includes in a form this check does not read."""
    found, unread = [], []
    for number, line in enumerate(without_comments(path).splitlines(), 1):
        stripped = line.strip()
        if not stripped.startswith("#"):
            continue
        words = stripped[1:].strip()
        if not words.startswith(("include", "import")):
            continue
        name = words.split(None, 1)[1].strip() if len(words.split(None, 1)) == 2 else ""
        if words.split()[0] not in ("include", "import") or len(name) < 2 or name[0] + name[-1] not in ('""', "<>"):
            unread.append(number)
        else:
            found.append((number, name[1:-1]))
    return found, unread


def native(path):
    """The problems of the C file <path> against NATIVE."""
    if path not in NATIVE:
        problem("%s: not Swift, and not a C file that NATIVE names" % path)
        return
    if path.startswith(ENGINE + "/"):
        for number, line in enumerate(without_comments(path).splitlines(), 1):
            if RUNS_TEXT.search(line):
                problem("%s:%d: %s runs Python given as text" % (path, number, RUNS_TEXT.search(line).group(1)))
    if path.endswith(".modulemap"):
        lines = [line.split("//")[0].strip() for line in open(os.path.join(root, path), encoding="utf-8")]
        if [line for line in lines if line] != MODULE_MAP:
            problem("%s: a module map other than the one of shim.h, linking Python, that MODULE_MAP gives" % path)
        return
    found, unread = includes(path)
    for number in unread:
        problem("%s:%d: an include this check does not read" % (path, number))
    for number, name in found:
        if name not in NATIVE[path]:
            problem("%s:%d: includes %s, which NATIVE does not allow it (it allows %s)"
                    % (path, number, name, ", ".join(sorted(NATIVE[path]))))

counts = {folder: 0 for _, folder, _ in rows}
swift = excluded = 0
for path in tree.files(root, "check_boundaries"):
    if path.startswith(EXCLUDED + "/"):
        excluded += 1
        continue
    if path.startswith(ENGINE + "/") and not any(path.startswith(f + "/") for f in ENGINE_FOLDERS):
        problem("%s: SymPyEngine holds Sources, CPython and Notices, and nothing else" % path)
    # Notices is data; a Swift file there is in no module's folder.
    if path.startswith(ENGINE + "/") and not path.startswith(COMPILED) and not path.endswith(".swift"):
        continue
    if path.endswith(NATIVE_KINDS) or path.startswith(ENGINE + "/CPython/"):
        native(path)
        continue
    if path.startswith(COMPILED) and not path.endswith(ALLOWED) and path not in RESOURCES:
        problem("%s: not Swift, and this check does not read what it includes or imports" % path)
    if not path.endswith(".swift") or path == "Package.swift":
        continue
    swift += 1
    row = next((r for r in rows if path.startswith(r[1] + "/")), None)
    if row is None:
        problem("%s: in no module's folder in the table in scripts/check_boundaries.sh" % path)
        continue
    module, folder, allowed = row
    counts[folder] += 1
    source = swift_source.load(root, path, problems, "check_boundaries")
    if source is None:
        continue
    if module == ENGINE:
        for number, line in enumerate(source.code(), 1):
            if RUNS_TEXT.search(line):
                problem("%s:%d: %s runs Python given as text" % (path, number, RUNS_TEXT.search(line).group(1)))
    found, refused = swift_imports.imports(source.code(), path)
    for message in refused:
        swift_source.report(problems, "check_boundaries", message)
    for number, name in found:
        if name in ONLY and ONLY[name] != module:
            problem("%s:%d: %s imports %s, which only %s may import" % (path, number, module, name, ONLY[name]))
        elif name not in allowed:
            problem("%s:%d: %s imports %s, which its row does not allow (it allows %s)"
                    % (path, number, module, name, ", ".join(sorted(allowed))))

if excluded == 0:
    problem("the table leaves out %s, and git lists no file under it; the exclusion leaves with the folder" % EXCLUDED)
if swift == 0:
    problem("git lists no Swift file in %s, so there is nothing to check" % root)
for module, folder, _ in rows:
    if folder == APP and counts[folder] != 1:
        problem("the app target, %s, holds %d Swift files, and is to hold one, its @main" % (folder, counts[folder]))
    elif folder != APP and counts[folder] == 0 and os.path.isdir(os.path.join(root, folder)):
        problem("%s holds no Swift file" % folder)

for line in problems:
    print(line, file=sys.stderr)
if problems:
    sys.exit(1)
print("check_boundaries: %d Swift files keep to the table%s" % (swift - len(swift_source.LEFT), swift_source.left()))
PY
