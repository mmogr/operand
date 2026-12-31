"""The encoded form a request and a reply cross in, as
Sources/EngineInterface/EngineCoding.swift documents it, read and written
here as data and never run: JSON in one spelling, with each structure a
whole number, a name, or a list of a head and its children.

A structure read here is plain Python: an int, a `Name`, or a list whose first
item is the head as a string. The reader refuses what the Swift reader
refuses: more than MAXIMUM_BYTES, another version, a float, white space or an
escape, a name outside the alphabet, a head with the wrong count of children,
and a structure past MAXIMUM_DEPTH or MAXIMUM_NODES. One whose decimals have
more than MAXIMUM_PLACES places between them is refused as too large, before
10 is raised to that power. It reads the JSON with the json module, which
builds data and runs nothing, then writes what it read and refuses the bytes
unless they are what it would write.
"""

import json

from . import remarks

VERSION = 5
# How a result was checked, as check.py records it.
CHECKS = ("no", "symbolically", "numerically")
MAXIMUM_BYTES = 2_000_000
MAXIMUM_DEPTH = 128
MAXIMUM_NODES = 20_000
MAXIMUM_NAME = 32
# The most the Swift reader takes of one decimal (StructureReader.swift).
MAXIMUM_PLACES = 99_999
# The most statements a condition on a result has (Condition.swift).
MAXIMUM_STATEMENTS = 3
# The identifiers of the operation table, OperationID's raw values.
# bridge/tests/test_fixture.py holds them to the table's, through the worked
# examples of fixtures/expressions.json.
OPERATIONS = ("simplify", "expand", "factor", "partial-fractions", "solve", "differentiate", "integrate", "limit",
              "sum", "product", "series", "substitute", "approximate", "determinant", "inverse", "transpose",
              "eigenvalues", "row-reduce")
CONSTANTS = ("pi", "e", "i", "infinity", "whole-number")
# Each head and the counts of children it takes, as Head.takes holds them.
HEADS = {
    "add": range(2, MAXIMUM_NODES + 1), "mul": range(2, MAXIMUM_NODES + 1),
    "list": range(2, MAXIMUM_NODES + 1), "tuple": range(2, MAXIMUM_NODES + 1),
    "system": range(2, MAXIMUM_NODES + 1),
    "div": (2,), "pow": (2,), "root": (2,), "eq": (2,), "lt": (2,), "gt": (2,), "le": (2,), "ge": (2,),
    "define": (2,), "derivative": (2,),
    "sqrt": (1,), "abs": (1,), "factorial": (1,), "degrees": (1,),
    "integral": (2, 4), "sum": (4,), "product": (4,), "limit": (3,), "limit-left": (3,), "limit-right": (3,),
}
# The relations of a statement: an inequality's heads, and that two things are
# not equal, which is a head of a statement alone.
INEQUALITIES = ("lt", "gt", "le", "ge")
NOT_EQUAL = "ne"
# The heads that no side of a statement has in it.
_NOT_IN_A_SIDE = INEQUALITIES + (NOT_EQUAL, "eq", "define", "list", "tuple", "system", "matrix")
# Python refuses to turn more digits than this into an int at once.
_CHUNK = 4000


class Refused(Exception):
    """Bytes that are not the encoded form, or a structure it cannot hold, and
    the key of the sentence that says so."""

    def __init__(self, why, key="could-not-do-this"):
        super().__init__(why)
        self.key = key


class Name(str):
    """A name of the encoded form, told apart from a head, which is a str."""


def is_name(text):
    """Whether `text` is 1 to MAXIMUM_NAME letters of the alphabet Name.swift
    holds: a to z, A to Z, and Greek less π, Π and Σ."""
    def letter(code):
        return (0x41 <= code <= 0x5A or 0x61 <= code <= 0x7A or 0x391 <= code <= 0x39F or code == 0x3A1
                or 0x3A4 <= code <= 0x3A9 or 0x3B1 <= code <= 0x3BF or 0x3C1 <= code <= 0x3C9)
    return 1 <= len(text) <= MAXIMUM_NAME and all(letter(ord(character)) for character in text)


def whole(digits):
    """The int a run of digits, with a sign, writes, however long."""
    negative = digits.startswith("-")
    digits = digits[1:] if negative else digits
    if not digits or not digits.isdigit() or not digits.isascii():
        raise Refused("not a whole number")
    value = 0
    for start in range(0, len(digits), _CHUNK):
        part = digits[start:start + _CHUNK]
        value = value * 10 ** len(part) + int(part)
    return -value if negative else value


