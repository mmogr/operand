"""Writes .github/workflows/ci.yml and .github/actions/toolchain/action.yml.

Both are generated from the legs of `make ci`, as make itself resolves them,
and from JOBS, which says the job each leg runs in. `make workflow` writes
them, and scripts/check_workflows.py fails when either differs byte for byte
from what this writes, so a step, a key, a job or a name added to them by
hand fails `make lint`. A leg with no entry in JOBS cannot be rendered.
"""

import os
import re
import subprocess
import sys
import tempfile

CHECKOUT = "actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1"
IMAGE = "xcode-27"
# CI Success builds nothing, so it is not on an image that queues behind builds.
VERDICT_IMAGE = "ubuntu-24.04"
AGGREGATE = ("ci-success", "CI Success", 10)
CI_PATH = os.path.join(".github", "workflows", "ci.yml")
ACTION_PATH = os.path.join(".github", "actions", "toolchain", "action.yml")

# Each leg's job: its id, its name, its timeout in minutes, and its steps
# after the checkout and the toolchain action, as (name, command). That of Test
# UI Graph is what two tries of its tests need when the first stalls
# (scripts/test_engine.sh), by the longest it took in 72 runs that passed: 34
# minutes, rounded up. The three parts of the other tests of touch keep the 45
# minutes that the one job of all of them had. By the logs of 23 runs of that
# job, a part is reckoned at 17 or 18 minutes, 9 of them before its first test,
# and each time the simulator cannot end the app at 10 more, so a part that
# meets that twice at about 38, and at 43 on the slowest machine seen. Test UI
# Ordinary iPhone has the same 45: its eight tests took 115 s on a Mac, where
# those of a part took 98 to 185 s, so it is reckoned at 17 to 21 minutes, and
# one of the eight opens a menu of the system's.
JOBS = {
    "fmt-check": ("format", "Format", 15, [("Check formatting", "make fmt-check")]),
    "lint": ("lint", "Lint", 20, [("Lint Swift, scripts and workflows", "make lint")]),
    "enforce": ("enforce", "Enforce", 10, [("Check the rules the source is held to", "make enforce")]),
    "build": ("build", "Build", 20, [("Build the package with warnings as errors", "make build")]),
    "build-app": ("build-app", "Build App", 30, [("Build the app for the iOS Simulator", "make build-app")]),
    "build-trial": ("build-trial", "Build Trial", 30, [("Build the engine trial for the iOS Simulator", "make build-trial")]),
    "test": ("test", "Test", 20, [("Run the tests", "make test")]),
    "test-bridge": ("test-bridge", "Test Bridge", 20, [("Run the bridge tests on the pinned interpreter", "make test-bridge")]),
    "test-solve": ("test-solve", "Test Solve", 20, [("Hold how often solve refuses and answers wrongly", "make test-solve")]),
    "test-engine": ("test-engine", "Test Engine", 30, [("Run the engine contract on SymPy, in the app", "make test-engine")]),
    "test-ui-1": ("test-ui-1", "Test UI 1", 45, [("Run the tests of touch in the app but those of the graph, part 1 of 3", "make test-ui-1")]),
    "test-ui-2": ("test-ui-2", "Test UI 2", 45, [("Run the tests of touch in the app but those of the graph, part 2 of 3", "make test-ui-2")]),
    "test-ui-3": ("test-ui-3", "Test UI 3", 45, [("Run the tests of touch in the app but those of the graph, part 3 of 3", "make test-ui-3")]),
    "test-ui-graph": ("test-ui-graph", "Test UI Graph", 35, [("Run the tests of touch of the graph in the app", "make test-ui-graph")]),
    "test-ui-ordinary": ("test-ui-ordinary", "Test UI Ordinary iPhone", 45, [("Run some tests of touch in the app in an iPhone that does not fold", "make test-ui-ordinary")]),
    "unused": ("unused", "Unused Code", 20, [("Look for code nothing uses", "make unused")]),
    "selftest-1": ("selftest-1", "Self-test 1", 30, [("Plant a violation for each check, part 1 of 3", "make selftest-1")]),
    "selftest-2": ("selftest-2", "Self-test 2", 30, [("Plant a violation for each check, part 2 of 3", "make selftest-2")]),
    "selftest-3": ("selftest-3", "Self-test 3", 30, [("Plant a violation for each check, part 3 of 3", "make selftest-3")]),
}

ACTION_STEPS = [
    ("Select the Xcode named in .xcode-version", "scripts/select_xcode.sh"),
    ("Install the tools tools.lock pins", "make bootstrap"),
    ("Check the Xcode and the tools", "make toolchain"),
]


class RenderError(Exception):
    pass


