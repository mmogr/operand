"""For a workflow through which a pull request or an issue could act with a
token that can write. scripts/check_workflows.py runs it on every workflow
and every action of the repository.

- A `run:` holding `${{`, in a workflow or an action, puts text into the
  script before the shell reads it, so a title or a branch name could end a
  string and run. A value goes through `env:`, where it is only a value.
  actionlint refuses the expressions it knows hold untrusted text; this
  refuses every one. An `if:` is not a script: SAME_REPOSITORY, which reads
  only the pull request's author and two repository names, is the one
  expression the rules below ask for there.
- No workflow runs on `pull_request_target`. GitHub's default event policy
  blocks it in public repositories, so such a workflow never starts, and
  its runs end in a startup failure.
- A trusted job is one that can write, or one in a workflow that runs on an
  event a pull request or an issue starts and that runs as the default
  branch holds it: TRUSTED_EVENTS. It uses only the actions ACTIONS lists,
  so not one of the repository's own, whose steps this does not read; it
  checks out only with `persist-credentials: false`, so the commit its event
  runs on; and each `run:` is one of SCRIPTS, exactly. An action or a script
  is added to its list in the change that needs it.
- A job that can write may run on `pull_request`. Its checkout is then the
  pull request's merge commit, so the listed script it runs is the pull
  request's own: the lists constrain the workflow, not the script. So the
  job carries exactly `if: SAME_REPOSITORY`, and does not run for a pull
  request from a fork or one Dependabot opened, whichever person starts the
  run; its author, from this repository, can already write. Its token may
  write `pull-requests` and `issues` and nothing else: with them it can at
  most label, comment, edit a title or a body, close, and approve, which no
  rule on main requires. No other permission writes, `write-all` and a name
  not in PERMISSIONS are refused, and the job names no secret but
  `GITHUB_TOKEN` and has no `environment`, `container` or `services`.

Names are compared without regard to case, as GitHub compares them. A job
can write unless its `permissions` is a mapping in which every value is
`read` or `none`, or it has none of its own and takes the workflow's. What
a listed script does, and what a listed action does, is not seen: the action
is pinned, and review reads the script.
"""

import re

CHECKOUT = "actions/checkout"
CHECKOUT_WITH = {"persist-credentials": "false"}
TRUSTED_EVENTS = {"issues", "issue_comment", "workflow_run"}
ACTIONS = {CHECKOUT, "googleapis/release-please-action"}
SAME_REPOSITORY = ("github.event.pull_request.user.login != 'dependabot[bot]' && "
                   "github.event.pull_request.head.repo.full_name == github.repository")
PERMISSIONS = {"actions", "attestations", "checks", "contents", "deployments", "discussions", "id-token", "issues",
               "models", "packages", "pages", "pull-requests", "repository-projects", "security-events", "statuses"}
PULL_REQUEST_WRITES = {"pull-requests", "issues"}
SCRIPTS = {
    "python3 -I scripts/label_issue.py",
    "python3 -I scripts/label_pull_request.py",
    "python3 -I scripts/label_pull_request.py --check",
}


def can_write(job):
    permissions = job.get("permissions", {})
    return not (isinstance(permissions, dict) and set(permissions.values()) <= {"read", "none"})


def text_of(value):
    """Every string <value> holds, keys included, one per line."""
    if isinstance(value, dict):
        return "\n".join(text_of(k) + "\n" + text_of(v) for k, v in value.items())
    if isinstance(value, list):
        return "\n".join(text_of(v) for v in value)
    return value if isinstance(value, str) else ""


def pull_request_writer(job_id, job):
    """What breaks the rules for a job that can write on `pull_request`."""
    found = []
    permissions = job.get("permissions")
    if not isinstance(permissions, dict):
        found.append("job %s can write on pull_request with permissions %r, not a mapping" % (job_id, permissions))
        permissions = {}
    for name, value in permissions.items():
        if name not in PERMISSIONS:
            found.append("job %s asks for the permission %s, which GitHub does not name" % (job_id, name))
        elif value == "write" and name not in PULL_REQUEST_WRITES:
            found.append("job %s can write %s on pull_request; only %s may write there"
                         % (job_id, name, " and ".join(sorted(PULL_REQUEST_WRITES))))
        elif value not in ("read", "write", "none"):
            found.append("job %s gives %s the permission %r" % (job_id, name, value))
    if job.get("if") != SAME_REPOSITORY:
        found.append("job %s can write on pull_request without if: %s" % (job_id, SAME_REPOSITORY))
    for key in ("environment", "container", "services"):
        if key in job:
            found.append("job %s can write on pull_request and has %s:" % (job_id, key))
    secrets = re.findall(r"\bsecrets\s*(?:\.\s*(\w+)|\[)", text_of(job), re.I)
    if [name for name in secrets if name.upper() != "GITHUB_TOKEN"]:
        found.append("job %s can write on pull_request and names a secret other than GITHUB_TOKEN" % job_id)
    return found


def steps_of(container):
    steps = container.get("steps") if isinstance(container, dict) else None
    return [step if isinstance(step, dict) else {} for step in steps] if isinstance(steps, list) else []


def expressions(steps, where):
    """A problem for each `run:` in <steps> that holds an expression."""
    return ["step %d of %s has an expression in its run:, which belongs in env:" % (number, where)
            for number, step in enumerate(steps, 1)
            if isinstance(step.get("run"), str) and "${{" in step["run"]]


def action_problems(action):
    """What breaks the rules above in a composite action of the repository."""
    runs = action.get("runs") if isinstance(action, dict) else None
    return expressions(steps_of(runs), "the action")


def problems(triggers, jobs):
    """What breaks the rules above, for the workflow's triggers and jobs as
    check_workflows.py has read them."""
    found = []
    if "pull_request_target" in triggers:
        found.append("the workflow runs on pull_request_target, which GitHub's default event policy blocks in "
                     "public repositories; use pull_request")
    for job_id, job in jobs.items():
        if not isinstance(job, dict):
            continue
        writes = can_write(job)
        steps = steps_of(job)
        found += expressions(steps, "job %s" % job_id)
        if writes and "pull_request" in triggers:
            found += pull_request_writer(job_id, job)
        if not (writes or TRUSTED_EVENTS & set(triggers)):
            continue
        if "uses" in job:
            found.append("job %s calls a workflow, in a trusted job" % job_id)
        for number, step in enumerate(steps, 1):
            where = "step %d of job %s" % (number, job_id)
            uses, run = step.get("uses"), step.get("run")
            name = uses.split("@")[0].lower() if isinstance(uses, str) else None
            if uses is not None and name not in ACTIONS:
                found.append("%s uses %s, not one of the actions scripts/workflow_trust.py lists, in a trusted job" % (where, uses))
            if name == CHECKOUT and step.get("with") != CHECKOUT_WITH:
                found.append("%s checks out with %s, not %s, in a trusted job" % (where, step.get("with"), CHECKOUT_WITH))
            if run is not None and (not isinstance(run, str) or run.strip() not in SCRIPTS):
                found.append("%s runs %r, not one of the scripts scripts/workflow_trust.py lists, in a trusted job"
                             % (where, run.strip() if isinstance(run, str) else run))
    return found
