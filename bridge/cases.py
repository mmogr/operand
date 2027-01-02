"""An answer in its encoded form, as Sources/EngineInterface/EngineCases.swift
documents it: one case or several, each with where it holds, and whether they
are all there are.

    {"version":6,"cases":[{"where":[["ne","k",2]],"failed":"no-solution"},
     {"where":[["eq","k",2]],"checked":"symbolically","forms":[{"expression":E,"approximate":false}]}]}

A case here is what the JSON of one is, decoded: a dictionary with its keys in
their order, each structure in it as coding.py has one. What an answer may be is
as Sources/EngineInterface/AnswerShape.swift says, and is held here to the same,
whatever is written and whatever is read. An answer that is not is a mistake of the
bridge's, which leaves as a sentence and never as half an answer.

Of the ways to say one thing that are told apart by how they are written, one is
taken. No solution is in a list twice, nor a place in two cases. What is to hold, of
the letters or of a solution's numbers, is in one order, each once (`_in_order`): a
number alone is on the right of a relation, two bounds of one thing are a chain, and
no end is at infinity. The names of `some` are in the order of their letters. What
takes working out is not told: that 2a > 0 is a > 0, that b < a is a > b, that two
cases or two solutions share a value, or which of them is first.

`free`, `where` and `ne` spell names a function may have too, so each is what an answer
has by it only where a function of that name could not be meant: `free` before a whole
number, `where` before a solution and statements about it, and `ne` as one of those.

An operation gives what it works out as it did when an answer was one case: its
forms, what is said beside them (remarks.py) and where they hold. `of_one` says
that as cases do.
"""

from . import coding, remarks
from .coding import INEQUALITIES, NOT_EQUAL, Name, Refused

# The most cases there are, and the most statements a case is under, or a solution's
# numbers are held to.
MOST_CASES, MOST_STATEMENTS = 32, 8
# What a case may say where it lists nothing: how many solutions there are, which is an
# answer and no failure, or that there is no value.
HOW_MANY = ("no-solution", "no-real-solution", "every-number")
SENTENCES = HOW_MANY + ("not-defined",)
# The most a matrix has of rows and of columns (MatrixCells.swift).
MOST_ROWS = 10
_NUMBERS = ("free", "whole-number")
_NOT_IN_A_VALUE = INEQUALITIES + ("eq", "define", "list", "tuple", "system", "matrix", "matrix-of")
_FIRST = ["whole-number", 1]
_IS_NOT_ZERO = [NOT_EQUAL, _FIRST, 0]
# An inequality with its sides turned round.
_TURNED = {"lt": "gt", "gt": "lt", "le": "ge", "ge": "le"}


def unknowns(argument):
    """The names Solve is asked to find, in order, and the rows and columns of the
    one that is a matrix, or None in their place; or None for what asks for none."""
    if isinstance(argument, Name):
        return [argument], None
    if not isinstance(argument, list):
        return None
    if argument[0] == "list" and all(isinstance(item, Name) for item in argument[1:]) \
            and len(set(argument[1:])) == len(argument[1:]):
        return argument[1:], None
    if argument[0] == "matrix-of" and isinstance(argument[1], Name) \
            and all(type(count) is int and 1 <= count <= MOST_ROWS for count in argument[2:]):
        return [argument[1]], tuple(argument[2:])
    return None


def free_names(structure):
    """The names free in a structure, each once, in the order they first appear, as
    Sources/Operations/FreeNames.swift gives them."""
    found, pending = [], [(structure, frozenset())]
    while pending:
        part, bound = pending.pop()
        if isinstance(part, Name):
            if part not in bound and part not in found:
                found.append(part)
        elif isinstance(part, list) and part[0] == "matrix":
            pending += [(entry, bound) for row in reversed(part[1:]) for entry in reversed(row)]
        elif isinstance(part, list) and part[0] not in ("constant", "decimal"):
            children = [(child, bound) for child in part[1:]]
            if part[0] in ("sum", "product", "limit", "limit-left", "limit-right") \
                    or part[0] == "integral" and len(children) == 4:
                variable = {part[2]} if isinstance(part[2], Name) else set()
                children = [(part[1], bound | variable)] + children[2:]
            pending += reversed(children)
    return found


