"""Linear equations in several unknowns, drawn at random from a seed: whole numbers, fractions and decimals, roots,
π, e and logarithms, numbers that are 0 and do not look it, letters, functions of a letter and quotients by one, decays
and growths, integrals, sums, products, limits and derivatives, of any
shape up to ten by ten, near half of them with an equation that the others make, or that goes against them. How each is
written is drawn as well: what is on which side, brackets, and terms that cancel. A few are not linear, which solve is
to say it cannot solve.

Each is a kind, a structure in the encoded form and the unknowns in the order they are asked for.

Beside those drawn there is a list (`in_places`): each integral, sum, product, limit and derivative of templates.txt, all
but a few with a letter in them that they do not run over, in seven places of a system.
"""

import json
import os
import random

UNKNOWNS, LETTERS = "xyzwuvpqrs", "abckm"
PI, E = ["constant", "pi"], ["constant", "e"]
# Each 0, by no rule for sums and products alone: tan⁻¹ 1 + tan⁻¹ 2 + tan⁻¹ 3 is π.
ZEROS = (["add", ["atan", 1], ["atan", 2], ["atan", 3], ["mul", -1, PI]],
         ["add", ["pow", ["sin", 1], 2], ["pow", ["cos", 1], 2], -1],
         ["add", ["ln", 12], ["mul", -2, ["ln", 2]], ["mul", -1, ["ln", 3]]],
         ["add", ["sqrt", ["add", 5, ["mul", 2, ["sqrt", 6]]]], ["mul", -1, ["sqrt", 2]], ["mul", -1, ["sqrt", 3]]],
         ["add", ["mul", 2, ["sin", 1], ["cos", 1]], ["mul", -1, ["sin", 2]]])
# The kinds and how many of each there are to one of the last.
KINDS = (("whole numbers", 6), ("fractions", 3), ("roots", 4), ("constants", 4), ("hidden zeros", 3), ("letters", 9),
         ("a letter that decides", 7),
         ("functions of a letter", 4), ("quotients by a letter", 4), ("large", 2), ("not linear", 2),
         ("templates", 9), ("decays", 6))
INFINITY = ["constant", "infinity"]
TEMPLATES = os.path.join(os.path.dirname(os.path.abspath(__file__)), "templates.txt")
SHARES = 3
MINUS_ONE = ["add", "a", -1]
# Where a template stands, by what it is: the first equation and the second.
PLACES = {
    "T alone": lambda it: (["eq", "x", it], ["eq", "y", "a"]),
    "x/T": lambda it: (["eq", ["div", "x", it], 1], ["eq", "y", 1]),
    "T times x": lambda it: (["eq", ["mul", it, "x"], 1], ["eq", ["add", "x", "y"], "a"]),
    "ln T": lambda it: (["eq", ["add", "x", ["mul", ["ln", it], "y"]], 1], ["eq", ["add", "x", "y"], 2]),
    "T twice": lambda it: (["eq", ["add", "x", ["mul", it, "y"]], 1], ["eq", ["add", "x", "y"], it]),
    "T - 1": lambda it: (["eq", ["mul", ["add", it, -1], "x"], MINUS_ONE], ["eq", "y", ["div", 1, it]]),
    "T beside t": lambda it: (["eq", ["add", "x", "t"], it], ["eq", "y", "t"]),
}


def in_places():
    """Each template of templates.txt in each place, `SHARES` of them at a time, as each process that judges is given one of
    so many in turn: what a template comes to is then worked out by one alone."""
    with open(TEMPLATES, encoding="utf-8") as handle:
        those = [json.loads(line) for line in handle]
    return [(kind, ["system", *place(it)], ["x", "y"]) for start in range(0, len(those), SHARES)
            for kind, place in PLACES.items() for it in those[start:start + SHARES]]


def drawn(seed, count):
    """`count` systems of a seed."""
    draws = random.Random(seed)
    names = [name for name, times in KINDS for _ in range(times)]
    return [_system(draws, draws.choice(names)) for _ in range(count)]


