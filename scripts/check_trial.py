"""For an engine trial that could be built into the shipped app, taken for
it, let a compiler warning pass, or be built without its interpreter.

The trial is a project of its own, Trial/EngineTrial.xcodeproj, generated
from Trial/project.yml. This fails when:

- App/project.yml, Package.swift, a file under Config, or any file of
  App/Operand.xcodeproj, each as git tracks or would track it, names, in any
  case and as a whole word or path component, `trial` or `EngineTrial` (the
  trial's folder, target and project), `Python.xcframework`,
  `.build/engine` or `.build/python`, so the app's project cannot list a
  file, a target or a project of the trial, or an interpreter, by those
  names. The app embeds the interpreter `make app-engine` installs, from the
  archive python.lock pins, its checksum checked, and names it only by its
  one path, `../.build/python/python/Python.xcframework` (APP_FRAMEWORK):
  its spec as a framework dependency's path; its project in a file
  reference of that path, the comments Xcode writes that name it, and the
  framework search path xcodegen writes for it, its folder
  `../.build/python/python`. The project holds exactly one such file
  reference, and uses it only to embed the framework in the app and, if at
  all, to link it in SymPyEngine: each build file of it is in the app
  target's Embed Frameworks phase or SymPyEngine's Frameworks phase, and the
  app's is there;
- the app's spec, its project, Package.swift or a file under Config links
  Python itself (`-framework Python`, `-lpython`), searches
  /Library/Frameworks for a framework, or writes a variable, `$(`, in a
  line that names `.build` or an xcframework, so no other Python is linked
  and the one path cannot be written another way; or the app's project holds
  a folder reference into .build;
- in the app's spec, its project or a file under Config, FRAMEWORK_SEARCH_PATHS
  holds anything but what SEARCH_PATHS lists, `$(inherited)`, the folder
  Xcode builds the package's frameworks in, and the framework's folder; or
  OTHER_LDFLAGS holds a `-framework`, `-F` or `-l` flag, or a variable, so
  the app can neither find nor link another Python however the setting is
  written;
- git tracks a symbolic link that points into .build, so no file of the
  repository is a way into what is installed there;
- a key in either spec is quoted, or a line of a build-settings block in
  either project is not a bare-word key set to a value (or an item of a list
  value), so no key is written with an escape or a condition there;
- PRODUCT_BUNDLE_IDENTIFIER or SWIFT_TREAT_WARNINGS_AS_ERRORS is named on a
  line of a spec or a project that is not the plain setting of it, or at all
  in a file under Config;
- a bundle identifier cannot be read as one: each PRODUCT_BUNDLE_IDENTIFIER
  in the two specs (exactly one line in the trial's, and one or more in the
  app's, one a target, each read as YAML reads it, so quotes and a comment
  are taken off) and in every build
  configuration of the two projects that sets one (unquoted) must be
  dot-separated words of letters, digits and hyphens, so an empty one or one
  built from a variable such as `$(APP)` is refused;
- any of the trial's identifiers equals any of the app's, compared without
  regard to case;
- the trial's spec does not set SWIFT_TREAT_WARNINGS_AS_ERRORS to YES, or a
  build configuration of the trial's target does not set both a bundle
  identifier and SWIFT_TREAT_WARNINGS_AS_ERRORS = YES, which `make
  build-trial` relies on for a compiler warning to fail it;
- the Makefile's `build-trial:` line does not name engine-bootstrap among its
  prerequisites, so the trial would build with whatever is in .build/engine.

Not seen: a file of the trial copied into the app's folder under another
name; the interpreter reached by a path that names none of the words, or
names one written another way (a doubled slash);
a literal CFBundleIdentifier in an Info.plist the trial's target is given;
an xcconfig outside Config that the trial's target is given, which can set
either setting; and a setting passed on the xcodebuild line of `build-trial`
in the Makefile, such as the identifier or SWIFT_TREAT_WARNINGS_AS_ERRORS=NO.
That each project is what `make project` writes from its spec is
scripts/check_project_is_current.sh's to hold.
"""

import os
import re
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import yaml_subset  # noqa: E402

