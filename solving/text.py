"""An equation, and a reply to it, as one line of text a person can read, and
the encoded form of docs/spec.md for each.

    ln(x)^2 - 3*ln(x) = 1/2 ; x

`+ - * / ^`, brackets, `sqrt(u)`, `root(u, 3)`, and every other head by its
name in the encoded form. π, ℯ, ⅈ, ∞ are the constants and ℤ any whole number,
so e and i are left as names. A minus is read as the app reads one that is
typed: `a - 2*b` adds −2·b, and `a - b*c` adds −1·b·c. Text and structure are
one to one: `read(write(s)) == s` for every structure an equation or a reply
holds but a matrix, which neither does.

A reply is `! ` and the key of its sentence; or its solutions, with ≈ in place
of = where it is approximate, then how it was checked and what it says beside
them, each after a semicolon:

    x = 1, x = -1 ; symbolically ; real-solutions-only

What it says its solutions ask of the other names comes last, by the statements
joined by "and", or by the names alone where it gives those:

    x = sin(a) ; symbolically ; only where -π/2 ≤ a ≤ π/2

It is the text of one case of an answer, in the encoded form an answer of one case had
before version 6 (docs/adr/0002): `ask.py` has each case so, with the constant ℤ for the
whole number of a family. `cases.py` has the text of an answer in several.
"""

import json
import re

CONSTANTS = {"π": "pi", "ℯ": "e", "ⅈ": "i", "∞": "infinity", "ℤ": "whole-number"}
SIGNS = {name: sign for sign, name in CONSTANTS.items()}
VERSION = 6
# What a reply says its solutions ask of the other names comes after this, each relation by its sign.
ONLY_WHERE = " ; only where "
RELATIONS = {"lt": "<", "gt": ">", "le": "≤", "ge": "≥", "ne": "≠", "eq": "="}
_RELATIONS = {sign: head for head, sign in RELATIONS.items()}
_RELATION = re.compile(" ([<>≤≥≠=]) ")
_TOKEN = re.compile(r"\s*(?:(\d+)\.(\d*)|(\d+)|([πℯⅈ∞ℤ])|([^\W\d_]+)|(.))")


class Unreadable(ValueError):
    """The text is no equation or reply, or the structure has no text."""


class _Bracketed(list):
    """A structure read inside brackets, which a minus before it, or a product
    it is a factor of, does not reach into."""


def _tokens(text):
    found = []
    for whole, places, number, constant, name, sign in _TOKEN.findall(text.strip()):
        if whole:
            found.append(["decimal", int(whole + places), len(places)])
        elif number:
            found.append(int(number))
        elif constant:
            found.append(["constant", CONSTANTS[constant]])
        elif name:
            found.append(("name", name))
        else:
            found.append(sign)
    return found + [""]


class _Reader:
    def __init__(self, text):
        self.text, self.tokens, self.place = text, _tokens(text), 0

    def next(self):
        self.place += 1
        return self.tokens[self.place - 1]

    def at(self, *signs):
        here = self.tokens[self.place]
        return isinstance(here, str) and here in signs

    def take(self, sign):
        if not self.at(sign):
            raise Unreadable("%r is not where it should be in: %s" % (sign, self.text))
        self.place += 1

    def sum(self):
        """A sum, or what stands alone where one could."""
        parts = [self.signed()]
        while self.at("+", "-"):
            parts.append(self.signed())
        return parts[0] if len(parts) == 1 else ["add"] + parts

    def signed(self):
        minus = False
        if self.at("+", "-"):
            minus = self.next() == "-"
            if self.at("-"):
                # `a + -2*b`, as a form with a negative number filled in is.
                self.place += 1
                minus = not minus
        term = self.term()
        return _less(term) if minus else term

    def term(self):
        parts = [self.power()]
        while self.at("*", "/"):
            if self.next() == "*":
                parts.append(self.power())
            else:
                over = parts[0] if len(parts) == 1 else ["mul"] + parts
                parts = [["div", over, self.power()]]
        return parts[0] if len(parts) == 1 else ["mul"] + parts

    def power(self):
        base = self.item()
        if not self.at("^"):
            return base
        self.place += 1
        if self.at("-"):
            self.place += 1
            return ["pow", base, _less(self.item())]
        return ["pow", base, self.item()]

    def item(self):
        found = self.next()
        if found == "(":
            inside = self.sum()
            self.take(")")
            return _Bracketed(inside if isinstance(inside, list) else ["", inside])
        if isinstance(found, tuple):
            if not self.at("("):
                return found[1]
            self.place += 1
            parts = [self.side()]
            while self.at(","):
                self.place += 1
                parts.append(self.side())
            self.take(")")
            return [found[1]] + parts
        if isinstance(found, str):
            raise Unreadable("%r is not where it should be in: %s" % (found, self.text))
        return found

    def side(self):
        """What is inside a function's brackets, or a side of an equation."""
        return _plain(self.sum())

    def equation(self):
        """An equation, and whether it is written with ≈."""
        left = self.side()
        near = self.at("≈")
        self.take("≈" if near else "=")
        return ["eq", left, self.side()], near

    def end(self):
        self.take("")