def _whole(draws, most=6):
    return draws.choice([number for number in range(-most, most + 1) if number])


def _over(draws, name, letter):
    """An integral, a sum, a product, a limit or a derivative, with a letter in it or none. What it runs over may be a name
    that is typed beside it as well."""
    letter = letter or draws.randint(1, 4)
    beside, head = ["add", name, letter], draws.choice(("integral", "integral", "sum", "product", "limit", "limit", "side",
                                                        "derivative", "without end"))
    if head == "integral":
        ends = draws.choice(((1, 2), (0, 1), (1, 3), (-2, -1), (1, letter), (0, letter), (letter, ["add", letter, 1]),
                             (letter, ["mul", 2, letter]), (0, ["pow", letter, 2]), (1, ["div", 1, letter])))
        body = draws.choice((["div", 1, name], name, ["mul", letter, name], ["div", 1, beside], ["div", letter, name],
                             ["add", ["pow", name, 2], letter], ["pow", E, name], ["cos", name], ["sqrt", beside],
                             ["div", 1, ["add", ["pow", name, 2], ["pow", letter, 2]]], ["div", name, letter],
                             ["div", 1, ["mul", beside, ["add", name, 1]]], ["div", letter, ["mul", letter, name]],
                             ["div", 1, ["add", 1, ["pow", ["mul", letter, name], 2]]]))
        return ["integral", body, name, *ends]
    if head in ("sum", "product"):
        body = draws.choice((["div", 1, name], ["div", letter, name], beside, ["div", 1, beside], ["pow", letter, name],
                             ["div", name, ["add", name, 1]], ["div", 1, ["mul", name, letter]], ["pow", name, 2]))
        return [head, body, name, 0 if body[0] == "pow" else 1, draws.randint(2, 4)]
    if head == "without end":
        body = draws.choice((["div", 1, ["pow", name, 2]], ["div", letter, ["pow", name, 2]], ["div", 1, ["pow", 2, name]]))
        return ["sum", body, name, 1, INFINITY]
    if head == "side":
        return [draws.choice(("limit-left", "limit-right")), ["div", ["abs", name], name], name, 0]
    if head == "derivative":
        by = letter if isinstance(letter, str) else "a"
        return ["derivative", draws.choice((["pow", by, 3], ["ln", by], ["div", 1, by], ["sin", by], ["mul", 2, by])), by]
    body, target = draws.choice((
        (["div", ["sin", name], name], 0), (["div", ["sin", ["mul", letter, name]], name], 0), (["div", 1, beside], 0),
        (["div", ["sin", name], beside], 0), (["mul", letter, ["div", ["sin", name], name]], 0), (["div", 1, name], letter),
        (["div", ["add", ["pow", name, 2], -1], ["add", name, -1]], 1), (["div", beside, ["add", name, 1]], letter),
        (["pow", ["add", 1, ["div", 1, name]], name], INFINITY), (["div", beside, name], INFINITY),
        (["div", ["add", ["pow", name, 2], -1], ["add", name, -1]], letter), (["div", name, beside], 0),
        (["div", ["add", ["pow", letter, 2], name], beside], 0)))
    return ["limit", body, name, target]


def _within(draws, it, letters):
    """A template, or a larger part with one in it."""
    letter = draws.choice(letters or [3])
    return draws.choice((it, it, it, ["add", 1, it], ["mul", _whole(draws, 3), it], ["add", it, letter], ["div", 1, it],
                         ["div", letter, it], ["ln", it], ["pow", it, 2], ["add", it, -1], ["mul", it, letter],
                         ["div", 1, ["add", it, letter]], ["pow", letter, 0]))


def _decay(base, count, places):
    return ["pow", base, ["decimal", count, places]]


def _decayed(times, by):
    """What is some number, times a decay, whose exponents are put together where both are powers of one number."""
    if times == 0:
        return 0
    if isinstance(times, list) and times[0] == "pow" and times[1] == by[1] and times[2][0] == "decimal":
        return _decay(by[1], times[2][1] + by[2][1], by[2][2]) if times[2][1] + by[2][1] else 1
    return ["mul", _decayed(times[1], by), times[2]] if isinstance(times, list) and times[0] == "mul" else ["mul", times, by]


