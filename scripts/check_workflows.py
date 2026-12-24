"""For a workflow that breaks the rules CONTRIBUTING.md gives for CI.

Each rule exists for a failure:

- Top-level permissions other than `contents: read` give every job a token
  that can write.
- A `runs-on` that is not a named image, from CI_IMAGES for the legs in ci.yml
  and from IMAGES for CI Success and any other workflow, such as a `-latest`
  label, moves to another image without a change here.
- A job with no `timeout-minutes` can hold a runner for six hours.
- A `uses:` outside the repository that is not a 40-character commit SHA
  runs whatever its tag points at today.
- A workflow that runs on a push or a pull request without the concurrency
  group cancels a run on main that has started, or lets superseded runs
  pile up: on a pull request, or on main, where a group for each commit
  kept every merge's run waiting ahead of the pull requests'. The group
  carries the workflow's name, so two workflows never cancel each other.
- A pull_request trigger with a branch or path filter skips a pull request
  in a stack.
- `continue-on-error` on a job or a step lets it fail while CI passes.
- A job named `CI Success` outside ci.yml's verdict job, or a job whose name
  is an expression, could stand in for the required check. Triggers and
  `runs-on` are read whether written as a word, a list or a mapping, so no
  way of writing them skips a rule.

scripts/workflow_trust.py adds the rules that keep a pull request's code and
text away from a token that can write.

ci.yml and the toolchain action must be byte for byte what
scripts/render_workflow.py writes from the legs make resolves for `ci`, so no
step, key, job or name can be added to them by hand. The rules below hold
the rendering itself, so an edit to the renderer that breaks one fails too.
In ci.yml, which runs the legs of `make ci`:

- `make toolchain` must be the first leg of `ci:`, every job must check out
  the commit first, and every job but CI Success, which builds nothing, must
  then run the toolchain action, so no job builds with another Xcode or tool. The action must select the Xcode, run
  `make bootstrap` and then `make toolchain`,
  and its `run:` blocks must pass shellcheck, which actionlint does not run
  on an action.
- Every other leg of `ci:` must have exactly one job that runs it, and a job
  must run one leg, so a leg cannot be left out of CI. A `run:` that runs
  make must be `make <target>` and nothing
  else, so no shell around it can swallow its failure.
- A job-level `if:` on a leg can skip it, which CI Success counts as a pass.
- CI Success must run with `if: always()`, need every other job, and give
  scripts/ci_verdict.sh the needs context; without `if: always()` it is
  skipped when a job fails, and a skipped required check passes.
- ci.yml, its jobs and steps, and the toolchain action carry only the keys
  listed here, and ci.yml runs on exactly ON. A key outside them could skip
  a step (`if:`), set the environment of a step (`env:`), test another
  commit (`with: ref:`), or run on fewer events.

The files are read with yaml_subset, which refuses a line it cannot read.
"""

import glob
import os
import re
import subprocess
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import render_workflow  # noqa: E402
import workflow_trust  # noqa: E402
import yaml_subset  # noqa: E402

# ci.yml's legs build, on the image ADR 0007 names. CI Success and every other
# workflow build nothing, and run on ubuntu-24.04, whose runners do not queue
# behind the builds.
CI_IMAGES = {"xcode-27"}
IMAGES = {"ubuntu-24.04"}
SHA_PIN = re.compile(r"^[A-Za-z0-9_.-]+/[A-Za-z0-9_./-]+@[0-9a-f]{40}$")
CHECKOUT = re.compile(r"^actions/checkout@[0-9a-f]{40}$")
TOOLCHAIN_ACTION = "./.github/actions/toolchain"
CONCURRENCY = {
    "group": "${{ github.workflow }}-${{ github.ref }}",
    "cancel-in-progress": "${{ github.ref != 'refs/heads/main' }}",
}
AGGREGATE = "ci-success"
ON = {"push": {"branches": ["main"]}, "pull_request": None}
WORKFLOW_KEYS = {"name", "on", "concurrency", "permissions", "jobs"}
JOB_KEYS = {"name", "runs-on", "timeout-minutes", "steps"}
AGGREGATE_KEYS = JOB_KEYS | {"if", "needs"}
CHECKOUT_WITH = {"persist-credentials": "false"}
RUN_STEP_KEYS = {"name", "run"}
VERDICT_KEYS = {"name", "env", "run"}
ACTION_KEYS = {"name", "description", "runs"}
ACTION_STEP_KEYS = {"name", "shell", "run"}
FILTERS = {"branches", "branches-ignore", "paths", "paths-ignore"}

