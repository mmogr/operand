#!/bin/sh
# For a labelling script that adds a label the form does not list, misses one
# an issue or a path gives, or passes a pull request with no component. Runs
# scripts/label_issue.py and scripts/label_pull_request.py on made-up events,
# with a stand-in `gh` first on PATH that keeps the labels in a file and
# answers as GitHub's API does. Nothing is asked of GitHub.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
exec xcrun python3 -I - "$root" <<'PY'
import json, os, subprocess, sys, tempfile

root = sys.argv[1]
sys.path.insert(0, os.path.join(root, "scripts"))
import label_pull_request
import labels
import tree

GH = '''#!%s -I
import json, os, sys
state, arguments = os.environ["STATE"], sys.argv[1:]
held = json.load(open(state))
path = arguments[1]
if arguments[0] != "api" or not path.startswith("repos/planted/planted/"):
    sys.exit("unexpected: %%s" %% arguments)
if "/files" in path:
    for pair in held["files"]:
        print(json.dumps(pair, ensure_ascii=False))
elif "POST" in arguments and held["readonly"]:
    sys.exit("Resource not accessible by integration (HTTP 403)")
elif "POST" in arguments:
    held["labels"] += json.load(sys.stdin)["labels"]
elif "DELETE" in arguments:
    held["labels"].remove(path.split("/")[-1])
else:
    print("\\n".join(held["labels"]))
json.dump(held, open(state, "w"))
sys.exit(held["status"])
''' % sys.executable

failed = False


def run(script, event, held, files=(), status=0, readonly=False, arguments=()):
    with tempfile.TemporaryDirectory() as scratch:
        for name, text in (("gh", GH), ("event", json.dumps(event)),
                           ("state", json.dumps({"labels": held, "files": files, "status": status, "readonly": readonly}))):
            with open(os.path.join(scratch, name), "w") as handle:
                handle.write(text)
        os.chmod(os.path.join(scratch, "gh"), 0o755)
        env = dict(os.environ, PATH=scratch + ":" + os.environ["PATH"], STATE=os.path.join(scratch, "state"),
                   GITHUB_EVENT_PATH=os.path.join(scratch, "event"), GITHUB_REPOSITORY="planted/planted")
        done = subprocess.run([sys.executable, "-I", os.path.join(root, "scripts", script)] + list(arguments), env=env,
                              stdout=subprocess.PIPE, stderr=subprocess.STDOUT, universal_newlines=True)
        with open(os.path.join(scratch, "state")) as handle:
            return done.returncode, sorted(json.load(handle)["labels"]), done.stdout


def expect(what, got, status, wanted, said=""):
    global failed
    code, carried, output = got
    if (code != 0) == (status != 0) and carried == sorted(wanted) and said in output:
        print("labels: %s" % what)
    else:
        print("labels_selftest: %s: exit %d with %s, not %s:\n%s" % (what, code, carried, sorted(wanted), output), file=sys.stderr)
        failed = True


def issue(what, body, held, wanted, status=0, readonly=False):
    called = 0 if readonly else status
    expect(what, run("label_issue.py", {"issue": {"number": 7, "body": body}}, held, status=called, readonly=readonly),
           status, wanted)


def pull(what, files, held, wanted, status=0, readonly=False, said="", arguments=()):
    event = {"pull_request": {"number": 7, "title": "docs"}}
    expect(what, run("label_pull_request.py", event, held, [[name, None] if isinstance(name, str) else name for name in files],
               readonly=readonly, arguments=arguments), status, wanted, said)


FORM = "### Component\n\n%s\n\n### Kind\n\n%s\n\n### What the app does today\n\nplanted\n"
issue("an issue gets the component and the kind its form names", FORM % ("core", "bug"), [], ["core", "bug"])
issue("every component chosen, from a body with carriage returns", (FORM % ("core, ui", "feature")).replace("\n", "\r\n"), [],
      ["core", "ui", "feature"])
issue("no component gets needs-triage", FORM % ("_No response_", "bug"), [], ["bug", "needs-triage"])
issue("an issue with no body gets needs-triage", None, [], ["needs-triage"])
issue("text that is no option gives no label", FORM % ("core, planted, needs-device, `$(id)`", "wontfix"), [], ["core"])
issue("a component named elsewhere in the body gives none", "core\n\n### What\n\nbug, ui\n", [], ["needs-triage"])
issue("a second Component heading is not read", FORM % ("core", "bug") + "\n### Component\n\nui\n", [], ["core", "bug"])
issue("needs-triage comes off once a component is named", FORM % ("core", "bug"), ["bug", "needs-triage"], ["core", "bug"])
issue("a component put on by hand stands for the form's", "planted", ["ui", "needs-triage"], ["ui"])
issue("a label put on by hand stays", FORM % ("core", "bug"), ["needs-device"], ["core", "bug", "needs-device"])
issue("a call to GitHub that fails fails the job", FORM % ("core", "bug"), [], [], status=1)
issue("labels the token cannot add fail the job", FORM % ("core", "bug"), [], [], status=1, readonly=True)

pull("a pull request gets the component of each path", ["Sources/ExpressionCore/A.swift", "Makefile", "scripts/a.sh"], [],
     ["core", "ci", "scripts"])
pull("a path holding a line separator", ["docs/a\u2028b\u0085c.md"], [], ["docs"])
pull("a renamed file's old path counts", [["docs/a.md", "Tests/a.md"]], [], ["docs", "tests"])
pull("a path with no row, and none put on by hand, fails", ["planted/a", "README.md.planted", "planted/docs/a"], [], [], status=1)
pull("a read-only token adds nothing and names the labels to add", ["Sources/ExpressionCore/A.swift", "Makefile"], [], [],
     status=1, readonly=True, said="a maintainer adds ci, core")
pull("a read-only token passes a pull request that carries a component", ["Package.swift"], ["deps"], ["deps"],
     readonly=True)
pull("--check adds nothing, with a token that could, and names the labels to add", ["docs/a.md"], [], [],
     status=1, said="a maintainer adds docs", arguments=["--check"])
pull("--check passes a pull request that carries a component", [".github/workflows/ci.yml"], ["ci", "deps"],
     ["ci", "deps"], arguments=["--check"])
pull("a component put on by hand passes", ["planted/a"], ["ui"], ["ui"])
pull("a kind is not a component", ["planted/a"], ["bug"], ["bug"], status=1)
pull("a label its paths do not give stays", ["docs/a.md"], ["ui", "feature"], ["docs", "ui", "feature"])

components = set(labels.options("component"))
for start, label in label_pull_request.PATHS:
    if label not in components:
        print("labels_selftest: PATHS gives %s the label %s, which the form does not list" % (start, label), file=sys.stderr)
        failed = True
bare = [path for path in tree.files(root, "labels_selftest") if label_pull_request.component(path) is None]
if bare:
    print("labels_selftest: no row of PATHS in scripts/label_pull_request.py for: %s" % ", ".join(bare), file=sys.stderr)
    failed = True
else:
    print("labels: every file of the tree has a component")
sys.exit(1 if failed else 0)
PY
