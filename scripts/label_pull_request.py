"""For a pull request that nobody can find by the part of the app it changes.

Run by .github/workflows/label-pull-request.yml. Each path the pull request
touches, the old name of a renamed file included, gives the components of the
first row of PATHS it starts with, and those labels are added, unless it is
given --check, as it is for a pull request from a fork or from Dependabot,
or the run's token cannot add them. Then it fails unless the pull request
carries a component label, from its paths or put on by hand, naming the
labels its paths call for. Labels are only added: one its paths no longer give stays.

The paths come from GitHub's list of the files a pull request changes, which
stops at 3000, one JSON line each, split only at a line feed: a name may hold
another line separator. A name is only compared with the table, and only a
label the issue form lists is added.
"""

import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import labels  # noqa: E402

# A folder ends in `/`; anything else is a whole path. A new top-level folder
# or module adds its row, which scripts/labels_selftest.sh asks for.
PATHS = [
    ("Sources/ExpressionCore/", "core"),
    ("Sources/MathLayout/", "core"),
    ("Sources/Operations/", "core"),
    ("Sources/EngineInterface/", "engine"),
    ("Sources/EngineHost/", "engine"),
    ("SymPyEngine/", "engine"),
    ("Sources/Worksheet/", "core"),
    ("Sources/WorksheetStore/", "app"),
    ("Sources/Intervals/", "app"),
    ("Sources/Plotting/", "core"),
    ("Sources/Keypad/", "ui"),
    ("Sources/Editor/", "ui"),
    ("Sources/Graph/", "ui"),
    ("Sources/AppUI/", "ui"),
    ("App/", "app"),
    ("Config/", "app"),
    ("Trial/", "engine"),
    ("bridge/", "engine"),
    ("solving/", "tests"),
    ("Tests/", "tests"),
    ("fixtures/", "tests"),
    ("docs/", "docs"),
    ("CHANGELOG.md", "docs"),
    ("CONTRIBUTING.md", "docs"),
    ("LICENSE", "docs"),
    ("README.md", "docs"),
    (".github/", "ci"),
    ("Makefile", "ci"),
    (".release-please-manifest.json", "ci"),
    ("release-please-config.json", "ci"),
    ("scripts/", "scripts"),
    (".periphery.yml", "scripts"),
    (".swift-format", "scripts"),
    (".swiftlint.yml", "scripts"),
    (".gitignore", "scripts"),
    (".xcode-version", "deps"),
    ("Package.swift", "deps"),
    ("Package.resolved", "deps"),
    ("python.lock", "deps"),
    ("tools.lock", "deps"),
]


def component(path):
    for start, label in PATHS:
        if path == start or (start.endswith("/") and path.startswith(start)):
            return label
    return None


def main():
    number = labels.event()["pull_request"]["number"]
    components = set(labels.options("component"))
    listed = labels.gh("pulls/%d/files?per_page=100" % number, "--paginate",
                       "--jq", ".[]|[.filename,.previous_filename]|@json")
    paths = {path for line in listed.split("\n") if line for path in json.loads(line) if path}
    wanted = {component(path) for path in paths} & components
    if sys.argv[1:] != ["--check"]:
        labels.add(number, wanted, may_fail=True)
    if not labels.carried(number) & components:
        sys.exit("label_pull_request: #%d carries no component label; a maintainer adds %s" % (
            number, ", ".join(sorted(wanted)) if wanted else
            "one of %s, since no path it touches has a row in scripts/label_pull_request.py" % ", ".join(sorted(components))))


if __name__ == "__main__":
    main()