def digits(value):
    """The decimal digits of an int, with `-` before a negative one, however
    long."""
    if value < 0:
        return "-" + digits(-value)
    if value < 10 ** _CHUNK:
        return str(value)
    # About half its count of digits: log10(2) is 0.30103.
    half = value.bit_length() * 30103 // 100000 // 2
    high, low = divmod(value, 10 ** half)
    return digits(high) + digits(low).rjust(half, "0")


def _refuse_float(text):
    raise Refused("a number that is not whole: " + text)


def _load(data):
    if len(data) > MAXIMUM_BYTES:
        raise Refused("more than %d bytes" % MAXIMUM_BYTES)
    try:
        return json.loads(data.decode("utf-8"), parse_int=whole, parse_float=_refuse_float,
                          parse_constant=_refuse_float)
    except (ValueError, RecursionError) as error:
        raise Refused(str(error)) from None


def structure(value):
    """The structure a decoded JSON value is, checked against the form, with
    names made `Name`s. Walked with a list of its own."""
    root = [value]
    pending = [(root, 0, 1)]
    count = places = 0
    while pending:
        holder, index, depth = pending.pop()
        item = holder[index]
        count += 1
        if count > MAXIMUM_NODES or depth > MAXIMUM_DEPTH:
            raise Refused("past the bounds")
        if isinstance(item, bool):
            raise Refused("a flag where a structure goes")
        if isinstance(item, int):
            continue
        if isinstance(item, str):
            if not is_name(item):
                raise Refused("not a name: " + item)
            holder[index] = Name(item)
            continue
        if not isinstance(item, list) or not item or not isinstance(item[0], str):
            raise Refused("not a structure")
        head, children = item[0], item[1:]
        if head == "constant":
            if children not in [[name] for name in CONSTANTS]:
                raise Refused("not a constant")
        elif head == "decimal":
            if len(children) != 2 or not all(type(c) is int for c in children) or children[1] < 0:
                raise Refused("not a decimal")
            places += children[1]
            if places > MAXIMUM_PLACES:
                raise Refused("decimals of too many places", "too-large")
        elif head == "matrix":
            if not children or not all(isinstance(row, list) and row for row in children) or \
                    len({len(row) for row in children}) != 1:
                raise Refused("not a matrix")
            pending += [(row, column, depth + 2) for row in children for column in range(len(row))]
        else:
            if head in HEADS:
                if len(children) not in HEADS[head]:
                    raise Refused("the wrong count of children for " + head)
            elif not is_name(head) or not children:
                raise Refused("not a head or a function: " + head)
            pending += [(item, column, depth + 1) for column in range(1, len(item))]
    return root[0]


def holds(value, constant):
    """Whether a structure holds the constant named `constant`."""
    pending = [value]
    while pending:
        item = pending.pop()
        if isinstance(item, list):
            if item[0] == "constant":
                if item[1] == constant:
                    return True
            else:
                pending += [entry for part in item[1:] for entry in (part if item[0] == "matrix" else [part])]
    return False


def write(value, out):
    """Appends the encoded form of a structure to the list of str `out`."""
    pending = [value]
    while pending:
        item = pending.pop()
        if isinstance(item, str) and not isinstance(item, Name):
            out.append(item)
        elif isinstance(item, Name):
            out.append('"%s"' % item)
        elif isinstance(item, int):
            out.append(digits(item))
        else:
            head = item[0]
            parts = ['"%s"' % head]
            if head == "matrix":
                for row in item[1:]:
                    parts += [","] + ["["] + sum(([",", entry] for entry in row), [])[1:] + ["]"]
            elif head in ("constant",):
                parts += [",", '"%s"' % item[1]]
            else:
                for child in item[1:]:
                    parts += [",", child]
            pending += reversed(["["] + parts + ["]"])


def encoded_structure(value):
    out = []
    write(value, out)
    return "".join(out)


def request(data):
    """The operation, the expression and the arguments `data` encodes; or,
    for a request for a result's other forms, None, the expression and no
    arguments."""
    found = _load(data)
    if isinstance(found, dict) and list(found) == ["version", "forms"] and found["version"] == VERSION:
        expression = structure(found["forms"])
        if encoded_forms_request(expression) != data:
            raise Refused("not the one spelling")
        return None, expression, []
    if not isinstance(found, dict) or list(found) != ["version", "operation", "expression", "arguments"]:
        raise Refused("not a request")
    if found["version"] != VERSION:
        raise Refused("another version")
    if found["operation"] not in OPERATIONS or not isinstance(found["arguments"], list):
        raise Refused("not a request")
    expression = structure(found["expression"])
    arguments = [structure(argument) for argument in found["arguments"]]
    if encoded_request(found["operation"], expression, arguments) != data:
        raise Refused("not the one spelling")
    return found["operation"], expression, arguments


