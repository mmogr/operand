"""Reads the subset of YAML the workflows and actions here are written in.

Block mappings and block sequences; plain scalars; double-quoted scalars
whose only escapes are \\" and \\\\; single-quoted scalars; flow sequences of
plain scalars; literal block scalars (`|` and `|-`); and comments. Every
scalar is read as a string, and an empty value as None.

A line it cannot read as one of these is an error naming the file and line,
so a check built on this fails on that file. Among the forms it refuses: an
anchor, an alias, a tag, a flow mapping, a folded or continued scalar, any
other escape, text after a closing quote, a plain value with an odd number of
either quote or starting with `- `, a sequence or a complex key on a dash's
line, a block scalar whose indentation is not set by its first line, a tab, a
carriage return, any other control character or whitespace that is not a
space, a byte that is not UTF-8, a duplicate key, a null written as `~` or
`null` as a plain value, and a document marker.
"""

import re

PLAIN_KEY = re.compile(r"""([^\s#:"'\[\]{},&*!|>%@`?-][^:#]*?|-[^\s:#][^:#]*?) *:(?: +|$)""")
QUOTED_KEY = re.compile(r"""("(?:[^"\\]|\\.)*"|'(?:[^']|'')*') *:(?: +|$)""")
BLOCK = re.compile(r"(?:^-|:) +(\|[-+]?|>[-+]?)$")
FLOW_ITEM = re.compile(r"^[A-Za-z0-9_./-]+$")


class YamlError(Exception):
    pass


class Line:
    def __init__(self, number, indent, text, block=None):
        self.number = number
        self.indent = indent
        self.text = text
        self.block = block


def refuse(path, number, why):
    raise YamlError("%s:%d: %s" % (path, number, why))


def unwanted_character(line):
    for char in line:
        if char == "\ufeff" or (char != " " and (char.isspace() or ord(char) < 32 or 127 <= ord(char) < 160)):
            return char
    return None


def without_comment(text):
    """<text> up to a comment: a `#` after a space or at the start, outside
    a quoted scalar. A quote opens a scalar only where a token starts."""
    i = 0
    while i < len(text):
        char = text[i]
        if char == "#" and (i == 0 or text[i - 1] == " "):
            return text[:i].rstrip(" ")
        if char in "\"'" and (i == 0 or text[i - 1] in " [,"):
            i += 1
            while i < len(text):
                if char == '"' and text[i] == "\\":
                    i += 2
                elif text[i] == char and char == "'" and text[i + 1 : i + 2] == "'":
                    i += 2
                elif text[i] == char:
                    break
                else:
                    i += 1
        i += 1
    return text


def significant_lines(path, raw):
    lines = []
    i = 0
    while i < len(raw):
        number = i + 1
        line = raw[i][:-1] if raw[i].endswith("\n") else raw[i]
        i += 1
        char = unwanted_character(line)
        if char is not None:
            refuse(path, number, "a character the reader does not read: %r" % char)
        stripped = line.lstrip(" ")
        if not stripped or stripped.startswith("#"):
            continue
        if re.match(r"(---|\.\.\.)( |$)", stripped):
            refuse(path, number, "a document marker")
        indent = len(line) - len(stripped)
        text = stripped.rstrip(" ")
        block = None
        # The indicator is read with the comment taken off, so a comment that
        # ends in `: |` starts no block, and nothing may follow it.
        bare = without_comment(text)
        match = BLOCK.search(bare)
        if match:
            if match.group(1) not in ("|", "|-"):
                refuse(path, number, "a block scalar other than | or |-")
            text = bare[: match.start(1)].rstrip(" ")
            # The block holds the lines indented past its key, which for
            # `- key: |` sits past the dash.
            key_indent = indent
            if text.startswith("-"):
                key_indent += len(text) - len(text[1:].lstrip(" "))
            body = []
            while i < len(raw):
                candidate = raw[i].rstrip("\n")
                if candidate.strip(" ") and len(candidate) - len(candidate.lstrip(" ")) <= key_indent:
                    break
                char = unwanted_character(candidate)
                if char is not None:
                    refuse(path, i + 1, "a character the reader does not read: %r" % char)
                body.append(candidate)
                i += 1
            # The first line with content sets the block's indentation: a
            # later line indented less is not a block scalar, and a blank line
            # with more spaces holds spaces the block would keep.
            content = [len(b) - len(b.lstrip(" ")) for b in body if b.strip(" ")]
            margin = content[0] if content else 0
            if any(width < margin for width in content):
                refuse(path, number, "a block scalar with a line indented less than its first")
            if any(not b.strip(" ") and len(b) > margin for b in body):
                refuse(path, number, "a block scalar with a blank line longer than its indentation")
            while body and not body[-1].strip(" "):
                body.pop()
            block = "\n".join(b[margin:] for b in body) + ("\n" if match.group(1) == "|" and body else "")
        lines.append(Line(number, indent, text, block))
    return lines


def after_quote(path, number, rest):
    if rest.strip(" ") and not re.match(r"^ +#", rest):
        refuse(path, number, "text after a closing quote: %r" % rest)


def double_quoted(path, number, text):
    """The scalar and the index past its closing quote."""
    out = []
    i = 1
    while i < len(text):
        char = text[i]
        if char == "\\":
            if i + 1 >= len(text) or text[i + 1] not in '"\\':
                refuse(path, number, "an escape the reader does not decode: %r" % text[i : i + 2])
            out.append(text[i + 1])
            i += 2
        elif char == '"':
            return "".join(out), i + 1
        else:
            out.append(char)
            i += 1
    refuse(path, number, "an unterminated double-quoted scalar")


