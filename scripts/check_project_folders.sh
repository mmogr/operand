#!/bin/sh
# For a file in a folder of an Xcode project that Xcode does not compile, such
# as a README: it copies one into the bundle of an app or a test. The app's
# project names its folders and none of the files in them (App/project.yml),
# so such a file would ship with nothing in the project changed to say so.
#
# Every file git lists (scripts/tree.py) under a folder a project names that
# way is Swift, C, a C header or a module map, by its name's last part. One
# that is not is refused, unless the project excludes it, as it does for a
# path under `excludes` in its spec. It reads the committed projects, which
# scripts/check_project_is_current.sh holds to their specs, and refuses to
# pass when none names a folder, or a named folder holds no file.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
exec xcrun python3 -I - "$root" <<'PY'
import os
import re
import sys

root = sys.argv[1]
sys.path.insert(0, os.path.join(root, "scripts"))
import tree  # noqa: E402

NAME = "check_project_folders"
COMPILED = (".swift", ".c", ".h", ".modulemap")
OBJECT = r"^\t\t(\w+) (?:/\* [^\n]*? \*/ )?= \{\n\t\t\tisa = %s;\n(.*?)^\t\t\};$"
LIST = r"^\t\t\t%s = \(\n(.*?)^\t\t\t\);$"
ITEM = re.compile(r'^\t\t\t\t("(?:[^"\\]|\\.)*"|[^\s"]+)(?: /\*.*\*/)?,$', re.M)


def objects(text, kind):
    """Each object of <kind> in a project file, as its identifier and body."""
    return re.findall(OBJECT % kind, text, re.M | re.S)


def items(body, key):
    """The items of the list <key> of an object, or none."""
    found = re.search(LIST % key, body, re.M | re.S)
    return [plain(item) for item in ITEM.findall(found.group(1))] if found else []


def plain(value):
    return re.sub(r"\\(.)", r"\1", value[1:-1]) if value.startswith('"') else value


listed = tree.files(root, NAME)
problems, folders, count = [], [], 0
for project in (p for p in listed if p.endswith(".xcodeproj/project.pbxproj")):
    with open(os.path.join(root, project), encoding="utf-8") as handle:
        text = handle.read()
    sets = {key: items(body, "membershipExceptions")
            for key, body in objects(text, "PBXFileSystemSynchronizedBuildFileExceptionSet")}
    beside = os.path.dirname(os.path.dirname(project))
    for _, body in objects(text, "PBXFileSystemSynchronizedRootGroup"):
        excluded = {item for key in items(body, "exceptions") for item in sets.get(key, [])}
        path = plain(re.search(r"^\t\t\tpath = (.*);$", body, re.M).group(1))
        folder = os.path.normpath(os.path.join(beside, path))
        folders.append(folder)
        held = [p for p in listed if p.startswith(folder + "/")]
        if not held:
            problems.append("%s: %s names it, and git lists no file in it" % (folder, project))
        count += len(held)
        problems += ["%s: Xcode does not compile it, and copies it into the bundle of an app or a test; "
                     "move it out of %s, or name it under excludes in the spec" % (p, folder) for p in held
                     if not p.endswith(COMPILED) and p[len(folder) + 1:] not in excluded]
if not folders:
    problems.append("no project names a folder, so there is nothing to hold")
for line in problems:
    print("%s: %s" % (NAME, line), file=sys.stderr)
if problems:
    sys.exit(1)
print("%s: %d files in the %d folders the projects name, each one Xcode compiles or a project excludes"
      % (NAME, count, len(folders)))
PY
