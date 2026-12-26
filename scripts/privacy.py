"""What the app's privacy manifests say, held to what is in the app.

  privacy.py source            the manifests git lists
  privacy.py bundle <bundle>   a built app: each program and library in it

Apple asks that the bundle of each executable or library that uses one of its
required-reason APIs has a manifest that gives the reason: the app's own for the
app's code, and a framework's own for the framework's, as neither may rely on
the other's. docs/release.md quotes it, and says what each reason here is for.

`source` fails on a manifest that says data is collected, that anything is
tracked or that a domain is contacted to track; on a key Apple does not list;
and on a reason that is not one Apple lists for that API.

`bundle` holds each manifest in the app to the same, and fails on an API of
Apple's list that a program or library imports with no reason in the manifest of
its own bundle, and on a reason for one it does not import. It fails on an app
with no manifest of its own.

It reads the symbols each file imports (nm) and the names of the Objective-C
methods it calls (otool), so it sees a use whether or not the code ever runs,
and does not see one reached by a name made as the app runs, as ctypes or
NSClassFromString could.
"""

import os
import plistlib
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "scripts"))
import tree  # noqa: E402

NAME = "PrivacyInfo.xcprivacy"
# Apple's list, as "NSPrivacyAccessedAPIType" in its Bundle Resources
# documentation had it on 26 December 2026: each category with its functions, the
# other names it has, and its reasons.
CATEGORIES = {
    "FileTimestamp": (
        "stat fstat fstatat lstat getattrlist getattrlistbulk fgetattrlist getattrlistat",
        "creationDate modificationDate fileModificationDate contentModificationDate fileCreationDate",
        "DDA9.1 C617.1 3B52.1 0A2A.1"),
    "SystemBootTime": ("mach_absolute_time", "systemUptime", "35F9.1 8FFB.1 3D61.1"),
    "DiskSpace": (
        "statfs statvfs fstatfs fstatvfs getattrlist fgetattrlist getattrlistat",
        "volumeAvailableCapacity volumeTotalCapacity systemFreeSize systemSize fileSystemFreeSize fileSystemSize",
        "85F4.1 E174.1 7D9E.1 B728.1"),
    "ActiveKeyboards": ("", "activeInputModes", "3EC4.1 54BD.1"),
    # AppStorage keeps what it holds in the user defaults.
    "UserDefaults": ("", "userDefaults standardUserDefaults appStorage", "CA92.1 1C8F.1 C56D.1 AC6B.1"),
}
PREFIX = "NSPrivacyAccessedAPICategory"
KEYS = {"NSPrivacyTracking", "NSPrivacyTrackingDomains", "NSPrivacyCollectedDataTypes", "NSPrivacyAccessedAPITypes"}
# What a library imports and nothing in the app calls, for which there is no
# reason to give. os.statvfs and os.fstatvfs are the only callers of these in
# CPython (Modules/posixmodule.c), and these files the only ones that name them
# or what is made from them; `bundle` fails once another does.
UNCALLED = {("Python", "statfs"), ("Python", "fstatfs")}
CALLERS = re.compile(r"\b(f?statvfs|disk_usage)\b")
MAY_NAME = {"os.py", "shutil.py", "multiprocessing/heap.py"}
MACH_O = (b"\xcf\xfa\xed\xfe", b"\xca\xfe\xba\xbe")


def says(path, where):
    """What is wrong in the manifest at <path>, and the reasons it gives for
    each category."""
    problems, reasons = [], {}
    try:
        with open(path, "rb") as handle:
            manifest = plistlib.load(handle)
    except (OSError, ValueError, plistlib.InvalidFileException):
        return ["%s cannot be read as a property list" % where], reasons
    for key in sorted(set(manifest) ^ KEYS):
        problems.append("%s %s %s" % (where, "has a key Apple does not list," if key in manifest else "lacks", key))
    for one in manifest.get("NSPrivacyCollectedDataTypes", []):
        problems.append("%s says data is collected: %s" % (where, one.get("NSPrivacyCollectedDataType")))
    if manifest.get("NSPrivacyTracking"):
        problems.append("%s says that data is used to track" % where)
    for domain in manifest.get("NSPrivacyTrackingDomains", []):
        problems.append("%s names a domain that tracks: %s" % (where, domain))
    for one in manifest.get("NSPrivacyAccessedAPITypes", []):
        category = one.get("NSPrivacyAccessedAPIType", "").replace(PREFIX, "", 1)
        given = one.get("NSPrivacyAccessedAPITypeReasons", [])
        if category not in CATEGORIES:
            problems.append("%s has a category Apple does not list: %s" % (where, category))
            continue
        reasons[category] = given
        if not given:
            problems.append("%s gives no reason for %s" % (where, category))
        for reason in given:
            if reason not in CATEGORIES[category][2].split():
                problems.append("%s gives %s for %s, which Apple does not list for it" % (where, reason, category))
    return problems, reasons