def legs(root):
    """The prerequisites of `ci`, whether `ci` has a recipe, and whether it is
    phony, from make's own database of the Makefile as `make ci` reads it.
    MAKECMDGOALS is ci, so a leg added only for that goal is seen. The goal
    asked for is given an empty recipe by a second makefile, written in a
    temporary folder, so a rule that matches any goal, or `.DEFAULT`, runs
    nothing for it. A rule that matches the second makefile's own path, or
    one that names the made-up goal and gives it prerequisites, can still run
    a recipe while the database is read."""
    env = {k: v for k, v in os.environ.items() if k not in ("MAKEFLAGS", "MFLAGS", "MAKELEVEL", "MAKEFILES")}
    goal = ".render-workflow-reads-the-database"
    with tempfile.TemporaryDirectory() as scratch:
        goal_file = os.path.join(scratch, "goal.mk")
        with open(goal_file, "w", encoding="utf-8") as handle:
            handle.write("%s: ;\n" % goal)
        found = subprocess.run(
            ["make", "-C", root, "-pq", "-r", "-R", "-f", "Makefile", "-f", goal_file, "MAKECMDGOALS=ci", goal],
            stdout=subprocess.PIPE, stderr=subprocess.PIPE, universal_newlines=True, env=env)
    lines, files, entry, recipe, phony = [], False, False, False, False
    for line in found.stdout.splitlines():
        if line.startswith("# Files"):
            files = True
        elif files and re.match(r"^ci:( |$)", line):
            lines.append(line)
            entry = True
        elif entry and not line:
            entry = False
        elif entry and (line.startswith("\t") or line.startswith("#  commands to execute")):
            recipe = True
        elif entry and line.startswith("#  Phony target"):
            phony = True
    if len(lines) != 1:
        raise RenderError("make resolves %d ci targets, not one: %s" % (len(lines), found.stderr.strip()))
    return lines[0][3:].split(), recipe, phony


def problems(prerequisites):
    """What stops the legs being rendered as they stand."""
    found = []
    if not prerequisites or prerequisites[0] != "toolchain":
        found.append("make toolchain is not the first leg of ci:")
    missing = [leg for leg in prerequisites if leg != "toolchain" and leg not in JOBS]
    if missing:
        found.append("no job in scripts/render_workflow.py for the legs %s" % missing)
    return found


def render_ci(prerequisites):
    """ci.yml for the legs JOBS describes, in the order make gives them."""
    out = [
        "# Written by `make workflow` from scripts/render_workflow.py; `make lint`",
        "# fails when this file differs from what that writes.",
        "# A job for each leg of `make ci` after `make toolchain`, so a failure names",
        "# its leg, each first selecting the pinned Xcode, installing the pinned",
        "# tools and running `make toolchain`; and CI Success, which fails unless",
        "# every other job succeeded or was skipped. It builds nothing, and runs",
        "# where no build is queued.",
        "name: CI",
        "",
        "on:",
        "  push:",
        "    branches: [main]",
        "  # No branch filter, so a pull request based on another pull request's",
        "  # branch runs too.",
        "  pull_request:",
        "",
        "concurrency:",
        "  # Main is one group, and nothing in it is cancelled once it has started.",
        "  # GitHub keeps one run of a group waiting behind the one that runs, the",
        "  # newest: a merge takes the place of a run on main that has not started,",
        "  # so merges close together do not fill the queue ahead of the pull",
        "  # requests behind them. On a pull request a newer push cancels the run it",
        "  # supersedes, which tests a commit that will not be merged. The",
        "  # workflow's name keeps another workflow's runs out of the group.",
        "  group: ${{ github.workflow }}-${{ github.ref }}",
        "  cancel-in-progress: ${{ github.ref != 'refs/heads/main' }}",
        "",
        "permissions:",
        "  contents: read",
        "",
        "jobs:",
    ]

    def head(job_id, name, timeout, image=IMAGE):
        return [
            "  %s:" % job_id,
            "    name: %s" % name,
            "    runs-on: %s" % image,
            "    timeout-minutes: %d" % timeout,
            "    steps:",
            "      - uses: %s" % CHECKOUT,
            "        with:",
            "          persist-credentials: false",
        ]

    ids = []
    for leg in [leg for leg in prerequisites if leg in JOBS]:
        job_id, name, timeout, steps = JOBS[leg]
        ids.append(job_id)
        out += head(job_id, name, timeout) + ["      - uses: ./.github/actions/toolchain"]
        for step_name, command in steps:
            out += ["      - name: %s" % step_name, "        run: %s" % command]
    job_id, name, timeout = AGGREGATE
    out += [
        "  # Without `if: always()` this job is skipped when a job it needs fails, and",
        "  # a skipped job counts as passing where it is a required check.",
    ]
    lines = head(job_id, name, timeout, VERDICT_IMAGE)
    lines[1:2] = ["    name: %s" % name, "    if: always()", "    needs:"] + ["      - %s" % i for i in ids]
    out += lines
    out += [
        "      - name: Every other job succeeded or was skipped",
        "        env:",
        "          NEEDS: ${{ toJSON(needs) }}",
        "        run: scripts/ci_verdict.sh",
    ]
    return "\n".join(out) + "\n"


def render_action():
    out = [
        "# Written by `make workflow` from scripts/render_workflow.py; `make lint`",
        "# fails when this file differs from what that writes.",
        "name: Toolchain",
        "description: Selects the Xcode named in .xcode-version, installs the pinned tools, then runs make toolchain.",
        "runs:",
        "  using: composite",
        "  steps:",
    ]
    for name, command in ACTION_STEPS:
        out += ["    - name: %s" % name, "      shell: bash", "      run: %s" % command]
    return "\n".join(out) + "\n"


def rendered(root):
    """Each generated file's path under <root> and its content, and what stops
    the legs being rendered as they stand."""
    prerequisites, recipe, phony = legs(root)
    found = problems(prerequisites) + (["ci has a recipe, which no job runs"] if recipe else [])
    if not phony:
        found.append("ci is not phony, so make would look for an implicit rule for it, which no job runs")
    return {CI_PATH: render_ci(prerequisites), ACTION_PATH: render_action()}, found


if __name__ == "__main__":
    root = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
    try:
        files, found = rendered(root)
    except RenderError as error:
        sys.exit("render_workflow: %s" % error)
    if found:
        sys.exit("render_workflow: %s" % "; ".join(found))
    for path, content in files.items():
        with open(os.path.join(root, path), "w", encoding="utf-8") as handle:
            handle.write(content)
