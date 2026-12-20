"""Finds the comments, the literals (strings and regular expressions) and the
names in backticks of a Swift file, for scripts/swift_source.py.

It reads line comments; nested block comments; strings, multi-line strings
and raw strings of any number of #, where #\"\"\"# is a one-line string and
a multi-line string's three quotes end their line, with escapes and
interpolations; names in backticks, which hold anything but a backtick or a
line break; and regular expressions, #/ ... /# over any number of lines, and
/ ... / on one line.

Whether a bare / divides or opens a regular expression is settled by the
parser in Swift, and is judged here from the text. It is an operator after
`func`; with nothing between it and a name, a number, a literal or a closing
bracket, unless the name is a keyword such as return; as part of a /= whose
last token before it, white space and comments aside, ends an operand; before
white space; where its closing / starts a comment or follows white space; and
where it would hold a ) it does not open. Valid Swift read otherwise, such as
an unspaced division of a name that ends in an emoji, is refused by
scripts/check_swift_reads.sh or here.

It refuses, naming the file and line: a comment, literal or interpolation
that does not end; a backtick with no partner on its line; three quotes
with text after them on their line, outside a raw string. Text that is
not Swift inside an #if block the compiler skips, such as
#if compiler(>=99), is read as Swift and may be refused.
"""

import re

# Keywords after which a / may open a regular expression, as after an operator.
OPENERS = {"return", "throw", "try", "await", "in", "case", "where", "if", "else", "guard", "while", "switch",
           "repeat", "is", "as", "yield", "then", "do", "catch", "let", "var", "for", "some", "any", "each",
           "consume", "copy", "discard", "inout", "defer"}
# Of those, the ones that are names wherever a value could stand, as Swift
# reads them before a /=.
NAMES = {"yield", "then", "some", "any", "each", "consume", "copy", "discard"}
OPERATORS = "!?=<>&|^~+-*/%."


class SwiftSourceError(Exception):
    pass