def _less(term):
    """−1 times a term as the app reads one that is typed."""
    if isinstance(term, int):
        return -term
    if isinstance(term, _Bracketed) or term[0] not in ("mul", "decimal"):
        return ["mul", -1, term]
    if term[0] == "decimal":
        return ["decimal", -term[1], term[2]]
    first = term[1]
    if isinstance(first, int) or isinstance(first, list) and first[0] == "decimal":
        return ["mul", _less(first)] + term[2:]
    return ["mul", -1] + term[1:]


def _plain(found):
    """A structure read, as plain lists with no mark of its brackets."""
    if not isinstance(found, list):
        return found
    if found[0] == "":
        return _plain(found[1])
    return [found[0]] + [_plain(part) for part in found[1:]]


def read(text):
    """The structure of an expression, as `x + 1`."""
    reader = _Reader(text)
    found = reader.side()
    reader.end()
    return found


def question(text):
    """The equation and the name it is solved for of `ln(x) = 2 ; x`."""
    asked, _, name = text.rpartition(";")
    reader = _Reader(asked)
    found, near = reader.equation()
    reader.end()
    if near or not name.strip().isidentifier():
        raise Unreadable("no equation and a name: %s" % text)
    return found, name.strip()


# How tightly the text of a part holds together: a sum or a minus before a
# term, a product or a quotient, a power, and one item.
SUM, TERM, POWER, ITEM = range(4)


def _negative(part):
    return isinstance(part, int) and part < 0 or isinstance(part, list) and part[0] == "decimal" and part[1] < 0


def _is(part, *heads):
    return isinstance(part, list) and part[0] in heads


def _within(part, level):
    """The text of a part, in brackets where it holds less tightly than `level`."""
    text, own = _written(part)
    return text if own >= level else "(%s)" % text


def _product(factors):
    """A product whose first factor is no number below 0. A product in a
    product, and a quotient but as the first factor, are in brackets."""
    first = _within(factors[0], ITEM if _is(factors[0], "mul") else TERM)
    return "*".join([first] + [_within(part, POWER) for part in factors[1:]])


def _number(value, places=0):
    digits = str(abs(value)).rjust(places + 1, "0")
    text = digits if places == 0 else digits[:-places] + "." + digits[-places:]
    return ("-" + text, SUM) if value < 0 else (text, ITEM)


def _negated(first, rest):
    """The text of the product of a number below 0 and what is after it."""
    counted = isinstance(rest[0], int) and rest[0] >= 0 or _is(rest[0], "decimal") and rest[0][1] >= 0
    if first != -1 or counted:
        return "-" + _product([_less(first)] + rest)
    if len(rest) > 1:
        return "-" + _product(rest)
    return "-" + _within(rest[0], ITEM if _is(rest[0], "mul") else TERM)


