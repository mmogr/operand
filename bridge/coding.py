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

VERSION = 3
# How a result was checked, as check.py records it.
CHECKS = ("no", "symbolically", "numerically")
# What a reply may say beside a result, EngineResult.Remark's raw values.
REMARKS = ("real-solutions-only", "every-number-except", "any-whole-number", "any-whole-number-real-solutions-only",
           "any-whole-number-except-zero", "any-whole-number-except-zero-real-solutions-only",
           "not-where-it-divides-by-zero", "not-where-a-root-is-negative",
           "not-where-it-divides-by-zero-or-a-root-is-negative",
           "others-are-not-listed", "others-are-not-listed-and-not-where-it-divides-by-zero")
MAXIMUM_BYTES = 2_000_000
MAXIMUM_DEPTH = 128
MAXIMUM_NODES = 20_000
MAXIMUM_NAME = 32
# The most the Swift reader takes of one decimal (StructureReader.swift).
MAXIMUM_PLACES = 99_999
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
    "div": (2,), "pow": (2,), "root": (2,), "eq": (2,), "lt": (2,), "gt": (2,), "le": (2,), "ge": (2,),
    "define": (2,), "derivative": (2,),
    "sqrt": (1,), "abs": (1,), "factorial": (1,), "degrees": (1,),
    "integral": (2, 4), "sum": (4,), "product": (4,), "limit": (3,), "limit-left": (3,), "limit-right": (3,),
}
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


def result(forms, checked, remark=None):
    """A reply of a result: its forms, each a structure and whether it is
    approximate, how it was checked, one of CHECKS, and what it says beside
    the result, one of REMARKS, if anything."""
    if checked not in CHECKS:
        raise ValueError("not a way of checking: %s" % checked)
    if remark is not None and remark not in REMARKS:
        raise ValueError("not a remark: %s" % remark)
    text = '{"version":%d,"forms":[%s],"checked":"%s"%s}' % (VERSION, ",".join(
        '{"expression":%s,"approximate":%s}' % (encoded_structure(form), "true" if approximate else "false")
        for form, approximate in forms), checked, "" if remark is None else ',"remark":"%s"' % remark)
    return text.encode("utf-8")


def failure(key):
    """A reply of a failure, which names a sentence by its key."""
    return ('{"version":%d,"failed":"%s"}' % (VERSION, key)).encode("utf-8")
