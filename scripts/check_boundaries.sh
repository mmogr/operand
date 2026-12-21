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
# - Only SymPyEngine imports Python or PythonKit, and only Intelligence
#   imports a model framework, FoundationModels or CoreML, whatever a row
#   allows: a row that allows one elsewhere fails as well. Otherwise the
#   interpreter spreads past the one module that can be replaced whole
#   (ADR 0002), or a model reaches code that computes a result (ADR 0004).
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
# - Every file under Sources, Tests and App/Operand, the folders the package
#   and the app compile, is Swift, because this check does not read what another
#   language includes or imports. A kind of file a target needs, such as an
#   asset catalogue, joins ALLOWED in the change that needs it. A file that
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
import sys

root = sys.argv[1]
sys.path.insert(0, os.path.join(root, "scripts"))
import swift_imports  # noqa: E402
import swift_source  # noqa: E402
import tree  # noqa: E402

# The rows of the module table in docs/spec.md for the modules that exist:
# each module, its folder, and what it may import. The app's one file uses
# SwiftUI's App and WindowGroup, and shows AppUI's first view.
MODULES = [
    ("ExpressionCore", "Sources/ExpressionCore", ["Foundation"]),
    ("MathLayout", "Sources/MathLayout", ["ExpressionCore"]),
    ("Operations", "Sources/Operations", ["ExpressionCore"]),
    ("EngineInterface", "Sources/EngineInterface", ["ExpressionCore", "Operations"]),
    # The engine over an interpreter it is given: os gives the lock an
    # interrupt is sent under and the signpost of the engine's loading.
    ("EngineHost", "Sources/EngineHost", ["os", "EngineInterface", "Operations", "ExpressionCore"]),
    ("Worksheet", "Sources/Worksheet", ["ExpressionCore", "MathLayout", "Operations", "EngineInterface"]),
    ("Keypad", "Sources/Keypad", ["SwiftUI", "ExpressionCore", "Operations"]),
    # The editor reads its bundled maths font with Core Text, which SwiftUI
    # does not expose: the glyphs' outlines and metrics and the font's MATH
    # table; Foundation gives the bundle the font is in.
    ("Editor", "Sources/Editor", ["SwiftUI", "CoreText", "Foundation", "MathLayout", "ExpressionCore"]),
    # Observation makes the state the views draw observable without SwiftUI.
    ("AppUI", "Sources/AppUI",
     ["SwiftUI", "Observation", "ExpressionCore", "MathLayout", "Operations", "EngineInterface", "Worksheet", "Keypad", "Editor"]),
    ("the app target", "App/Operand", ["SwiftUI", "AppUI"]),
]
# The modules of test support: what the tests share, each with its folder and
# what it may import. Every test target may import each of them.
SUPPORT = [
    # Foundation reads and writes the committed fixtures.
    ("TestSupport", "Tests/TestSupport", ["Foundation", "ExpressionCore", "Operations", "EngineInterface"]),
]
# The programs a make target runs to write a committed fixture, each with its
# folder and what it may import. Nothing imports one.
TOOLS = [
    ("FixtureWriter", "Tests/FixtureWriter", ["Foundation", "TestSupport"]),
]
APP = "App/Operand"
ONLY = {"Python": "SymPyEngine", "PythonKit": "SymPyEngine",
        "FoundationModels": "Intelligence", "CoreML": "Intelligence"}
EXCLUDED = "Trial"
COMPILED = ("Sources/", "Tests/", APP + "/")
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
row_folders = {folder for _, folder, _ in rows}
for folder in folders("Sources") + folders("Tests"):
    if folder not in row_folders:
        problem("%s: no row in the table in scripts/check_boundaries.sh" % folder)

counts = {folder: 0 for _, folder, _ in rows}
swift = excluded = 0
for path in tree.files(root, "check_boundaries"):
    if path.startswith(EXCLUDED + "/"):
        excluded += 1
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
