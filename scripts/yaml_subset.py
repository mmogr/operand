"""Reads the subset of YAML the workflows and actions here are written in.

Block mappings and block sequences, plain and quoted scalars, flow sequences
of scalars, literal block scalars (`|` and `|-`), and comments. Every scalar
is read as a string, and an empty value as None. Anything else (an anchor, an
alias, a tag, a flow mapping, a folded or continued scalar, a tab in the
indentation, a duplicate key, a second document) is an error naming the file
and line, so a check built on this fails on a file it cannot read rather than
passing it.
"""

import re

PLAIN_KEY = re.compile(r"""([^\s#:"'\[\]{},&*!|>%@`?-][^:#]*?|-[^\s:#][^:#]*?)\s*:(?:\s+|$)""")
QUOTED_KEY = re.compile(r"""("(?:[^"\\]|\\.)*"|'(?:[^']|'')*')\s*:(?:\s+|$)""")


class YamlError(Exception):
    pass


class Line:
    def __init__(self, number, indent, text, block=None):
        self.number = number
        self.indent = indent
        self.text = text
        self.block = block


def strip_comment(text):
    quote = None
    for i, char in enumerate(text):
        if quote:
            if char == quote:
                quote = None
        elif char in "'\"" and (i == 0 or text[i - 1] in " :[,-"):
            quote = char
        elif char == "#" and (i == 0 or text[i - 1] in " \t"):
            return text[:i].rstrip()
    return text.rstrip()


def block_indicator(text):
    """The indicator if the line's value starts a literal block scalar."""
    match = re.search(r"(?:^-|:)\s+(\|-?|>[-+]?|\|\+)$", text) or re.match(r"^(\|-?)$", text)
    return match.group(1) if match else None


def significant_lines(path, raw):
    lines = []
    i = 0
    while i < len(raw):
        number = i + 1
        line = raw[i].rstrip("\n")
        i += 1
        stripped = line.lstrip(" ")
        if stripped.startswith("\t") or (line[: len(line) - len(stripped)].count("\t")):
            raise YamlError("%s:%d: a tab in the indentation" % (path, number))
        if not stripped or stripped.startswith("#"):
            continue
        if stripped in ("---", "..."):
            raise YamlError("%s:%d: more than one document" % (path, number))
        indent = len(line) - len(stripped)
        text = strip_comment(stripped)
        indicator = block_indicator(text)
        block = None
        if indicator is not None:
            if indicator not in ("|", "|-"):
                raise YamlError("%s:%d: a block scalar other than | or |-" % (path, number))
            text = text[: len(text) - len(indicator)].rstrip()
            # The block holds the lines indented past its key, which for
            # `- key: |` sits past the dash.
            key_indent = indent
            if text.startswith("-"):
                key_indent += len(text) - len(text[1:].lstrip(" "))
            body = []
            while i < len(raw):
                candidate = raw[i].rstrip("\n")
                if candidate.strip() and len(candidate) - len(candidate.lstrip(" ")) <= key_indent:
                    break
                body.append(candidate)
                i += 1
            while body and not body[-1].strip():
                body.pop()
            margin = min((len(b) - len(b.lstrip(" ")) for b in body if b.strip()), default=0)
            block = "\n".join(b[margin:] for b in body) + ("\n" if indicator == "|" and body else "")
        lines.append(Line(number, indent, text, block))
    return lines


def scalar(path, number, text):
    if text == "":
        return None
    if text[0] == '"':
        if len(text) < 2 or text[-1] != '"':
            raise YamlError("%s:%d: an unterminated double-quoted scalar" % (path, number))
        return re.sub(r'\\(["\\])', r"\1", text[1:-1])
    if text[0] == "'":
        if len(text) < 2 or text[-1] != "'":
            raise YamlError("%s:%d: an unterminated single-quoted scalar" % (path, number))
        return text[1:-1].replace("''", "'")
    if text[0] in "&*!{%@`>|":
        raise YamlError("%s:%d: cannot read %r" % (path, number, text))
    if text[0] == "[":
        if text[-1] != "]" or "[" in text[1:-1] or "{" in text:
            raise YamlError("%s:%d: cannot read the flow sequence %r" % (path, number, text))
        inner = text[1:-1].strip()
        return [scalar(path, number, item.strip()) for item in inner.split(",")] if inner else []
    if ": " in text or text.endswith(":"):
        raise YamlError("%s:%d: cannot read %r" % (path, number, text))
    return text


class Parser:
    def __init__(self, path, lines):
        self.path = path
        self.lines = lines
        self.i = 0

    def peek(self):
        return self.lines[self.i] if self.i < len(self.lines) else None

    def fail(self, line, why):
        raise YamlError("%s:%d: %s" % (self.path, line.number, why))

    def node(self, indent):
        line = self.peek()
        if line is None or line.indent < indent:
            return None
        if line.text == "-" or line.text.startswith("- "):
            return self.sequence(line.indent)
        return self.mapping(line.indent)

    def value(self, line, key_indent, rest):
        if line.block is not None:
            if rest:
                self.fail(line, "a block scalar after a value")
            return line.block
        if rest:
            return scalar(self.path, line.number, rest)
        child = self.peek()
        if child is None:
            return None
        if child.indent > key_indent:
            return self.node(child.indent)
        if child.indent == key_indent and (child.text == "-" or child.text.startswith("- ")):
            return self.sequence(key_indent)
        return None

    def mapping(self, indent):
        result = {}
        while True:
            line = self.peek()
            if line is None or line.indent < indent:
                return result
            if line.indent > indent:
                self.fail(line, "cannot read a line indented past its mapping")
            if line.text == "-" or line.text.startswith("- "):
                return result
            match = QUOTED_KEY.match(line.text) or PLAIN_KEY.match(line.text)
            if not match:
                self.fail(line, "cannot read %r as a key" % line.text)
            key = scalar(self.path, line.number, match.group(1).strip())
            if key in result:
                self.fail(line, "the key %r a second time" % key)
            self.i += 1
            result[key] = self.value(line, indent, line.text[match.end():].strip())

    def sequence(self, indent):
        result = []
        while True:
            line = self.peek()
            if line is None or line.indent < indent:
                return result
            if line.indent > indent:
                self.fail(line, "cannot read a line indented past its sequence")
            if not (line.text == "-" or line.text.startswith("- ")):
                return result
            rest = line.text[1:].lstrip(" ")
            offset = len(line.text) - len(rest)
            if not rest and line.block is None:
                self.i += 1
                result.append(self.node(indent + 1))
            elif line.block is None and (QUOTED_KEY.match(rest) or PLAIN_KEY.match(rest)):
                # A mapping whose first key shares the line with the dash.
                self.lines[self.i] = Line(line.number, indent + offset, rest, line.block)
                result.append(self.mapping(indent + offset))
            elif line.block is not None and (QUOTED_KEY.match(rest + " ") or PLAIN_KEY.match(rest + " ")):
                self.lines[self.i] = Line(line.number, indent + offset, rest, line.block)
                result.append(self.mapping(indent + offset))
            else:
                self.i += 1
                result.append(line.block if line.block is not None else scalar(self.path, line.number, rest))


def load(path):
    with open(path) as handle:
        raw = handle.readlines()
    parser = Parser(path, significant_lines(path, raw))
    first = parser.peek()
    document = parser.node(first.indent if first else 0)
    left = parser.peek()
    if left is not None:
        parser.fail(left, "cannot read this line")
    return document
