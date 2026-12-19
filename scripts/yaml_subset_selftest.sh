#!/bin/sh
# Reads made-up files with scripts/yaml_subset.py, and fails unless it reads
# each shape the workflows use as written and refuses each one outside the
# subset, rather than passing a line it did not read.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
exec xcrun python3 -I - "$root/scripts" <<'PY'
import json, os, sys, tempfile
sys.path.insert(0, sys.argv[1])
import yaml_subset

READS = [
    ("a job key with a comment, quoted, and with a space before the colon",
     'jobs:\n  planted: # a comment\n    a: 1\n  "quoted":\n    a: 2\n  spaced :\n    a: 3\n',
     {"jobs": {"planted": {"a": "1"}, "quoted": {"a": "2"}, "spaced": {"a": "3"}}}),
    ("a block after `- key: |`, with the step's next key after it",
     'steps:\n  - run: |\n      echo "x # not a comment"\n\n      echo y\n    name: z\n  - run: echo $1 # c\n',
     {"steps": [{"run": 'echo "x # not a comment"\n\necho y\n', "name": "z"}, {"run": "echo $1"}]}),
    ("a block as a sequence item, and a kept and a stripped block",
     'a: |\n  x\nb: |-\n  y\nc:\n  - |\n    z\n  - w\n',
     {"a": "x\n", "b": "y", "c": ["z\n", "w"]}),
    ("a flow sequence, an empty value, quoted scalars, and a sequence at its key's indent",
     "a: [main, release]\nb:\nc: \"q\\\"r\"\nd: 'it''s'\ne:\n- f\n",
     {"a": ["main", "release"], "b": None, "c": 'q"r', "d": "it's", "e": ["f"]}),
    ("a comment after an escaped quote and after a doubled one",
     "a: \"x\\\"\" # c\nb: 'it''s' # c\nc: \"x # not a comment\"\n",
     {"a": 'x"', "b": "it's", "c": "x # not a comment"}),
    ("triggers written as a flow sequence",
     "on: [push, pull_request]\n",
     {"on": ["push", "pull_request"]}),
    ("sequence items whose comments end in `: |`",
     "on:\n  - push # see: |\n  - pull_request # see: |\n",
     {"on": ["push", "pull_request"]}),
    ("a step whose dash's comment ends in `: |`",
     "steps:\n  - # see: |\n      uses: x@y\n      continue-on-error: true\n",
     {"steps": [{"uses": "x@y", "continue-on-error": "true"}]}),
    ("a block scalar with a comment after its indicator",
     "a: | # c\n  x\n",
     {"a": "x\n"}),
    ("an expression with balanced quotes in a plain value",
     "a: ${{ github.ref != 'refs/heads/main' }}\n",
     {"a": "${{ github.ref != 'refs/heads/main' }}"}),
    ("a mapping item with its first key after the dash, and an item on its own line",
     "s:\n  - uses: x@y\n    with:\n      k: v\n  -\n    run: z\n",
     {"s": [{"uses": "x@y", "with": {"k": "v"}}, {"run": "z"}]}),
]

REFUSES = [
    ("an anchor", "a: &x 1\n"),
    ("an alias", "a: *x\n"),
    ("a tag", "a: !t x\n"),
    ("a flow mapping", "a: {b: 1}\n"),
    ("a folded block", "a: >\n  x\n"),
    ("a duplicate key", "a: 1\na: 2\n"),
    ("a tab in the indentation", "a:\n\tb: 1\n"),
    ("a continued plain scalar", "a: b\n  c\n"),
    ("a second document", "---\na: 1\n"),
    ("an unterminated quote", 'a: "x\n'),
    ("a key it cannot read", "a: 1\n? b\n"),
    ("a line indented past its mapping", "a: 1\n    b: 2\n"),
    ("a \\x escape", 'a: "continue-on-err\\x6fr"\n'),
    ("a \\u escape", 'a: "continue-on-err\\u006fr"\n'),
    ("an escape in a quoted key", '"continue-on-err\\x6fr": true\n'),
    ("text after a closing quote", 'a: "x"y"\n'),
    ("a no-break space", "a:\u00a0b\n"),
    ("an ideographic space", "a: b\u3000c\n"),
    ("a byte-order mark", "\ufeffa: b\n"),
    ("a carriage return", "a: b\r\n"),
    ("a sequence on a dash's line", "- - x\n"),
    ("a complex key on a dash's line", "- ? x\n"),
    ("a lone quote in a plain value", "a: it's\n"),
    ("a value starting a sequence", "a: - x\n"),
    ("a quoted item in a flow sequence", "a: [main, 'x y']\n"),
    ("a block scalar with a line indented less than its first", "a: |\n    x\n  y\n"),
    ("a block scalar whose leading blank line is longer than its indentation", "a: |\n      \n  x\n"),
    ("a block scalar whose last blank line is longer than its indentation", "a: |\n  x\n     \nb: 1\n"),
    ("a block scalar after text that is not a key on a dash's line", "a:\n  - b# c: |\n      x\n"),
    ("a document marker with text after it", "--- name: CI\n"),
    ("a null written as ~", "a: ~\n"),
]

failed = False
with tempfile.TemporaryDirectory() as scratch:
    path = os.path.join(scratch, "case.yml")
    for what, text, expected in READS:
        open(path, "w").write(text)
        try:
            got = yaml_subset.load(path)
        except yaml_subset.YamlError as error:
            got = "refused: %s" % error
        if got == expected:
            print("yaml_subset: reads %s" % what)
        else:
            print("yaml_subset_selftest: %s read as %s, not %s" % (what, json.dumps(got), json.dumps(expected)), file=sys.stderr)
            failed = True
    for what, text in REFUSES:
        open(path, "w", encoding="utf-8", newline="").write(text)
        try:
            got = yaml_subset.load(path)
            print("yaml_subset_selftest: %s was read as %s" % (what, json.dumps(got)), file=sys.stderr)
            failed = True
        except yaml_subset.YamlError:
            print("yaml_subset: refuses %s" % what)
    open(path, "wb").write(b"a: \xff\n")
    try:
        got = yaml_subset.load(path)
        print("yaml_subset_selftest: a byte that is not UTF-8 was read as %s" % json.dumps(got), file=sys.stderr)
        failed = True
    except yaml_subset.YamlError:
        print("yaml_subset: refuses a byte that is not UTF-8")
sys.exit(1 if failed else 0)
PY