def letters(operation, expression, arguments):
    """The letters of an equation other than what it is solved for, which an answer to it
    may turn on, in the order they first appear. None for any other operation."""
    if operation != "solve" or unknowns(arguments[0]) is None:
        return []
    return [name for name in free_names(expression) if name not in unknowns(arguments[0])[0]]


def of_one(asked, forms, checked, remark=(), only_where=()):
    """The reply to `asked`, an operation, its expression and its arguments, of what the
    operation gives: `forms`, each a structure and whether it is approximate, how they
    were checked, one of coding.CHECKS, what is said beside them, a set of the kinds of
    remarks.py, and where they hold: a list of statements, all of which are to hold, or
    of the names it turns on, or of nothing.

    That any whole number of a family but 0 gives a solution is said of the number, on
    the solution. That a solution is none at some values of the letters is said by its
    remark alone. An equation with another letter in it is given in cases sooner
    (`of_every`), and one that comes here is not said to be all there is. The statements and
    the names are put in their order here, and a solution given twice is given once."""
    remark, only_where = set(remark), list(only_where)
    if remarks.WHOLE_BUT_ZERO in remark:
        forms = [(_held_to_not_zero(form), approximate) for form, approximate in forms]
    forms = [(_each_once(form), approximate) for form, approximate in forms]
    remark -= {remarks.WHOLE, remarks.WHOLE_BUT_ZERO}
    names = sorted({item for item in only_where if isinstance(item, str)})
    where = _in_order([_statement(item) for item in only_where if not isinstance(item, str)])
    if names and where:
        raise ValueError("statements and names together: %s" % (only_where,))
    case = {"where": where + ([["some"] + names] if names else [])} if names or where else {}
    case.update(content(forms, checked, remark))
    return encoded(asked, [case], is_whole=not (letters(*asked) or names or where))


def content(forms, checked, remark):
    """What a case says, but for where it holds, of the forms of its solutions."""
    said = {"checked": checked, "forms": [{"expression": form, "approximate": approximate} for form, approximate in forms]}
    return {**said, "remarks": remarks.in_order(remark)} if remark else said


def of_every(asked, found, is_whole):
    """The reply to `asked` of its cases, whose statements are put in their order here."""
    each = []
    for case in found:
        where = case.get("where", [])
        some = [one for one in where if one[0] == "some"]
        stated = _in_order([_statement(one) for one in where if one[0] != "some"])
        each.append({**case, "where": stated + some} if where else case)
    return encoded(asked, each, is_whole)


def of_several(asked, found, is_whole, checked):
    """The reply to `asked` of the cases `found`, each the statements it holds under, in any order, and what is so there:
    a solution, or the key of a sentence; and how the solutions were checked."""
    said = []
    for where, answer in found:
        case = {"where": where} if where else {}
        case.update({"failed": answer} if isinstance(answer, str) else {
            "checked": checked, "forms": [{"expression": answer, "approximate": _has_a_decimal(answer)}]})
        said.append(case)
    return of_every(asked, said, is_whole)


def where(solution, statements):
    """A solution that is one where some statements of its numbers hold, given in any order."""
    return ["where", solution, *_in_order(statements)] if statements else solution


def _has_a_decimal(answer):
    """Whether a number in it is rounded: one that is exact is written as a fraction."""
    return any(isinstance(part, list) and part[0] == "decimal" for part in _parts(answer))


def of_a_sentence(asked, key):
    """The reply that says `key` of what was asked, whatever its letters are."""
    return encoded(asked, [{"failed": key}], is_whole=not letters(*asked))


def says(operation, key):
    """Whether a failure of the operation by the key is an answer to it."""
    return operation == "solve" and key in SENTENCES


def _each_once(form):
    """The form with no solution in it twice. What is no solution stays, as an eigenvalue that is one twice over."""
    found = []
    for one in _solutions(form):
        if one not in found or not _is_a_solution(one):
            found.append(one)
    return ["list"] + found if len(found) > 1 else found[0]


