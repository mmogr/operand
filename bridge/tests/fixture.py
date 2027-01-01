"""fixtures/expressions.json, read as data: its nine sections, each case's
encoded values as the bytes the file holds."""

import json
import os

PATH = os.path.join(os.path.dirname(__file__), "..", "..", "fixtures", "expressions.json")


def _bytes(value):
    return json.dumps(value, separators=(",", ":"), ensure_ascii=False).encode("utf-8")


def sections():
    """Each section's cases: its name, and each value after it as bytes."""
    with open(PATH, encoding="utf-8") as handle:
        found = json.load(handle)
    return {section: [(case["name"], {key: _bytes(value) for key, value in case.items() if key != "name"})
                      for case in found[section]] for section in ("structures", "requests", "forms", "remarks", "conditions",
                                                          "not-conditions", "answers", "not-answers", "failures")}
