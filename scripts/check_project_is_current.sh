#!/bin/sh
# For an Xcode project that is not what its spec generates: a change to
# App/project.yml or Trial/project.yml, or a Swift file added to the trial's
# folder, without `make project`, or a project changed by hand. The build reads
# the project, so it would go on building what the spec no longer says. The
# app's project names its folders and not their files, so a file added to one
# changes nothing in it.
#
# It copies the files git lists (scripts/tree.py), all but the projects, into
# a scratch folder, runs the Makefile's own `make project` there, and compares
# every file of every .xcodeproj, byte for byte and both ways: one that
# differs, one the tree lacks and one `make project` does not write each fail.
# The tree is only read. A file git ignores, such as Xcode's own state under
# xcuserdata, is not compared, and a `make project` that fails, or writes no
# project, fails the check. xcodegen is run from $TOOLS_DIR, .build/tools
# unless set.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
exec xcrun python3 -I - "$root" <<'PY'
import os
import shutil
import subprocess
import sys
import tempfile

root = sys.argv[1]
sys.path.insert(0, os.path.join(root, "scripts"))
import tree  # noqa: E402

NAME = "check_project_is_current"


def in_project(path):
    return any(part.endswith(".xcodeproj") for part in path.split("/"))


def content(base, path):
    with open(os.path.join(base, path), "rb") as handle:
        return handle.read()


def first_difference(ours, theirs):
    ours, theirs = ours.split(b"\n"), theirs.split(b"\n")
    for number, (a, b) in enumerate(zip(ours, theirs), 1):
        if a != b:
            return number
    return min(len(ours), len(theirs)) + 1


listed = tree.files(root, NAME)
committed = {p: content(root, p) for p in listed if in_project(p)}
tools = os.environ.get("TOOLS_DIR", ".build/tools")
env = {k: v for k, v in os.environ.items() if k not in ("MAKEFLAGS", "MFLAGS", "MAKELEVEL", "MAKEFILES")}
with tempfile.TemporaryDirectory() as scratch:
    for path in listed:
        if not in_project(path):
            target = os.path.join(scratch, path)
            os.makedirs(os.path.dirname(target), exist_ok=True)
            shutil.copy(os.path.join(root, path), target)
    # The tools are reached through a link at the same relative path, so the
    # recipe runs them by the path it always does, whatever folder the tree
    # is in: a path with a space would not survive the recipe unquoted.
    if not os.path.isabs(tools):
        os.makedirs(os.path.dirname(os.path.join(scratch, tools)), exist_ok=True)
        os.symlink(os.path.join(root, tools), os.path.join(scratch, tools))
    run = subprocess.run(["make", "-C", scratch, "-s", "project"], env=env,
                         stdout=subprocess.PIPE, stderr=subprocess.STDOUT, universal_newlines=True)
    if run.returncode != 0:
        sys.exit("%s: make project failed on a copy of the tree:\n%s" % (NAME, run.stdout))
    written = {}
    for folder, _, names in os.walk(scratch):
        for name in names:
            path = os.path.relpath(os.path.join(folder, name), scratch)
            if in_project(path):
                written[path] = content(scratch, path)

problems = []
for path in sorted(set(committed) | set(written)):
    if path not in committed:
        problems.append("%s: make project writes it, and the tree does not hold it" % path)
    elif path not in written:
        problems.append("%s: make project does not write it" % path)
    elif committed[path] != written[path]:
        problems.append("%s:%d: differs from what make project writes; run make project"
                        % (path, first_difference(committed[path], written[path])))
if not written:
    problems.append("make project wrote no project, so there is nothing to compare")
for line in problems:
    print("%s: %s" % (NAME, line), file=sys.stderr)
if problems:
    sys.exit(1)
print("%s: %d files of the Xcode projects are what make project writes" % (NAME, len(written)))
PY