IDENTIFIER = re.compile(r"^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$")
# The one path the app's spec and project may give the interpreter by.
APP_FRAMEWORK = "../.build/python/python/Python.xcframework"
# What the app may hold that names the interpreter, taken out of a line before
# it is read for REACH: the spec's dependency on APP_FRAMEWORK; the one file
# reference to it; and Xcode's comments that name that reference.
ALLOWED_NAMING = {
    "spec": [re.compile(r"^ *- framework: %s$" % re.escape(APP_FRAMEWORK))],
    "project": [
        re.compile(r"lastKnownFileType = wrapper\.xcframework; name = Python\.xcframework; path = %s; "
                   r"sourceTree = \"<group>\";" % re.escape(APP_FRAMEWORK)),
        re.compile(r"^\t*\"\\\"%s\\\"\",$" % re.escape(os.path.dirname(APP_FRAMEWORK))),
        re.compile(r"/\* Python\.xcframework(?: in (?:Frameworks|Embed Frameworks))? \*/"),
    ],
}
FRAMEWORK_REFERENCE = re.compile(r"isa = PBXFileReference;[^\n]*Python\.xcframework", re.I)
REACH = ("trial", "enginetrial", "python.xcframework", ".build/engine", ".build/python")
# What no file of the app's may hold, whatever it is allowed to name.
LINKS = re.compile(r"-framework\W+python\b|-lpython|/library/frameworks", re.I)
VARIABLE_PATH = re.compile(r"\$\(.*(\.build|xcframework)|(\.build|xcframework).*\$\(", re.I)
# All a framework search path of the app's may hold.
SEARCH_PATHS = {"$(inherited)", "$(BUILT_PRODUCTS_DIR)/PackageFrameworks", os.path.dirname(APP_FRAMEWORK)}
# A setting of the app's held to a list of what it may hold, in a spec's
# line, an xcconfig's or a project's, with any condition after the key.
HELD = re.compile(r"^\s*(FRAMEWORK_SEARCH_PATHS|OTHER_LDFLAGS)(?:\[[^\]]*\])*\s*(?::|=)\s*(.*?);?\s*$")
FOLDER_REFERENCE = re.compile(r"isa = PBXFileReference;[^\n]*lastKnownFileType = \"?folder[^\n]*\.build", re.I)
KEYS = ("PRODUCT_BUNDLE_IDENTIFIER", "SWIFT_TREAT_WARNINGS_AS_ERRORS")
PLAIN = {
    "spec": r"^ *%s:( |$)",
    "project": r"^\t+%s = [^;]*;$",
}
QUOTED_KEY = re.compile(r"""^\s*(?:- +)?(?:"(?:[^"\\]|\\.)*"|'[^']*')\s*:""")
SETTING = re.compile(r"^\t{4}[A-Za-z0-9_]+ = (.*)$")
LIST_ITEM = re.compile(r'^\t{5}(?:"(?:[^"\\]|\\.)*"|[A-Za-z0-9_$().@/=-]+),?$')
TARGET_LIST = re.compile(
    r'^\t\t\w+ /\* Build configuration list for PBXNativeTarget "EngineTrial" \*/ = \{\n'
    r"\t\t\tisa = XCConfigurationList;\n\t\t\tbuildConfigurations = \(\n(.*?)\n\t\t\t\);", re.M | re.S)
problems = []
texts = {}


def problem(message):
    if "check_trial: " + message not in problems:
        problems.append("check_trial: " + message)


def read(root, relative):
    if relative not in texts:
        try:
            with open(os.path.join(root, relative), encoding="utf-8") as handle:
                texts[relative] = handle.read()
        except (OSError, UnicodeDecodeError) as error:
            problem("cannot read %s: %s" % (relative, error))
            texts[relative] = None
    return texts[relative]


def plain_only(root, relative, kind):
    """Refuses a line of <relative> that names one of KEYS in any form but
    the plain one for its kind, or at all when <kind> is None; and in a
    spec, a quoted key."""
    for number, line in enumerate((read(root, relative) or "").splitlines(), 1):
        if kind == "spec" and QUOTED_KEY.match(line):
            problem("%s:%d has a quoted key, which this check does not read: %s" % (relative, number, line.strip()))
        for key in KEYS:
            if key in line and (kind is None or not re.match(PLAIN[kind] % key, line)):
                problem("%s:%d sets %s in a form this check does not read: %s" % (relative, number, key, line.strip()))