def encoded_forms_request(expression):
    return ('{"version":%d,"forms":%s}' % (VERSION, encoded_structure(expression))).encode("utf-8")


def encoded_request(operation, expression, arguments):
    text = '{"version":%d,"operation":"%s","expression":%s,"arguments":[%s]}' % (
        VERSION, operation, encoded_structure(expression), ",".join(map(encoded_structure, arguments)))
    return text.encode("utf-8")


def _sides(statement):
    """The sides of a statement, in the order they are written: two, or the three
    of a chain, or ValueError for what is no statement."""
    if not isinstance(statement, list) or len(statement) != 3 or statement[0] not in INEQUALITIES + (NOT_EQUAL,):
        raise ValueError("not a statement: %s" % (statement,))
    relation, left, right = statement
    if isinstance(left, list) and len(left) == 3 and left[0] in INEQUALITIES:
        if not {relation, left[0]} <= {"lt", "le"}:
            raise ValueError("not a chain from its least up: %s" % (statement,))
        return left[1:] + [right]
    return [left, right]


def _encoded_statement(statement):
    """The encoded form of a statement of a condition, or ValueError."""
    try:
        if isinstance(statement, list) and statement[:1] == [NOT_EQUAL] and len(statement) == 3:
            statement = [NOT_EQUAL] + [structure(side) for side in statement[1:]]
        else:
            statement = structure(statement)
    except Refused as refused:
        raise ValueError("not a statement: %s" % refused) from None
    pending, has_name = _sides(statement), False
    while pending:
        part = pending.pop()
        if part == ["constant", "whole-number"]:
            raise ValueError("a statement of any whole number")
        if isinstance(part, list) and part[0] not in ("constant", "decimal"):
            if part[0] in _NOT_IN_A_SIDE:
                raise ValueError("not in a side of a statement: %s" % part[0])
            pending += part[1:]
        has_name = has_name or isinstance(part, str)
    if not has_name:
        raise ValueError("a statement of no name: %s" % (statement,))
    return encoded_structure(statement)


def _encoded_condition(only_where):
    """The encoded form of the condition a result holds under, as
    Sources/EngineInterface/Condition.swift documents it. `only_where` is a list
    of 1 to MAXIMUM_STATEMENTS statements, all of which are to hold, or of the
    names the condition turns on, in the order they are said in. A statement is a
    relation and its two sides, as `["ge", "b", 0]` and `["ne", "a", 0]`, or a
    chain from its least up, as `["le", ["lt", 0, "a"], 1]` for 0 < a ≤ 1. No two
    are the same. Anything else is a mistake of the bridge's, and a ValueError."""
    if all(isinstance(item, str) for item in only_where):
        if not all(map(is_name, only_where)):
            raise ValueError("not names: %s" % (only_where,))
        parts = ['"%s"' % name for name in only_where]
    elif len(only_where) > MAXIMUM_STATEMENTS:
        raise ValueError("more than %d statements" % MAXIMUM_STATEMENTS)
    else:
        parts = [_encoded_statement(statement) for statement in only_where]
    if len(set(parts)) != len(parts):
        raise ValueError("the same twice: %s" % (only_where,))
    return "[%s]" % ",".join(parts)


def result(forms, checked, remark=(), only_where=()):
    """A reply of a result: its forms, each a structure and whether it is
    approximate, how it was checked, one of CHECKS, what it says beside
    the result, a set of the kinds remarks.py lists, and the condition it
    holds under, as `_encoded_condition` takes it, or none."""
    if checked not in CHECKS:
        raise ValueError("not a way of checking: %s" % checked)
    said = ",".join('"%s"' % kind for kind in remarks.in_order(remark))
    text = '{"version":%d,"forms":[%s],"checked":"%s"%s%s}' % (VERSION, ",".join(
        '{"expression":%s,"approximate":%s}' % (encoded_structure(form), "true" if approximate else "false")
        for form, approximate in forms), checked, ',"remarks":[%s]' % said if said else "",
        ',"only-where":' + _encoded_condition(only_where) if only_where else "")
    return text.encode("utf-8")


def failure(key):
    """A reply of a failure, which names a sentence by its key."""
    return ('{"version":%d,"failed":"%s"}' % (VERSION, key)).encode("utf-8")