def _held_to_not_zero(form):
    held = [["where", one, _IS_NOT_ZERO] if _FIRST in _numbers(one) else one for one in _solutions(form)]
    return ["list"] + held if len(held) > 1 else held[0]


def encoded(asked, cases, is_whole=True):
    """The reply of the cases to `asked`, or a ValueError where they are no answer to it, or
    say it in another way than the one that is taken."""
    cases = [_read_case(case) for case in cases]
    _check(cases, is_whole)
    _check_against(asked, cases, is_whole)
    text = '{"version":%d,"cases":[%s]%s}' % (
        coding.VERSION, ",".join(map(_written, cases)), "" if is_whole else ',"others":"not-given"')
    return text.encode("utf-8")


def decoded(asked, data):
    """The cases of a reply to `asked`, and whether they are all there are, or Refused for
    bytes that are not the encoded form of an answer to it. The bridge reads no reply. This
    is for its tests, which hold it to take what the app takes, and to be what `encoded`
    writes (tests/test_fixture.py), and read each reply by it (tests/replies.py)."""
    found = coding.load(data)
    if not isinstance(found, dict) or list(found) not in (["version", "cases"], ["version", "cases", "others"]):
        raise Refused("not an answer")
    if not isinstance(found["cases"], list) or found.get("others", "not-given") != "not-given":
        raise Refused("not cases")
    is_whole = "others" not in found
    try:
        if encoded(asked, found["cases"], is_whole) != data:
            raise Refused("not the one spelling")
    except ValueError as wrong:
        raise Refused(str(wrong)) from None
    return found["cases"], is_whole


def _written(case):
    parts = []
    if "where" in case:
        parts.append('"where":[%s]' % ",".join(
            '["some",%s]' % ",".join('"%s"' % name for name in item[1:]) if item[0] == "some"
            else coding.encoded_structure(item) for item in case["where"]))
    if "failed" in case:
        parts.append('"failed":"%s"' % case["failed"])
    else:
        parts.append('"checked":"%s"' % case["checked"])
        parts.append('"forms":[%s]' % ",".join('{"expression":%s,"approximate":%s}' % (
            coding.encoded_structure(form["expression"]), "true" if form["approximate"] else "false")
            for form in case["forms"]))
        if "remarks" in case:
            parts.append('"remarks":[%s]' % ",".join('"%s"' % kind for kind in case["remarks"]))
    return "{%s}" % ",".join(parts)


def _read_case(case):
    """A case with each structure in it read as coding.py reads one, or a ValueError where it
    has another key than a case has, or a value that is none of its."""
    keys = [key for key in case if key != "where"] if isinstance(case, dict) else None
    if keys not in (["failed"], ["checked", "forms"], ["checked", "forms", "remarks"]):
        raise ValueError("not a case: %s" % (case,))
    read = dict(case)
    if "where" in case:
        read["where"] = _read_where(case["where"])
    if keys == ["failed"]:
        if case["failed"] not in SENTENCES:
            raise ValueError("not a sentence of a case: %s" % (case["failed"],))
        return read
    if case["checked"] not in coding.CHECKS:
        raise ValueError("not a way of checking: %s" % (case["checked"],))
    forms = case["forms"]
    if not isinstance(forms, list) or not forms or not all(
            isinstance(form, dict) and list(form) == ["expression", "approximate"]
            and isinstance(form["approximate"], bool) for form in forms):
        raise ValueError("not forms: %s" % (forms,))
    read["forms"] = [{"expression": _structure(form["expression"]), "approximate": form["approximate"]} for form in forms]
    if "remarks" in case:
        said = case["remarks"]
        if not isinstance(said, list) or not said or remarks.in_order(said) != said:
            raise ValueError("not remarks: %s" % (said,))
    return read


def _structure(value):
    try:
        return coding.structure(value, of_an_answer=True)
    except Refused as refused:
        raise ValueError(str(refused)) from None


