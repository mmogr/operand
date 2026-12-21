"""For a workflow through which a pull request or an issue could act with a
token that can write. scripts/check_workflows.py runs it on every workflow
and every action of the repository.

- A `run:` holding `${{`, in a workflow or an action, puts text into the
  script before the shell reads it, so a title or a branch name could end a
  string and run. A value goes through `env:`, where it is only a value.
  actionlint refuses the expressions it knows hold untrusted text; this
  refuses every one.
- A job that can write, in a workflow that runs on `pull_request`, checks
  out and runs the pull request's own commit, and its own workflow file.
- A trusted job is one that can write, or one in a workflow that runs on an
  event a pull request or an issue starts and that runs as the default
  branch holds it: TRUSTED_EVENTS. It uses only the actions ACTIONS lists,
  so not one of the repository's own, whose steps this does not read; it
  checks out only with `persist-credentials: false`, so the commit its event
  runs on, which for those events is the default branch's last; and each
  `run:` is one of SCRIPTS, exactly. An action or a script is added to its
  list in the change that needs it.

Names are compared without regard to case, as GitHub compares them. A job
can write unless its `permissions` is a mapping in which every value is
`read` or `none`, or it has none of its own and takes the workflow's. What
a listed script does, and what a listed action does, is not seen: the action
is pinned, and review reads the script.
"""

CHECKOUT = "actions/checkout"
CHECKOUT_WITH = {"persist-credentials": "false"}
TRUSTED_EVENTS = {"pull_request_target", "issues", "issue_comment", "workflow_run"}
ACTIONS = {CHECKOUT, "googleapis/release-please-action"}
SCRIPTS = {
    "python3 -I scripts/label_issue.py",
    "python3 -I scripts/label_pull_request.py",
}


def can_write(job):
    permissions = job.get("permissions", {})
    return not (isinstance(permissions, dict) and set(permissions.values()) <= {"read", "none"})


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
    for job_id, job in jobs.items():
        if not isinstance(job, dict):
            continue
        writes = can_write(job)
        if writes and "pull_request" in triggers:
            found.append("job %s can write in a workflow that runs on pull_request, and so runs the pull request's code" % job_id)
        steps = steps_of(job)
        found += expressions(steps, "job %s" % job_id)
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
