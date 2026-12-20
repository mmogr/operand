"""For an issue that nobody can find by its part of the app or its kind.

Run by .github/workflows/label-issue.yml when an issue is opened or edited.
The form writes each answer under a heading of its own, `### Component` and
`### Kind`, with the options chosen separated by commas. Each answer that is
one of the form's options becomes a label; anything else is left out. An
issue whose body names no component is labelled needs-triage, unless it
already carries a component, and the label comes off once it has one.

Labels are only added, needs-triage apart: an answer taken out of the body,
or changed, leaves the label it gave.
"""

import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import labels  # noqa: E402


def answers(body, heading):
    """What stands under the first `### <heading>`, split at the commas."""
    match = re.search(r"^### %s *\r?\n(.*?)(?=^#|\Z)" % heading, body, re.M | re.S)
    return {answer.strip() for answer in match.group(1).split(",")} if match else set()


issue = labels.event()["issue"]
number, body = issue["number"], issue["body"] or ""
components = set(labels.options("component"))
chosen = answers(body, "Component") & components
kinds = answers(body, "Kind") & set(labels.options("kind"))

if chosen or labels.carried(number) & components:
    labels.add(number, chosen | kinds)
    labels.remove(number, labels.TRIAGE)
else:
    labels.add(number, kinds | {labels.TRIAGE})