def _read_where(where):
    """Where a case holds, read: 1 to MOST_STATEMENTS statements in their order, and then
    the names it holds only for some values of, in theirs."""
    if not isinstance(where, list) or not where or not all(isinstance(item, list) and item for item in where):
        raise ValueError("not where a case holds: %s" % (where,))
    read = [["some"] + _some(item[1:]) if item[0] == "some" else _statement(item) for item in where]
    statements = [item for item in read if item[0] != "some"]
    if any(item[0] == "some" for item in read[:-1]) or len(statements) > MOST_STATEMENTS \
            or _in_order(statements) != statements:
        raise ValueError("not where a case holds: %s" % (where,))
    return read


def _some(names):
    if not names or not all(isinstance(name, str) and coding.is_name(name) for name in names) \
            or sorted(set(names)) != names:
        raise ValueError("not names: %s" % (names,))
    return [Name(name) for name in names]


def _has_two_the_same(items):
    return any(item in items[:index] for index, item in enumerate(items))


def _statement(value):
    """A statement about letters, read, or a ValueError: a relation and its two sides, or a
    chain from its least up, with a name in each bound of it."""
    statement = _structure(value)
    sides = _sides(statement)
    if sides is None or not all(_is_a_side(side, with_numbers=False) for side in sides) \
            or not all(any(map(free_names, bound[1:])) for bound in _bounds(statement)):
        raise ValueError("not a statement: %s" % (value,))
    return statement


def _bounds(statement):
    """What a statement says as relations of two sides, each with what it is of on its left: the
    two bounds of a chain, or the relation, turned round where a number alone is on its left."""
    sides = _sides(statement)
    if len(sides) == 3:
        low, thing, high = sides
        found = [[_TURNED[statement[1][0]], thing, low], [statement[0], thing, high]]
    else:
        found = [statement]
    return [[_TURNED.get(relation, relation), right, left] if _is_a_number(left) and not _is_a_number(right)
            else [relation, left, right] for relation, left, right in found]


def _is_a_number(side):
    """Whether a side is a number alone: nothing in it is a letter, or a number left free."""
    return not free_names(side) and not _numbers(side)


def _in_order(statements):
    """What the statements say, each thing once, in the one order it is written in: what is equal,
    then the inequalities, then what is not equal, each by the text of what it is of, and of one
    thing what a number bounds first. The first bound of a thing from below and its first from
    above are a chain, and so are the next two."""
    bounds, chains = [], []
    for bound in sorted((bound for one in statements for bound in _bounds(one)), key=_place):
        if bound not in bounds:
            bounds.append(bound)
    for low in [bound for bound in bounds if bound[0] in ("gt", "ge")]:
        high = next((bound for bound in bounds if bound[0] in ("lt", "le") and bound[1] == low[1]), None)
        if high:
            bounds.remove(low)
            bounds.remove(high)
            chains.append([high[0], [_TURNED[low[0]], low[2], low[1]], high[2]])
    return sorted(bounds + chains, key=_place)


def _place(statement):
    """What a statement is put in its order by, as Sources/EngineInterface/ConditionOrder.swift has it."""
    sides = _sides(statement)
    kind = 0 if statement[0] == "eq" else 2 if statement[0] == NOT_EQUAL else 1
    *_, thing, bound = sides
    return kind, coding.encoded_structure(thing), not _is_a_number(bound), coding.encoded_structure(statement)


def _sides(statement):
    """The sides of a statement, in the order they are written: two, or the three of a chain
    from its least up; None for what is no statement."""
    if not isinstance(statement, list) or statement[0] not in INEQUALITIES + (NOT_EQUAL, "eq") or len(statement) != 3:
        return None
    relation, left, right = statement
    if isinstance(left, list) and left[0] in INEQUALITIES:
        return left[1:] + [right] if {relation, left[0]} <= {"lt", "le"} else None
    return [left, right]


def _parts(structure):
    """The structures in one, itself first, in the order they are written."""
    found, pending = [], [structure]
    while pending:
        part = pending.pop()
        found.append(part)
        if isinstance(part, list) and part[0] not in ("constant", "decimal"):
            children = [entry for row in part[1:] for entry in row] if part[0] == "matrix" else part[1:]
            pending += reversed(children)
    return found