def single_quoted(path, number, text):
    out = []
    i = 1
    while i < len(text):
        if text[i] == "'":
            if text[i + 1 : i + 2] == "'":
                out.append("'")
                i += 2
                continue
            return "".join(out), i + 1
        out.append(text[i])
        i += 1
    refuse(path, number, "an unterminated single-quoted scalar")


def scalar(path, number, text):
    """The value of <text>, which may end in a comment; None if empty."""
    text = text.strip(" ")
    if text == "" or text.startswith("#"):
        return None
    if text[0] in "\"'":
        value, end = (double_quoted if text[0] == '"' else single_quoted)(path, number, text)
        after_quote(path, number, text[end:])
        return value
    if text[0] == "[":
        close = text.find("]")
        if close < 0:
            refuse(path, number, "an unterminated flow sequence")
        after_quote(path, number, text[close + 1 :])
        inner = text[1:close].strip(" ")
        items = [item.strip(" ") for item in inner.split(",")] if inner else []
        if not all(FLOW_ITEM.match(item) for item in items):
            refuse(path, number, "a flow sequence of anything but plain words: %r" % text)
        return items
    if text[0] in "&*!{}]%@`>|?," or text == "-" or text.startswith("- "):
        refuse(path, number, "cannot read %r" % text)
    comment = re.search(r" +#", text)
    plain = text[: comment.start()] if comment else text
    if ": " in plain or plain.endswith(":"):
        refuse(path, number, "cannot read %r" % plain)
    if plain.count('"') % 2 or plain.count("'") % 2:
        refuse(path, number, "a lone quote in a plain value: %r" % plain)
    if plain in ("~", "null", "Null", "NULL"):
        refuse(path, number, "a null written as %r" % plain)
    return plain


def key_of(path, number, match):
    raw = match.group(1).strip(" ")
    if raw[0] == '"':
        value, end = double_quoted(path, number, raw)
    elif raw[0] == "'":
        value, end = single_quoted(path, number, raw)
    else:
        return raw
    if end != len(raw):
        refuse(path, number, "text after a quoted key")
    return value


def starts_item(text):
    return text == "-" or text.startswith("- ")


class Parser:
    def __init__(self, path, lines):
        self.path = path
        self.lines = lines
        self.i = 0

    def peek(self):
        return self.lines[self.i] if self.i < len(self.lines) else None

    def fail(self, line, why):
        refuse(self.path, line.number, why)

    def node(self, indent):
        line = self.peek()
        if line is None or line.indent < indent:
            return None
        return self.sequence(line.indent) if starts_item(line.text) else self.mapping(line.indent)

    def value(self, line, key_indent, rest):
        if line.block is not None:
            if rest.strip(" "):
                self.fail(line, "a block scalar after a value")
            return line.block
        value = scalar(self.path, line.number, rest)
        if value is not None or (rest.strip(" ") and not rest.strip(" ").startswith("#")):
            return value
        child = self.peek()
        if child is None:
            return None
        if child.indent > key_indent:
            return self.node(child.indent)
        if child.indent == key_indent and starts_item(child.text):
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
            if starts_item(line.text):
                return result
            match = QUOTED_KEY.match(line.text) or PLAIN_KEY.match(line.text)
            if not match:
                self.fail(line, "cannot read %r as a key" % line.text)
            key = key_of(self.path, line.number, match)
            if key in result:
                self.fail(line, "the key %r a second time" % key)
            self.i += 1
            result[key] = self.value(line, indent, line.text[match.end() :])

    def sequence(self, indent):
        result = []
        while True:
            line = self.peek()
            if line is None or line.indent < indent:
                return result
            if line.indent > indent:
                self.fail(line, "cannot read a line indented past its sequence")
            if not starts_item(line.text):
                return result
            rest = line.text[1:].lstrip(" ")
            offset = len(line.text) - len(rest)
            if rest.startswith(("-", "?")) and (len(rest) == 1 or rest[1] == " "):
                self.fail(line, "a sequence or a complex key on a dash's line")
            probe = rest + " " if line.block is not None else rest
            if QUOTED_KEY.match(probe) or PLAIN_KEY.match(probe):
                # A mapping whose first key shares the line with the dash.
                self.lines[self.i] = Line(line.number, indent + offset, rest, line.block)
                result.append(self.mapping(indent + offset))
            elif line.block is not None:
                if rest:
                    self.fail(line, "cannot read %r before a block scalar" % rest)
                self.i += 1
                result.append(line.block)
            elif scalar(self.path, line.number, rest) is None:
                self.i += 1
                result.append(self.node(indent + 1))
            else:
                self.i += 1
                result.append(scalar(self.path, line.number, rest))


def load(path):
    try:
        with open(path, encoding="utf-8", newline="") as handle:
            raw = handle.readlines()
    except UnicodeDecodeError as error:
        raise YamlError("%s: not UTF-8 (%s)" % (path, error.reason)) from None
    parser = Parser(path, significant_lines(path, raw))
    first = parser.peek()
    document = parser.node(first.indent if first else 0)
    left = parser.peek()
    if left is not None:
        parser.fail(left, "cannot read this line")
    return document