problems = []


def problem(path, message):
    problems.append("check_workflows: %s: %s" % (path, message))


def mapping(value):
    return value if isinstance(value, dict) else {}


def steps_of(container):
    steps = container.get("steps")
    return steps if isinstance(steps, list) else []


def check_uses(path, where, uses):
    if isinstance(uses, str) and not uses.startswith("./") and not SHA_PIN.match(uses):
        problem(path, "%s uses %s, which is not pinned to a 40-character commit SHA" % (where, uses))


def triggers_of(path, value):
    if isinstance(value, str):
        return {value: None}
    if isinstance(value, list) and all(isinstance(item, str) for item in value):
        return {item: None for item in value}
    if isinstance(value, dict):
        return value
    problem(path, "cannot read the triggers %r" % (value,))
    return {}


def check_workflow(path, workflow, is_ci):
    if workflow.get("permissions") != {"contents": "read"}:
        problem(path, "top-level permissions must be exactly contents: read")
    triggers = triggers_of(path, workflow.get("on"))
    if "pull_request" in triggers and FILTERS & set(mapping(triggers["pull_request"])):
        problem(path, "the pull_request trigger has a filter, so a pull request in a stack can be skipped")
    if ("push" in triggers or "pull_request" in triggers) and workflow.get("concurrency") != CONCURRENCY:
        problem(path, "concurrency must be %s" % CONCURRENCY)
    jobs = workflow.get("jobs")
    if not isinstance(jobs, dict) or not jobs:
        problem(path, "no jobs")
        return
    for found in workflow_trust.problems(triggers, jobs):
        problem(path, found)
    for job_id, job in jobs.items():
        if not isinstance(job, dict):
            problem(path, "job %s is not a mapping" % job_id)
            continue
        runs_on = job.get("runs-on")
        images = CI_IMAGES if is_ci and job_id != AGGREGATE else IMAGES
        if not (isinstance(runs_on, str) and runs_on in images):
            problem(path, "job %s runs-on %r, which is not one of the named images %s" % (job_id, runs_on, sorted(images)))
        name = job.get("name", job_id)
        if not isinstance(name, str) or "${{" in name:
            problem(path, "job %s has a name that is not plain text: %r" % (job_id, name))
        elif " ".join(name.split()).casefold() == "ci success" and not (is_ci and job_id == AGGREGATE):
            problem(path, "job %s is named %r, the name of the required check" % (job_id, name))
        timeout = job.get("timeout-minutes")
        if not (isinstance(timeout, str) and timeout.isdigit() and int(timeout) > 0):
            problem(path, "job %s has no timeout-minutes" % job_id)
        if "continue-on-error" in job:
            problem(path, "job %s has continue-on-error" % job_id)
        check_uses(path, "job %s" % job_id, job.get("uses"))
        for number, step in enumerate(steps_of(job), 1):
            step = mapping(step)
            if "continue-on-error" in step:
                problem(path, "step %d of job %s has continue-on-error" % (number, job_id))
            check_uses(path, "step %d of job %s" % (number, job_id), step.get("uses"))


def ci_legs(root):
    try:
        return render_workflow.legs(root)[0]
    except render_workflow.RenderError as error:
        problem("Makefile", str(error))
        return []