def _some(draws, kind, unknowns):
    """What the entries of one system are drawn from, where they are to have something in common."""
    letters = draws.sample("abk", draws.randint(0, 3))
    if kind == "templates":
        # A name of its own, one of the letters typed elsewhere, or an unknown.
        names = ["t", *"abk", unknowns[0], unknowns[-1]]
        return [_within(draws, _over(draws, draws.choice(names), draws.choice(letters) if letters and draws.random() < .6 else None),
                        letters) for _ in range(3)] + letters
    if kind == "decays":
        base, places = draws.choice((E, E, E, 2, 10)), draws.randint(1, 4)
        step = draws.randint(1, 9 * 10 ** (places - 1)) * draws.choice((-1, -1, 1))
        counts = [step, 2 * step, 3 * step, draws.randint(1, 9 * 10 ** (places - 1))]
        found = [_decay(base, count, places) for count in counts]
        return found + [["mul", draws.choice(found), draws.choice(letters or [2])]] + letters
    return []


def _entry(draws, kind, some=()):
    """A number, or what has a letter in it."""
    whole = _whole(draws)
    if some:
        return draws.choice((whole, whole, *some))
    if kind == "hidden zeros":
        zero = draws.choice(ZEROS)
        letter = draws.choice("ab")
        return draws.choice((whole, whole, whole, whole, zero, zero, ["add", whole, zero], ["mul", whole, zero], letter,
                             ["add", letter, zero], ["add", ["mul", ["pow", letter, 2], zero], letter, whole]))
    if kind == "fractions":
        return draws.choice((whole, ["div", whole, draws.randint(2, 9)], ["decimal", _whole(draws, 400), draws.randint(1, 2)]))
    if kind == "roots":
        root = draws.choice((["sqrt", 2], ["sqrt", 3], ["sqrt", 6], ["sqrt", 8], ["root", 2, 3], ["sqrt", ["div", 1, 2]],
                             ["sqrt", ["add", 3, ["mul", 2, ["sqrt", 2]]]], ["constant", "i"]))
        return draws.choice((whole, root, ["mul", whole, root], ["add", whole, root]))
    if kind == "constants":
        number = draws.choice((PI, E, ["ln", 2], ["ln", 3], ["ln", 6], ["ln", ["div", 2, 3]], ["pow", E, 2], ["sin", 1],
                               ["log", 2], ["sqrt", PI]))
        return draws.choice((whole, number, ["mul", whole, number], ["add", whole, number], ["div", number, abs(whole)]))
    if kind in ("letters", "a letter that decides"):
        letter = draws.choice(LETTERS[:draws.choice((1, 2, 2, 3))])
        return draws.choice((whole, whole, letter, ["mul", whole, letter], ["add", letter, whole], ["pow", letter, 2],
                             ["mul", -1, letter], ["mul", letter, draws.choice(LETTERS[:2])]))
    if kind == "functions of a letter":
        letter = draws.choice("aab")
        return draws.choice((whole, whole, letter, ["sqrt", letter], ["ln", letter], ["pow", E, letter], ["sin", letter],
                             ["cos", letter], ["abs", letter], ["pow", 2, letter], ["root", letter, 3], ["tan", letter]))
    if kind == "quotients by a letter":
        letter = draws.choice("aabk")
        return draws.choice((whole, letter, ["div", whole, letter], ["div", 1, ["add", letter, whole]],
                             ["div", letter, draws.choice("bk")], ["div", ["add", letter, 1], abs(whole)]))
    return whole


def _times(one, other):
    return 0 if 0 in (one, other) else other if one == 1 else one if other == 1 else ["mul", one, other]


def _plus(*terms):
    terms = [term for term in terms if term != 0]
    return ["add", *terms] if len(terms) > 1 else terms[0] if terms else 0


