"""What the two labelling scripts share: the labels there are, and how they
are read and added.

The components and the kinds are the options of the two dropdowns in
.github/ISSUE_TEMPLATE/issue.yml, so the form is the one list of them. Every
label added is one of those or TRIAGE. Text from an issue or a pull request is
compared with them and never sent as a label.

The event is read from the file GITHUB_EVENT_PATH names, which the runner
writes, so no text of an issue or a pull request is in a command line.
`gh` is the runner's own, with the job's token in GH_TOKEN.
"""

import json
import os
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import yaml_subset  # noqa: E402

TRIAGE = "needs-triage"
FORM = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".github", "ISSUE_TEMPLATE", "issue.yml")


def options(dropdown):
    """The options of the form's dropdown whose id is <dropdown>."""
    for field in yaml_subset.load(FORM)["body"]:
        if field.get("id") == dropdown and field["attributes"].get("options"):
            return field["attributes"]["options"]
    sys.exit("labels: .github/ISSUE_TEMPLATE/issue.yml has no dropdown %s with options" % dropdown)


def event():
    with open(os.environ["GITHUB_EVENT_PATH"], encoding="utf-8") as handle:
        return json.load(handle)


def gh(*arguments, body=None, may_fail=False):
    """The output of `gh api`, for a path under this repository; None where
    the call fails and <may_fail> is set."""
    path, rest = arguments[0], list(arguments[1:])
    command = ["gh", "api", "repos/%s/%s" % (os.environ["GITHUB_REPOSITORY"], path)] + rest
    if body is not None:
        command += ["--input", "-"]
    run = subprocess.run(command, input=None if body is None else json.dumps(body),
                         stdout=subprocess.PIPE, universal_newlines=True)
    if run.returncode != 0 and may_fail:
        return None
    if run.returncode != 0:
        sys.exit("labels: gh api %s failed" % path)
    return run.stdout


def carried(number):
    """The labels the issue or pull request <number> carries."""
    return set(gh("issues/%d/labels" % number, "--paginate", "--jq", ".[].name").split("\n")) - {""}


def add(number, wanted, may_fail=False):
    """Adds the labels of <wanted> that <number> does not carry. Where the
    token cannot add them and <may_fail> is set, says so and returns False."""
    missing = sorted(set(wanted) - carried(number))
    if missing and gh("issues/%d/labels" % number, "--method", "POST", "--silent",
                      body={"labels": missing}, may_fail=may_fail) is None:
        print("labels: #%d: this run's token cannot add %s" % (number, ", ".join(missing)))
        return False
    print("labels: #%d: added %s" % (number, ", ".join(missing) or "nothing"))
    return True


def remove(number, label):
    """Takes <label> off <number>, if it carries it."""
    if label in carried(number):
        gh("issues/%d/labels/%s" % (number, label), "--method", "DELETE", "--silent")
        print("labels: #%d: removed %s" % (number, label))