def out(*command):
    return subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, check=True,
                          universal_newlines=True, errors="replace").stdout


def names(path):
    """The names in Apple's list that the program or library at <path> uses,
    each with its categories."""
    imported = [line.split()[-1] for line in out("xcrun", "nm", "-u", path).splitlines() if line and line[-1] != ":"]
    methods = [line.split(None, 1)[1] for line in
               out("xcrun", "otool", "-v", "-s", "__TEXT", "__objc_methname", path).splitlines()
               if re.match(r"[0-9a-f]{16}\s+\S", line)]
    found = {}
    for category, (functions, others, _) in CATEGORIES.items():
        functions = set(functions.split())
        words = re.compile("|".join(others.split()) or r"(?!)", re.I)
        for symbol in imported:
            plain = symbol[1:] if symbol.startswith("_") else symbol
            plain = plain.split("$INODE64")[0]
            if plain in functions:
                found.setdefault(plain, set()).add(category)
            elif words.search(plain):
                found.setdefault(symbol, set()).add(category)
        for method in methods:
            if words.fullmatch(method):
                found.setdefault(method, set()).add(category)
    return found


def libraries(bundle):
    """Each program and library in <bundle>, by the bundle that holds it. The
    tests Xcode puts in the app under PlugIns are not the app's."""
    held = {bundle: []}
    for folder, folders, files in os.walk(bundle):
        folders[:] = [name for name in folders if not name.endswith(".xctest")]
        for name in files:
            path = os.path.join(folder, name)
            if os.path.islink(path):
                continue
            with open(path, "rb") as handle:
                if handle.read(4) not in MACH_O:
                    continue
            owner = folder
            while owner != bundle and not owner.endswith((".framework", ".appex")):
                owner = os.path.dirname(owner)
            held.setdefault(owner, []).append(path)
    return held


def bundle_problems(bundle):
    problems = []
    if not os.path.isfile(os.path.join(bundle, NAME)):
        problems.append("the app has no %s" % NAME)
    for owner, paths in sorted(libraries(bundle).items()):
        inside = os.path.relpath(owner, bundle)
        manifest = os.path.join(owner, NAME)
        where = os.path.normpath(os.path.join(inside, NAME))
        reasons = {}
        if os.path.isfile(manifest):
            found, reasons = says(manifest, where)
            problems += found
        used = set()
        for path in sorted(paths):
            library = os.path.basename(path)
            for name, categories in sorted(names(path).items()):
                if (library, name) in UNCALLED:
                    continue
                used |= categories
                if not categories & set(reasons):
                    problems.append("%s uses %s, and %s gives no reason for %s"
                                    % (os.path.relpath(path, bundle), name, where, " or ".join(sorted(categories))))
        for category in sorted(set(reasons) - used):
            problems.append("%s gives a reason for %s, which nothing beside it uses" % (where, category))
    for folder, _, files in os.walk(os.path.join(bundle, "python")):
        for name in files:
            path = os.path.join(folder, name)
            inside = re.sub(r"^python/lib/python3[^/]*/", "", os.path.relpath(path, bundle))
            if not name.endswith(".py") or inside in MAY_NAME:
                continue
            with open(path, encoding="utf-8", errors="replace") as handle:
                match = CALLERS.search(handle.read())
            if match:
                problems.append("%s names %s, which reads the disk's space, and Python.framework gives no reason for it"
                                % (os.path.relpath(path, bundle), match.group()))
    return problems


def main(arguments):
    if arguments == ["source"]:
        listed = [path for path in tree.files(ROOT, "privacy") if path.endswith(".xcprivacy")]
        problems = [] if listed else ["git lists no manifest"]
        for path in listed:
            problems += says(os.path.join(ROOT, path), path)[0]
        verdict = "%d manifests say that nothing is collected or tracked, and give only reasons Apple lists" % len(listed)
    elif len(arguments) == 2 and arguments[0] == "bundle":
        problems = bundle_problems(arguments[1].rstrip("/"))
        verdict = "each required-reason API the app and its libraries import has a reason in the manifest beside it"
    else:
        sys.exit(__doc__)
    for problem in problems:
        print("privacy: " + problem, file=sys.stderr)
    if problems:
        return 1
    print("privacy: " + verdict)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