def _system(draws, kind):
    if kind == "large":
        count = draws.randint(5, 10)
        rows = count + draws.choice((0, 0, 0, -1, 1))
    else:
        count = draws.choice((2, 2, 2, 3, 3, 4))
        rows = max(1, count + draws.choice((0, 0, 0, 0, -1, 1)))
    unknowns = list(UNKNOWNS[:count])
    inside = "letters" if kind == "large" and draws.random() < .3 else kind
    some = _some(draws, kind, unknowns)
    sparse, few = draws.choice((0, .2, .5)), 1 if inside == kind else .1

    def entry():
        if draws.random() < sparse:
            return 0
        return _entry(draws, inside if draws.random() < few else "whole numbers", some)
    # Letters on the right alone are as common as in what the unknowns are times.
    right = "whole numbers" if inside == "letters" and draws.random() < .3 else inside
    lines = [[entry() for _ in unknowns] + [_entry(draws, right, some) if draws.random() < .85 else 0] for _ in range(rows)]
    if len(lines) > 1 and draws.random() < .45 or kind == "a letter that decides" and len(lines) > 1:
        # One that the others make, but for what may be put in the place of one entry.
        first, second = _whole(draws, 3), draws.choice((0, _whole(draws, 3)))
        made = [_plus(_times(first, one), _times(second, other)) for one, other in zip(lines[0], lines[1 if rows > 2 else 0])]
        if kind == "a letter that decides":
            place = draws.randrange(len(made))
            made[place] = _plus(made[place], _entry(draws, kind)) if draws.random() < .5 else _entry(draws, kind)
        elif draws.random() < .4:
            made[-1] = _plus(made[-1], _whole(draws))
        lines[-1] = made
        draws.shuffle(lines)
    if kind == "decays" and len(lines) > 1 and draws.random() < .4:
        # A line that is another, a time later.
        lines[-1] = [_decayed(times, some[0]) for times in lines[0]]
    written = [_equation(draws, line, unknowns) for line in lines]
    if kind == "not linear":
        one, other = draws.sample(unknowns, 2)
        odd = draws.choice((["mul", one, other], ["pow", one, 2], ["div", one, other], ["sqrt", one], ["sin", one],
                            ["abs", other]))
        place = draws.randrange(len(written))
        written[place] = ["eq", _plus(written[place][1], odd), written[place][2]]
    if draws.random() < .3:
        draws.shuffle(unknowns)
    return kind, ["system", *written] if len(written) > 1 else written[0], unknowns


def _equation(draws, line, unknowns):
    terms = [_term(draws, times, name) for times, name in zip(line, unknowns) if times != 0]
    if draws.random() < .3:
        draws.shuffle(terms)
    way, right = draws.random(), line[-1]
    if way < .6 or not terms:
        return ["eq", _plus(*terms), right]
    if way < .75:
        # Some of it on the other side.
        moved = terms.pop()
        return ["eq", _plus(*terms), _plus(right, ["mul", -1, moved])]
    if way < .85:
        # Times a number, in brackets.
        times = _whole(draws, 4)
        return ["eq", _times(times, _plus(*terms, 1)), _times(times, _plus(right, 1))]
    if way < .93:
        # (x + 1)² − x² − 2x − 1 is 0.
        name = draws.choice(unknowns)
        nothing = ["pow", ["add", name, 1], 2], ["mul", -1, ["pow", name, 2]], ["mul", -2, name]
        return ["eq", _plus(*nothing, *terms), _plus(right, 1)]
    return ["eq", right, _plus(*terms)]


def _term(draws, times, name):
    """What an unknown is times, and it: 3x, x·3, x/2 or x + 2x."""
    way = draws.random()
    if isinstance(times, list) and times[0] == "div" and way < .5:
        return ["div", _times(times[1], name), times[2]]
    if isinstance(times, int) and way < .1:
        return ["add", name, _times(times - 1, name)] if times != 1 else name
    return _times(times, name) if way < .9 else _times(name, times)