def make_targets(path, job_id, job):
    targets = []
    for number, step in enumerate(steps_of(job), 1):
        run = mapping(step).get("run")
        if not isinstance(run, str) or not re.search(r"\bmake\b", run):
            continue
        match = re.match(r"^make ([A-Za-z0-9_-]+)$", run.strip())
        if match:
            targets.append(match.group(1))
        else:
            problem(path, "step %d of job %s runs %r, not make <target> alone" % (number, job_id, run.strip()))
    return targets


def check_keys(path, where, value, allowed):
    extra = sorted(set(mapping(value)) - allowed)
    if extra:
        problem(path, "%s carries %s, outside the keys the check allows: %s" % (where, extra, sorted(allowed)))


def check_ci(root, path, workflow):
    check_keys(path, "the workflow", workflow, WORKFLOW_KEYS)
    if workflow.get("on") != ON:
        problem(path, "the workflow runs on %s, not exactly %s" % (workflow.get("on"), ON))
    legs = ci_legs(root)
    if not legs or legs[0] != "toolchain":
        problem("Makefile", "make toolchain is not the first leg of ci:")
    legs = [leg for leg in legs if leg != "toolchain"]
    jobs = mapping(workflow.get("jobs"))
    runners = {}
    for job_id, job in jobs.items():
        job = mapping(job)
        steps = steps_of(job)
        first = mapping(steps[0]).get("uses") if steps else None
        second = mapping(steps[1]).get("uses") if len(steps) > 1 else None
        if not (isinstance(first, str) and CHECKOUT.match(first)):
            problem(path, "job %s does not check out the commit as its first step" % job_id)
        if job_id != AGGREGATE and second != TOOLCHAIN_ACTION:
            problem(path, "job %s does not run %s as its second step" % (job_id, TOOLCHAIN_ACTION))
        check_keys(path, "job %s" % job_id, job, AGGREGATE_KEYS if job_id == AGGREGATE else JOB_KEYS)
        for number, step in enumerate(steps, 1):
            where = "step %d of job %s" % (number, job_id)
            if number == 1:
                check_keys(path, where, step, {"uses", "with"})
                if mapping(step).get("with") != CHECKOUT_WITH:
                    problem(path, "%s checks out with %s, not %s" % (where, mapping(step).get("with"), CHECKOUT_WITH))
            elif job_id == AGGREGATE:
                check_keys(path, where, step, VERDICT_KEYS)
            elif number == 2:
                check_keys(path, where, step, {"uses"})
            else:
                check_keys(path, where, step, RUN_STEP_KEYS)
        if job_id == AGGREGATE:
            continue
        if "if" in job:
            problem(path, "job %s has a job-level if:, which can skip a leg" % job_id)
        targets = make_targets(path, job_id, job)
        if len(targets) != 1:
            problem(path, "job %s runs %d legs of make ci, not one: %s" % (job_id, len(targets), targets))
        for target in targets:
            runners.setdefault(target, []).append(job_id)
    for leg in legs:
        if len(runners.get(leg, [])) != 1:
            problem(path, "make %s, a leg of ci:, is run by %d jobs, not one" % (leg, len(runners.get(leg, []))))
    for target in runners:
        if target not in legs:
            problem(path, "make %s is run by a job but is not a leg of ci:" % target)
    aggregate = jobs.get(AGGREGATE)
    if not isinstance(aggregate, dict):
        problem(path, "no job %s" % AGGREGATE)
        return
    if aggregate.get("if") != "always()":
        problem(path, "%s has no if: always(), so a failed job skips it" % AGGREGATE)
    needs = aggregate.get("needs")
    needs = [needs] if isinstance(needs, str) else needs if isinstance(needs, list) else []
    for job_id in jobs:
        if job_id != AGGREGATE and job_id not in needs:
            problem(path, "%s does not need %s" % (AGGREGATE, job_id))
    verdicts = [
        s for s in steps_of(aggregate)
        if mapping(s).get("run") == "scripts/ci_verdict.sh"
        and mapping(mapping(s).get("env")).get("NEEDS") == "${{ toJSON(needs) }}"
    ]
    if not verdicts:
        problem(path, "%s does not run scripts/ci_verdict.sh with NEEDS set to the needs context" % AGGREGATE)