def bare_settings(root, relative):
    """Refuses a line of a build-settings block of the project <relative>
    that is not a bare-word key set to a value, or an item of a list."""
    text = read(root, relative) or ""
    for match in re.finditer(r"buildSettings = \{\n(.*?)\n\t\t\t\};", text, re.S):
        first = text.count("\n", 0, match.start(1)) + 1
        in_list = False
        for offset, line in enumerate(match.group(1).split("\n")):
            setting = SETTING.match(line)
            if in_list and line == "\t\t\t\t);":
                in_list = False
            elif in_list and LIST_ITEM.match(line):
                continue
            elif not in_list and setting and setting.group(1) == "(":
                in_list = True
            elif not in_list and setting and setting.group(1).endswith(";"):
                continue
            else:
                problem("%s:%d is not a bare build setting, which this check reads: %s" % (relative, first + offset, line.strip()))


def listed(root, folder):
    """The files under <folder> that git tracks or would track, so a file
    git ignores, such as Xcode's own state under xcuserdata, is not read."""
    found = subprocess.run(
        ["git", "-C", root, "ls-files", "-z", "--cached", "--others", "--exclude-standard", "--", folder],
        stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if found.returncode != 0:
        problem("git cannot list %s: %s" % (folder, found.stderr.decode("utf-8", "replace").strip()))
        return []
    return sorted({name for name in found.stdout.decode("utf-8").split("\0") if name})


def spec_values(root, relative, key, one):
    """The values of <key> in the spec <relative>, each read as YAML reads a
    scalar: exactly one if <one>, else one or more. None after a problem."""
    text = read(root, relative)
    if text is None:
        return None
    found = [(n, line) for n, line in enumerate(text.splitlines(), 1) if re.match(r"^ *%s:( |$)" % key, line)]
    if (one and len(found) != 1) or not found:
        problem("%s sets %s on %d lines, not %s" % (relative, key, len(found), "one" if one else "one or more"))
        return None
    values = []
    for number, line in found:
        try:
            value = yaml_subset.scalar(relative, number, line.split(":", 1)[1])
        except yaml_subset.YamlError as error:
            problem(str(error))
            return None
        values.append(value if isinstance(value, str) else "")
    return values


def spec_value(root, relative, key):
    """The one value of <key> in the spec <relative>, or None after a
    problem."""
    values = spec_values(root, relative, key, True)
    return values[0] if values else None


def project_identifiers(root, relative):
    """Each bundle identifier a build-settings block of the project file
    <relative> sets, unquoted, as (its line, the identifier)."""
    text = read(root, relative)
    if text is None:
        return []
    found = []
    for match in re.finditer(r"buildSettings = \{(.*?)\n\t\t\t\};", text, re.S):
        ids = re.findall(r"^\t+PRODUCT_BUNDLE_IDENTIFIER = (.*);$", match.group(1), re.M)
        line = text.count("\n", 0, match.start()) + 1
        if len(ids) > 1:
            problem("the build settings at line %d of %s set PRODUCT_BUNDLE_IDENTIFIER %d times" % (line, relative, len(ids)))
        for value in ids[:1]:
            found.append((line, value[1:-1] if len(value) >= 2 and value[0] == value[-1] == '"' else value))
    if not found:
        problem("no build settings in %s set a bundle identifier" % relative)
    return found


def check_target_configurations(root, relative):
    """Asks each build configuration of the EngineTrial target for a bundle
    identifier and SWIFT_TREAT_WARNINGS_AS_ERRORS = YES, each set plainly."""
    text = read(root, relative) or ""
    listing = TARGET_LIST.search(text)
    ids = re.findall(r"^\t\t\t\t(\w+) /\*", listing.group(1), re.M) if listing else []
    if not ids:
        problem("cannot find the build configurations of the EngineTrial target in %s" % relative)
    for config in ids:
        found = re.search(
            r"^\t\t%s /\* ([^*]*) \*/ = \{\n\t\t\tisa = XCBuildConfiguration;\n\t\t\tbuildSettings = \{(.*?)\n\t\t\t\};"
            % config, text, re.M | re.S)
        body = found.group(2) if found else ""
        name = found.group(1) if found else config
        if not re.search(r"^\t{4}PRODUCT_BUNDLE_IDENTIFIER = [^;]+;$", body, re.M):
            problem("the %s configuration of the EngineTrial target in %s sets no bundle identifier" % (name, relative))
        if not re.search(r"^\t{4}SWIFT_TREAT_WARNINGS_AS_ERRORS = YES;$", body, re.M):
            problem("the %s configuration of the EngineTrial target in %s does not set SWIFT_TREAT_WARNINGS_AS_ERRORS = YES"
                    % (name, relative))


def identifiers(root, spec, project):
    """Every bundle identifier the spec and the project give, each checked to
    be one, as (where, identifier)."""
    found = [(spec, value) for value in spec_values(root, spec, "PRODUCT_BUNDLE_IDENTIFIER", spec != APP_SPEC) or []]
    for line, value in project_identifiers(root, project):
        found.append(("line %d of %s" % (line, project), value))
    for where, value in found:
        if not IDENTIFIER.match(value):
            problem("%s sets the bundle identifier %r, which is not one" % (where, value))
    return [(where, value) for where, value in found if IDENTIFIER.match(value)]


APP_SPEC = "App/project.yml"


def setting_words(value):
    """The words of a setting's value as a line gives it, its quotes and
    their escapes taken off."""
    value = value.strip().rstrip(",;").strip()
    if value.startswith('"') and value.endswith('"'):
        value = value[1:-1].replace('\\"', '"')
    return [word.strip('"') for word in value.split()]


def held_settings(root, relative):
    """Each FRAMEWORK_SEARCH_PATHS and OTHER_LDFLAGS of the file <relative>,
    as (line, key, words), each item of a project's list or a spec's block
    list a line of its own."""
    found, key, listed_as = [], None, None
    for number, line in enumerate((read(root, relative) or "").splitlines(), 1):
        item = re.match(r"^\s+- (.*)$", line) if listed_as == "yaml" else line if line.startswith("\t" * 5) else None
        if key and item and line.strip() != ");":
            found.append((number, key, setting_words(item.group(1) if listed_as == "yaml" else item)))
            continue
        key = None
        match = HELD.match(line)
        if match and match.group(2).strip() in ("(", ""):
            key, listed_as = match.group(1), "project" if match.group(2).strip() == "(" else "yaml"
        elif match:
            found.append((number, match.group(1), setting_words(match.group(2))))
    return found


def check_held(root, relative):
    for number, key, words in held_settings(root, relative):
        for word in words:
            if key == "FRAMEWORK_SEARCH_PATHS" and word not in SEARCH_PATHS:
                problem("%s:%d: FRAMEWORK_SEARCH_PATHS holds %s, which SEARCH_PATHS does not list"
                        % (relative, number, word))
            elif key == "OTHER_LDFLAGS" and ("framework" in word or "$(" in word or word.startswith(("-F", "-l"))):
                problem("%s:%d: OTHER_LDFLAGS holds %s, which can find or link another Python"
                        % (relative, number, word))


def project_objects(text):
    """Each object of a project file by its identifier, as the text of its
    entry: one line, or the lines of its block."""
    found, current = {}, None
    for line in text.splitlines():
        start = re.match(r"^\t\t([0-9A-F]{24}) /\*.*?\*/ = \{(.*)$", line)
        if start and start.group(2).endswith("};"):
            found[start.group(1)] = line
        elif start:
            current = start.group(1)
            found[current] = line
        elif current:
            found[current] += "\n" + line
            if line == "\t\t};":
                current = None
    return found


def framework_uses(text):
    """Where the project uses its file reference to the framework: for each
    build file of it, the target and the phase that hold it, as (target,
    isa, phase name)."""
    objects = project_objects(text)
    references = [key for key, entry in objects.items() if FRAMEWORK_REFERENCE.search(entry)]
    uses = []
    for key, entry in objects.items():
        if "isa = PBXBuildFile;" not in entry or not any("fileRef = %s " % r in entry for r in references):
            continue
        phases = [phase for phase, block in objects.items() if "files = (" in block and key in block]
        for phase in phases or [None]:
            block = objects.get(phase, "")
            targets = [re.search(r"name = (\w+);", t) for t in objects.values()
                       if "isa = PBXNativeTarget;" in t and phase and phase in t]
            isa = re.search(r"isa = (\w+);", block)
            name = re.search(r"name = \"?([^\";]+)\"?;", block)
            uses.append((targets[0].group(1) if targets and targets[0] else None,
                         isa.group(1) if isa else None, name.group(1) if name else None))
    return uses


ALLOWED_USES = {("Operand", "PBXCopyFilesBuildPhase", "Embed Frameworks"), ("SymPyEngine", "PBXFrameworksBuildPhase", None)}


def main(root):
    app_spec, app_project = APP_SPEC, "App/Operand.xcodeproj/project.pbxproj"
    trial_spec, trial_project = "Trial/project.yml", "Trial/EngineTrial.xcodeproj/project.pbxproj"
    app_files = listed(root, "App/Operand.xcodeproj")
    config_files = listed(root, "Config")
    if app_project not in app_files:
        problem("git lists no %s" % app_project)
    words = [re.compile(r"(?<![a-z0-9])%s(?![a-z0-9])" % re.escape(word)) for word in REACH]
    for relative in [app_spec, "Package.swift"] + config_files + app_files:
        kind = "spec" if relative == app_spec else "project" if relative == app_project else None
        for number, line in enumerate((read(root, relative) or "").splitlines(), 1):
            if LINKS.search(line):
                problem("%s:%d links Python itself, or searches /Library/Frameworks: %s"
                        % (relative, number, line.strip()))
            if VARIABLE_PATH.search(line):
                problem("%s:%d writes a variable in a path that names .build or an xcframework: %s"
                        % (relative, number, line.strip()))
            if FOLDER_REFERENCE.search(line):
                problem("%s:%d is a folder reference into .build: %s" % (relative, number, line.strip()))
            for allowed in ALLOWED_NAMING.get(kind, []):
                line = allowed.sub("", line)
            for word, pattern in zip(REACH, words):
                if pattern.search(line.lower()):
                    problem("%s:%d names %s: %s" % (relative, number, word, line.strip()))
    for relative in [app_spec, app_project] + config_files:
        check_held(root, relative)
    for entry in subprocess.run(["git", "-C", root, "ls-files", "-s"], stdout=subprocess.PIPE,
                                universal_newlines=True).stdout.splitlines():
        mode, _, rest = entry.partition(" ")
        path = rest.split("\t", 1)[-1]
        if mode == "120000" and os.path.islink(os.path.join(root, path)):
            target = os.readlink(os.path.join(root, path))
            if ".build" in target.split("/"):
                problem("%s is a symbolic link into .build: %s" % (path, target))
    references = len(FRAMEWORK_REFERENCE.findall(read(root, app_project) or ""))
    if references != 1:
        problem("%s holds %d file references to Python.xcframework, and is to hold one, to %s"
                % (app_project, references, APP_FRAMEWORK))
    uses = framework_uses(read(root, app_project) or "")
    for use in uses:
        if use not in ALLOWED_USES:
            problem("%s uses Python.xcframework in %s's %s, and may only embed it in the app or link it in SymPyEngine"
                    % (app_project, use[0], use[2] or use[1]))
    if ("Operand", "PBXCopyFilesBuildPhase", "Embed Frameworks") not in uses:
        problem("%s does not embed Python.xcframework in the app" % app_project)

    for relative in (app_spec, trial_spec):
        plain_only(root, relative, "spec")
    for relative in (app_project, trial_project):
        plain_only(root, relative, "project")
        bare_settings(root, relative)
    for relative in config_files:
        plain_only(root, relative, None)

    app = identifiers(root, app_spec, app_project)
    trial = identifiers(root, trial_spec, trial_project)
    for where, value in trial:
        for app_where, app_value in app:
            if value.lower() == app_value.lower():
                problem("%s gives the trial %s, the app's bundle identifier in %s" % (where, value, app_where))

    if spec_value(root, trial_spec, "SWIFT_TREAT_WARNINGS_AS_ERRORS") not in (None, "YES"):
        problem("%s does not set SWIFT_TREAT_WARNINGS_AS_ERRORS to YES" % trial_spec)
    check_target_configurations(root, trial_project)

    makefile = read(root, "Makefile")
    rules = re.findall(r"^build-trial:(.*)$", makefile or "", re.M)
    if len(rules) != 1 or "engine-bootstrap" not in rules[0].split():
        problem("the Makefile's build-trial: line does not name engine-bootstrap among its prerequisites")

    for line in problems:
        print(line, file=sys.stderr)
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main(os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")))
