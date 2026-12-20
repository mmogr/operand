"""Reads Swift source for the checks that look in it for an import or a name.

One pass over a file finds every comment, every literal (a string or a
regular expression) and every identifier in backticks. Each view keeps the
file's lines:

- code(): comments and literals blanked, so a name in either is not code;
  the code of an interpolation, \\( ... ) or \\#( ... ), is kept. A name in
  backticks that is a plain identifier, other than `import`, loses its
  backticks; any other keeps them around underscores.
- uncommented(): comments alone blanked, for counting lines of code.
- hollow(): comments and the text inside literals blanked, delimiters and
  interpolations kept. scripts/check_swift_reads.sh fails a file whose
  hollow view the compiler parses differently from the file itself.

parse() refuses a file that is not UTF-8 or holds a carriage return; what
else is read and refused is in scripts/swift_lexer.py. `make enforce` runs
check-reads, which fails each file the reader refuses, before the other
checks, and gives them READS_CHECKED=1: with it, report() leaves a refusal
unsaid, so each is reported once, and left() says how many files were not
read, for a check's closing line. Without it, as when a check is
run alone, a refusal is that check's own failure.
"""

import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from swift_lexer import Reader, SwiftSourceError  # noqa: E402,F401

PLAIN = re.compile(r"[A-Za-z_][A-Za-z0-9_]*\Z")
# A next line that goes on with the pattern of a switch's case.
CONTINUES = re.compile(r"\s*(?:[:.?!=<>&|^~+*/%-]|(?:where|is|as|in)(?!\w))")


class Source:
    """A Swift file as the reader found it."""

    def __init__(self, text, reader):
        self.text, self.reader = text, reader

    def _blank(self, spans, fill=lambda char: " "):
        out = list(self.text)
        for start, end in spans:
            for k in range(start, end):
                if out[k] != "\n":
                    out[k] = fill(out[k])
        return out

    def code(self):
        out = self._blank(self.reader.comments + self.reader.literals)
        for start, end in self.reader.names:
            inner = self.text[start + 1 : end - 1]
            if PLAIN.match(inner) and inner != "import":
                out[start] = out[end - 1] = " "
            else:
                out[start + 1 : end - 1] = "_" * (end - start - 2)
        return "".join(out).split("\n")

    def uncommented(self):
        return "".join(self._blank(self.reader.comments)).split("\n")

    def hollow(self):
        """The hollow view. Each replaced character becomes as many bytes as
        it takes in UTF-8, so the compiler's byte offsets are the file's. A
        comment becomes spaces; a string's text x, with its white space kept,
        so a string the parser reads, as in @available(renamed:), still
        reads; a regular expression's x throughout, so it stays one."""
        out = self._blank(self.reader.comments, lambda char: " " * len(char.encode("utf-8")))
        for start, end, kind in self.reader.contents:
            for k in range(start, end):
                if out[k] != "\n" and (kind == "regex" or not out[k].isspace()):
                    out[k] = "x" * len(out[k].encode("utf-8"))
        return "".join(out)

    def regexes(self):
        """The text of each regular expression literal, delimiters included."""
        return [self.text[start:end] for start, end in self.reader.regexes]


def parse(path, name):
    """The Swift file at <path>, read. <name> is how a refusal names it."""
    try:
        with open(path, "rb") as handle:
            text = handle.read().decode("utf-8")
    except OSError as error:
        raise SwiftSourceError("%s: cannot be read: %s" % (name, error.strerror))
    except UnicodeDecodeError:
        raise SwiftSourceError("%s: not UTF-8" % name)
    if "\r" in text:
        raise SwiftSourceError("%s:%d: a carriage return, which this reader does not read"
                               % (name, text.count("\n", 0, text.index("\r")) + 1))
    reader = Reader(name, text)
    reader.code(0)
    return Source(text, reader)


LEFT = set()  # the files refused and left to check-reads


def report(problems, check, refusal):
    """Adds a refusal to <problems> for <check>, unless check-reads has
    reported it."""
    if os.environ.get("READS_CHECKED") != "1":
        problems.append("%s: %s" % (check, refusal))
    else:
        LEFT.add(refusal.split(":", 1)[0])


def left():
    """How many files were left to check-reads, to end a closing line."""
    return "; %d not read here, left to check-reads" % len(LEFT) if LEFT else ""


def load(root, path, problems, check):
    """The Swift file at <path> under <root>, read, or None where it is
    refused, with the refusal reported for <check>."""
    try:
        return parse(os.path.join(root, path), path)
    except SwiftSourceError as error:
        report(problems, check, str(error))
        return None


def declared(text, start):
    """Whether the name at <start> of a code view is declared there rather
    than used: a function's name, any name in an enum's `case` list, on one
    line or several, a parameter's outer name, or an argument's label. A name
    in the pattern of a switch, or of an `if case`, is used."""
    before = text[:start]
    if re.search(r"(?<![\w.`])func\s+\Z", before):
        return True
    if re.match(r"\w+(\s+\w+)?\s*:", text[start:]) and re.search(r"\((?:[^(){}\[\]]*,)?\s*\Z", unnested(before)):
        return True
    return in_enum_case(text, start)


def unnested(text):
    """<text> without what its balanced brackets hold."""
    while True:
        text, count = re.subn(r"\([^()\[\]]*\)|\[[^()\[\]]*\]", "", text)
        if not count:
            return text


def in_enum_case(text, start):
    """Whether the name at <start> is in an enum's `case` list: the `case`
    starts a statement, only other names of the list come between, and the
    statement ends without the : of a switch's case or the { of an `if`'s."""
    cases = list(re.finditer(r"(?<![\w.`])case\s", text[:start]))
    if not cases:
        return False
    lead = re.sub(r"(?:(?:indirect|@\w+(?:\([^()]*\))?)\s+)*\Z", "", text[: cases[-1].start()])
    last = lead.rstrip()[-1:]
    if last not in ("", "{", "}", ";") and ("\n" not in lead[len(lead.rstrip()):] or last == ","):
        return False
    names = unnested(text[cases[-1].end() : start])
    if names.strip() and not names.rstrip().endswith(",") or re.search(r"[(){}\[\]:;]|[^\s,][ \t]*\n", names):
        return False
    depth = 0
    for k in range(start, len(text)):
        depth += {"(": 1, "[": 1, ")": -1, "]": -1}.get(text[k], 0)
        if depth < 0 or depth == 0 and text[k] in ":{":
            return False
        if depth == 0 and text[k] in "};":
            return True
        if depth == 0 and text[k] == "\n" and not text[start:k].rstrip().endswith(","):
            return not CONTINUES.match(text, k)
    return True