def check_action(root, path, action):
    check_keys(path, "the action", action, ACTION_KEYS)
    runs = mapping(action.get("runs"))
    check_keys(path, "runs", runs, {"using", "steps"})
    if runs.get("using") != "composite":
        problem(path, "the action is not a composite action")
    for found in workflow_trust.action_problems(action):
        problem(path, found)
    runs_seen = []
    shellcheck = os.environ.get("SHELLCHECK", "shellcheck")
    for number, step in enumerate(steps_of(runs), 1):
        step = mapping(step)
        check_keys(path, "step %d" % number, step, ACTION_STEP_KEYS)
        if "continue-on-error" in step:
            problem(path, "step %d has continue-on-error" % number)
        check_uses(path, "step %d" % number, step.get("uses"))
        run = step.get("run")
        if not isinstance(run, str):
            continue
        runs_seen.append(run.strip())
        if step.get("shell") != "bash":
            problem(path, "step %d runs a script without shell: bash" % number)
        with tempfile.NamedTemporaryFile("w", suffix=".sh") as script:
            script.write("#!/bin/bash\n" + run)
            script.flush()
            try:
                found = subprocess.run(
                    [shellcheck, "-s", "bash", "-f", "gcc", script.name],
                    stdout=subprocess.PIPE, stderr=subprocess.STDOUT, universal_newlines=True)
            except OSError as error:
                problem(path, "shellcheck could not run: %s" % error)
                return
            for line in found.stdout.splitlines():
                problem(path, "step %d: %s" % (number, line.replace(script.name + ":", "")))
            if found.returncode != 0 and not found.stdout:
                problem(path, "shellcheck failed on step %d" % number)
    if path == TOOLCHAIN_ACTION[2:] + "/action.yml":
        wanted = ["scripts/select_xcode.sh", "make bootstrap", "make toolchain"]
        if [r for r in runs_seen if r in wanted] != wanted:
            problem(path, "the toolchain action does not run scripts/select_xcode.sh, make bootstrap and make toolchain")


def main(root):
    workflows = sorted(glob.glob(os.path.join(root, ".github", "workflows", "*.y*ml")))
    actions = sorted(glob.glob(os.path.join(root, ".github", "actions", "*", "action.y*ml")))
    ci = os.path.join(root, ".github", "workflows", "ci.yml")
    if ci not in workflows:
        problem(".github/workflows/ci.yml", "missing")
    if not os.path.exists(os.path.join(root, TOOLCHAIN_ACTION[2:], "action.yml")):
        problem(TOOLCHAIN_ACTION[2:] + "/action.yml", "missing")
    try:
        files, found = render_workflow.rendered(root)
    except render_workflow.RenderError as error:
        files, found = {}, [str(error)]
    for message in found:
        problem("scripts/render_workflow.py", message)
    for relative, content in files.items():
        try:
            with open(os.path.join(root, relative), encoding="utf-8", newline="") as handle:
                same = handle.read() == content
        except (OSError, UnicodeDecodeError):
            same = False
        if not same:
            problem(relative, "differs from what scripts/render_workflow.py writes; run make workflow")
    for path in workflows + actions:
        relative = os.path.relpath(path, root)
        try:
            document = yaml_subset.load(path)
        except yaml_subset.YamlError as error:
            problems.append("check_workflows: %s" % str(error).replace(root + os.sep, ""))
            continue
        if not isinstance(document, dict):
            problem(relative, "not a mapping")
        elif path in actions:
            check_action(root, relative, document)
        else:
            check_workflow(relative, document, path == ci)
            if path == ci:
                check_ci(root, relative, document)
    for line in problems:
        print(line, file=sys.stderr)
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main(os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")))