def _is_a_value(structure, with_numbers):
    """Whether a structure is an expression alone, with a free or a whole number in it only
    `with_numbers`, each then by its number."""
    for part in _parts(structure):
        if not isinstance(part, list):
            continue
        if part == ["constant", "whole-number"] or part[0] in _NOT_IN_A_VALUE or _is_held(part):
            return False
        if _is_number(part) and not (with_numbers and type(part[1]) is int and part[1] >= 1):
            return False
        if with_numbers and part[0] == "free" and len(part) == 2 and not _is_number(part):
            # A number left free that is none, as ["free", "k"], and not a function.
            return False
    return True


def _is_a_side(structure, with_numbers):
    """The same of a side of a statement or an end of a stretch, in which no function is named as
    another statement is, and which is not infinity."""
    return _is_a_value(structure, with_numbers) and not _is_infinite(structure) and not any(
        isinstance(part, list) and part[0] == NOT_EQUAL for part in _parts(structure))


def _is_infinite(side):
    """Whether a side is written as infinity, or as a sum, a product or a quotient of it."""
    if not isinstance(side, list) or side == ["constant", "infinity"]:
        return isinstance(side, list)
    return any(map(_is_infinite, side[1:] if side[0] in ("add", "mul") else side[1:2] if side[0] == "div" else ()))


def is_solutions_with_numbers(structure):
    """Whether a structure is solutions with a number in them that an answer leaves free."""
    return bool(_numbers(structure)) and all(map(_is_a_solution, _solutions(structure)))


def _is_number(part):
    """Whether a structure is a free or a whole number."""
    return isinstance(part, list) and (part[0] == "whole-number" or part[0] == "free" and len(part) == 2 and type(part[1]) is int)


def _is_held(part):
    """Whether a structure is something and the statements it is held to."""
    return isinstance(part, list) and part[0] == "where" and len(part) > 2 and all(
        isinstance(one, list) and (one[0] in INEQUALITIES + ("eq",) or one[0] == NOT_EQUAL and len(one) == 3)
        for one in part[2:])


def _numbers(structure):
    """The free and whole numbers in a structure, in the order they are written."""
    return [part for part in _parts(structure) if _is_number(part)]


def _solutions(form):
    return form[1:] if isinstance(form, list) and form[0] == "list" else [form]


def _alone(solution):
    """A solution without what its numbers are held to, and that."""
    if _is_held(solution):
        return solution[1], solution[2:]
    return solution, []


def _solved(alone):
    """Each unknown a solution gives, each once, with the values it is given by, and whether
    it is equal to the one there is; None for what is no solution."""
    if not isinstance(alone, list):
        return None
    if alone[0] == "system":
        found = [_solved(item) if isinstance(item, list) and item[0] == "eq" else None for item in alone[1:]]
        if None in found or _has_two_the_same([one[0][0] for one in found]):
            return None
        return [one[0] for one in found]
    sides = _sides(alone)
    if alone[0] == NOT_EQUAL or sides is None:
        return None
    name, values = sides[len(sides) - 2], sides[:len(sides) - 2] + sides[-1:]
    cells = [entry for row in values[0][1:] for entry in row] \
        if alone[0] == "eq" and isinstance(values[0], list) and values[0][0] == "matrix" else values
    # An end of a stretch is a side of a relation.
    stands = _is_a_value if alone[0] == "eq" else _is_a_side
    if not isinstance(name, Name) or not all(stands(cell, with_numbers=True) for cell in cells):
        return None
    return [(name, values, alone[0] == "eq")]


def _is_a_solution(solution):
    """Whether it is a solution of some unknowns, its numbers counted from 1 in the order they
    are first used, each kind apart, and held only to what is said of one that is in it."""
    alone, held = _alone(solution)
    if _solved(alone) is None:
        return False
    numbers, last = [], dict.fromkeys(_NUMBERS, 0)
    for number in _numbers(alone):
        if number not in numbers:
            last[number[0]] += 1
            if number[1] != last[number[0]]:
                return False
            numbers.append(number)
    for statement in held:
        sides = _sides(statement)
        # A number equal to something is written as that in the solution.
        if sides is None or statement[0] == "eq" or not all(_is_a_side(side, with_numbers=True) for side in sides):
            return False
        said = [[number for side in bound[1:] for number in _numbers(side)] for bound in _bounds(statement)]
        if not all(said) or any(number not in numbers for bound in said for number in bound):
            return False
    return len(held) <= MOST_STATEMENTS and _in_order(held) == held