class Reader:
    def __init__(self, name, text):
        self.name, self.text, self.n = name, text, len(text)
        self.comments, self.literals, self.contents, self.names = [], [], [], []
        self.regexes = []
        self.ends = set()  # the index after each literal and each name in backticks
        self.comment_at = {}  # the index after each comment, to where it starts
        self.brackets = 0  # how many ( and [ are open where the reader is

    def fail(self, at, message):
        before = self.text[self.text.rfind("\n", 0, at) + 1 : at]
        if re.search(r"(?<![/*])/(?![/*])", before):
            message += ", or the reader has misread a / before it on the line, which divides or opens a regular expression"
        raise SwiftSourceError("%s:%d: %s" % (self.name, self.text.count("\n", 0, at) + 1, message))

    def line_end(self, i):
        end = self.text.find("\n", i)
        return self.n if end < 0 else end

    def operator(self, i):
        """Whether the / at i is an operator by the last token before it,
        white space and comments aside: any / after `func`, and the / of a /=
        after an operand."""
        text, j = self.text, i - 1
        while j >= 0 and (j + 1 in self.comment_at or text[j].isspace()):
            j = self.comment_at[j + 1] - 1 if j + 1 in self.comment_at else j - 1
        if j < 0:
            return False
        word = re.search(r"[.`$]?\w*\Z", text[max(0, j - 40) : j + 1]).group(0)
        if word == "func":
            return True
        if text[i + 1 : i + 2] != "=":
            return False
        if j + 1 in self.ends or text[j] in ")]":
            return True
        if text[j] == "}":  # a closure's, and not a statement's on a line above
            return "\n" not in text[j:i]
        if text[j] in OPERATORS:  # postfix, with no space before it
            k = len(text[: j + 1].rstrip(OPERATORS))
            return k > 0 and not text[k - 1].isspace() and text[k - 1] not in "([{,;:"
        return word not in OPENERS - NAMES and word != ""

    def opens_regex(self, i):
        """Whether the / at i stands where a regular expression may start:
        after white space or a comment, or after anything but an operand,
        unless the token before it makes it an operator."""
        text, j = self.text, i - 1
        if self.operator(i):
            return False
        if j < 0 or text[j].isspace() or i in self.comment_at:
            return True
        if j + 1 in self.ends or text[j] in ")]}":
            return False
        if text[j].isalnum() or text[j] == "_":
            k = j
            while k > 0 and (text[k - 1].isalnum() or text[k - 1] == "_"):
                k -= 1
            return text[k : j + 1] in OPENERS and (k == 0 or text[k - 1] not in ".`$")
        # A ! or ? on the end of an operand is postfix: the / after it divides.
        return not (text[j] in "!?" and j > 0 and not text[j - 1].isspace()
                    and text[j - 1] not in "!?=<>&|^~+-*/%(,[{:;")

    def code(self, i, opened=None):
        """Reads code from i to the end, or, inside an interpolation opened at
        <opened>, to the ) that closes it, returning the index after it."""
        text, depth = self.text, 0
        while i < self.n:
            c = text[i]
            if text.startswith("//", i):
                self.comments.append((i, self.line_end(i)))
                self.comment_at[self.line_end(i)] = i
                i = self.line_end(i)
            elif text.startswith("/*", i):
                i = self.comment(i)
            elif c == "/" and self.opens_regex(i) and text[i + 1 : i + 2] not in ("", " ", "\t", "\n"):
                end = self.bare_regex_end(i)
                i = i + 1 if end is None else self.regex(i, i + 1, end - 1, end)
            elif c == "#":
                j = i
                while j < self.n and text[j] == "#":
                    j += 1
                if text[j : j + 1] == '"':
                    i = self.string(i, j - i)
                elif text[j : j + 1] == "/":
                    i = self.extended_regex(i, j - i)
                else:
                    i = j
            elif c == '"':
                i = self.string(i, 0)
            elif c == "`":
                end = text.find("`", i + 1, self.line_end(i))
                if end < 0:
                    self.fail(i, "a backtick with no partner on its line")
                self.names.append((i, end + 1))
                self.ends.add(end + 1)
                i = end + 1
            elif c in "([":
                depth += c == "("
                self.brackets += 1
                i += 1
            elif c in ")]":
                i += 1
                self.brackets -= 1
                if c == ")" and opened is not None and depth == 0:
                    return i
                depth -= c == ")"
            else:
                i += 1
        if opened is not None:
            self.fail(opened, "an interpolation that does not end")
        return i

    def bare_regex_end(self, i):
        """The index after the / that closes a regular expression opened at i,
        or None where Swift reads the / as an operator."""
        text, j, depth, in_class = self.text, i + 1, 0, False
        body = text[i + 1 : self.line_end(i)]
        while j < self.line_end(i) and text[j] != "/":
            if text[j] == "\\":
                j += 1
            elif text[j] in "[]":
                in_class = text[j] == "["
            elif not in_class and text[j] in "()":
                depth += 1 if text[j] == "(" else -1
                # Swift reads a ) the literal does not open as ending it,
                # unless the body opens with = and spaces (inside a ( or [,
                # with something but a ) after them), or, outside every ( and
                # [, with operator characters and then the ).
                spaced = re.match(r"=+ +", body)
                if depth < 0 and not (
                        (spaced and (self.brackets == 0 or body[spaced.end() : spaced.end() + 1] != ")"))
                        or (self.brackets == 0 and re.match(r"[=+*%<>!&|^~?-]*\)", body))):
                    return None
            j += 1
        # Nor is it one whose closing / starts a comment, or follows a space
        # with no backslash before it.
        spaced = text[j - 1] in " \t" and text[j - 2] != "\\"
        if j >= self.line_end(i) or text[j + 1 : j + 2] in ("/", "*") or spaced:
            return None
        return j + 1

    def comment(self, i):
        depth, j = 0, i
        while j < self.n:
            if self.text.startswith("/*", j):
                depth += 1
                j += 2
            elif self.text.startswith("*/", j):
                depth -= 1
                j += 2
                if depth == 0:
                    self.comments.append((i, j))
                    self.comment_at[j] = i
                    return j
            else:
                j += 1
        self.fail(i, "a block comment that does not end")

    def regex(self, start, content, content_end, end):
        self.literals.append((start, end))
        self.contents.append((content, content_end, "regex"))
        self.regexes.append((start, end))
        self.ends.add(end)
        return end

    def extended_regex(self, i, hashes):
        close, j = "/" + "#" * hashes, i + hashes + 1
        while j < self.n and not self.text.startswith(close, j):
            j += 2 if self.text[j] == "\\" else 1
        if j >= self.n:
            self.fail(i, "a regular expression literal that does not end")
        return self.regex(i, i + hashes + 1, j, j + len(close))

    def string(self, i, hashes):
        text, q = self.text, i + hashes
        multiline = text.startswith('"""', q)
        if multiline and text[q + 3 : self.line_end(q)].strip():
            if not hashes:
                self.fail(i, "three quotes with text after them on their line")
            multiline = False
        close, escape = ('"""' if multiline else '"') + "#" * hashes, "\\" + "#" * hashes
        j = segment = q + (3 if multiline else 1)
        start = i
        while True:
            if j >= self.n:
                self.fail(i, "a string that does not end")
            if text[j] == "\n" and not multiline:
                self.fail(i, "a string that does not end on its line")
            if text.startswith(escape + "(", j):
                self.literals.append((start, j + len(escape) + 1))
                self.contents.append((segment, j, "string"))
                self.brackets += 1
                j = self.code(j + len(escape) + 1, opened=j)
                start, segment = j - 1, j
            elif text.startswith(escape, j):
                j += len(escape) + 1
            elif text.startswith(close, j):
                self.contents.append((segment, j, "string"))
                return self._close(start, j, close)
            else:
                j += 1

    def _close(self, start, j, close):
        self.literals.append((start, j + len(close)))
        self.ends.add(j + len(close))
        return j + len(close)