def _written(part):
    """The text of a structure and how tightly it holds together."""
    if isinstance(part, int):
        return _number(part)
    if isinstance(part, str):
        return part, ITEM
    head, parts = part[0], part[1:]
    if head == "constant":
        return SIGNS[parts[0]], ITEM
    if head == "decimal" and parts[1] >= 0:
        text, level = _number(*parts)
        # One of no places has its point, or it would be read as a whole number.
        return text if parts[1] else text + ".", level
    if head == "add":
        text = _within(parts[0], TERM) if _is(parts[0], "add") else _written(parts[0])[0]
        for item in parts[1:]:
            term = "(%s)" % write(item) if _is(item, "add") else write(item)
            text += " - " + term[1:] if term.startswith("-") else " + " + term
        return text, SUM
    if head == "mul":
        return (_negated(parts[0], parts[1:]), SUM) if _negative(parts[0]) else (_product(parts), TERM)
    if head == "div":
        return "%s/%s" % (_within(parts[0], TERM), _within(parts[1], POWER)), TERM
    if head == "pow":
        exponent = str(parts[1]) if isinstance(parts[1], int) else _within(parts[1], ITEM)
        return "%s^%s" % (_within(parts[0], ITEM), exponent), POWER
    if head in ("matrix", "decimal"):
        raise Unreadable("no text for %s" % part)
    return "%s(%s)" % (head, ", ".join(map(write, parts))), ITEM


def write(part):
    """The text of a structure that is no equation."""
    return _written(part)[0]


def equation(asked):
    """The text of an equation."""
    return "%s = %s" % (write(asked[1]), write(asked[2]))


def reply(replied):
    """The text of a reply in its encoded form, decoded."""
    if "failed" in replied:
        return "! " + replied["failed"]
    form = replied["forms"][0]
    sign = "≈" if form["approximate"] else "="
    solutions = ["%s %s %s" % (write(one[1]), sign, write(one[2])) for one in listed(form["expression"])]
    said = " ; ".join([", ".join(solutions), replied["checked"]] + replied.get("remarks", []))
    where = " and ".join(map(statement, replied.get("only-where", [])))
    return said + ONLY_WHERE + where if where else said


def statement(one):
    """The text of what a reply says its solutions ask of the other names: a statement, or a name."""
    if isinstance(one, str):
        return one
    left = statement(one[1]) if isinstance(one[1], list) and one[1][0] in RELATIONS else write(one[1])
    return "%s %s %s" % (left, RELATIONS[one[0]], write(one[2]))


def _read_statement(text):
    """The statement, or the name, whose text this is."""
    *before, last = _RELATION.split(text)
    if not before:
        return text
    left, sign, *rest = before
    found = [_RELATIONS[sign], read(left), read(last if not rest else rest[0])]
    return [_RELATIONS[rest[1]], found, read(last)] if rest else found


def listed(form):
    """The solutions of a form of solve's, each an equation."""
    return form[1:] if form[0] == "list" else [form]


def read_reply(text):
    """The reply in its encoded form, decoded, whose text this is."""
    if text.startswith("! "):
        return {"version": VERSION, "failed": text[2:]}
    text, *where = text.split(ONLY_WHERE)
    solutions, checked, *remarks = text.split(" ; ")
    reader = _Reader(solutions)
    found = [reader.equation()]
    while reader.at(","):
        reader.place += 1
        found.append(reader.equation())
    reader.end()
    if len({near for _, near in found}) != 1:
        raise Unreadable("= and ≈ in one reply: " + text)
    form = found[0][0] if len(found) == 1 else ["list"] + [one for one, _ in found]
    replied = {"version": VERSION, "forms": [{"expression": form, "approximate": found[0][1]}], "checked": checked}
    if remarks:
        replied["remarks"] = remarks
    if where:
        replied["only-where"] = [_read_statement(one) for one in where[0].split(" and ")]
    return replied


def request(asked, name, version=VERSION):
    """The bytes the bridge is sent to solve the equation for the name, in a version of the encoded form."""
    return json.dumps({"version": version, "operation": "solve", "expression": asked, "arguments": [name]},
                      separators=(",", ":"), ensure_ascii=False).encode("utf-8")