def _is_of_solve_alone(form):
    """Whether only an answer to Solve may be the form: it has a number left free, or
    unknowns that hold together."""
    return any(isinstance(part, list) and part[0] == "system" or _is_number(part) or _is_held(part) for part in _parts(form))


def _check(cases, is_whole):
    """A ValueError where the cases are no answer to anything, or say one in another way than the
    one that is taken."""
    places = [case["where"] for case in cases if "where" in case]
    if not 1 <= len(cases) <= MOST_CASES:
        raise ValueError("%d cases" % len(cases))
    if len(cases) > 1 and len(places) < len(cases):
        raise ValueError("a case that holds always, beside another")
    if _has_two_the_same(places):
        raise ValueError("one place twice")
    if is_whole and (len(places) == 1 or any(item[0] == "some" for place in places for item in place)):
        raise ValueError("some places are left out, and it is not said")
    for case in cases:
        for form in case.get("forms", ()):
            form = form["expression"]
            if ["constant", "whole-number"] in _parts(form) \
                    or _is_of_solve_alone(form) and not all(map(_is_a_solution, _solutions(form))):
                raise ValueError("not a form of an answer: %s" % (form,))
            if _each_once(form) != form:
                raise ValueError("a solution twice: %s" % (form,))


def _check_against(asked, cases, is_whole):
    """A ValueError where the cases are no answer to what was asked."""
    operation, expression, arguments = asked
    if operation is None:
        # The other forms of a result: of one case, which holds always.
        if len(cases) > 1 or not is_whole or list(cases[0]) != ["checked", "forms"]:
            raise ValueError("not other forms")
        return
    of_solve = unknowns(arguments[0]) if operation == "solve" else ([], None)
    if of_solve is None:
        raise ValueError("nothing to solve for: %s" % (arguments,))
    held = {name for part in [expression, *arguments] for name in free_names(part)} - set(of_solve[0])
    for case in cases:
        where = case.get("where", [])
        if not {name for item in where for part in item[1:] for name in free_names(part)} <= held:
            raise ValueError("a case of a letter that is not in what was asked: %s" % (where,))
        if operation != "solve":
            if "failed" in case and not (where and case["failed"] == "not-defined") \
                    or any(_is_of_solve_alone(form["expression"]) for form in case.get("forms", ())):
                raise ValueError("an answer to Solve alone: %s" % (case,))
            continue
        if case.get("failed") == "every-number" and of_solve[1]:
            raise ValueError("every number, of a matrix")
        if remarks.OF_SOME_VALUES & set(case.get("remarks", ())) and letters(*asked) and is_whole:
            raise ValueError("a solution that is none at some values, and it is not said that others are left out")
        for form in case.get("forms", ()):
            if not all(_solves(solution, *of_solve) for solution in _solutions(form["expression"])):
                raise ValueError("not solutions for %s: %s" % (of_solve[0], form["expression"]))


def _solves(solution, names, size):
    """Whether it is a solution of the unknowns, in their order."""
    alone, held = _alone(solution)
    solved = _solved(alone)
    if not _is_a_solution(solution) or [name for name, *_ in solved] != names:
        return False
    values = [value for _, given, _ in solved for value in given]
    if any(name in names for value in values for name in free_names(value)):
        return False
    matrices = [value for value in values if isinstance(value, list) and value[0] == "matrix"]
    cells = [entry for value in values for entry in (
        [cell for row in value[1:] for cell in row] if value in matrices else [value])]
    # Where every unknown is any number at all, that is said by a sentence, but of a matrix, which
    # is none, and where one alone is held to something, by its stretches.
    if size is None and all(is_equal for *_, is_equal in solved) and all(_is_number(cell) and cell[0] == "free" for cell in cells) \
            and not _has_two_the_same(cells) and not (held and len(cells) > 1):
        return False
    if size is None:
        return not matrices
    return len(matrices) == 1 and (len(matrices[0]) - 1, len(matrices[0][1])) == size
