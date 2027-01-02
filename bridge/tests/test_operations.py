"""Simplify, partial fractions, series and substitute, past their worked
examples: what each gives, what each refuses, and the key each says it by. And
what every operation makes of a line with an odd root in it, held to the line as
the app reads it."""

import json
import unittest

import sympy

from bridge import build, coding, operations, rows, templates
from bridge.tests import patch, replies
from bridge.tests.test_coding import request


def exact(structure):
    return ('{"version":6,"forms":[{"expression":%s,"approximate":false}],"checked":"no"}'
            % structure).encode("utf-8")


def ratio(part):
    """The fraction a structure of whole numbers and decimals is: one, one over another, their sum or product."""
    if isinstance(part, int):
        return sympy.Rational(part)
    if part[0] == "decimal":
        return sympy.Rational(part[1], 10 ** part[2])
    numbers = [ratio(each) for each in part[1:]]
    return numbers[0] / numbers[1] if part[0] == "div" else sum(numbers) if part[0] == "add" else sympy.prod(numbers)


class Draws:
    """Whole numbers drawn one after another from a seed, the same every time."""

    def __init__(self, seed):
        self.state = seed

    def below(self, count):
        self.state = (self.state * 6364136223846793005 + 1442695040888963407) % 2 ** 64
        return (self.state >> 33) % count

    def choice(self, items):
        return items[self.below(len(items))]


def names(part):
    """The names in a structure."""
    if isinstance(part, list) and part[0] != "constant":
        return set().union(*map(names, part[1:]))
    return {part} if isinstance(part, str) else set()


def value(part, at):
    """The value of a structure as the app reads it, where each name is the number `at` has for it, by
    Python's own complex numbers and none of the bridge: a power to a fraction whose denominator is odd, of a
    real number below 0, is the real power, and any other the principal one."""
    if isinstance(part, (int, str)):
        return complex(at[part] if isinstance(part, str) else part)
    head, parts = part[0], part[1:]
    if head == "constant":
        return complex(sympy.N({"i": sympy.I, "pi": sympy.pi, "e": sympy.E}[parts[0]]))
    if head == "decimal":
        return complex(parts[0] / 10 ** parts[1])
    if head in ("sqrt", "root", "pow"):
        base = value(parts[0], at)
        if head == "pow" and set(at) & names(parts[1]):
            return base ** value(parts[1], at)
        exponent = sympy.S.Half if head == "sqrt" else ratio(parts[1]) if head == "pow" else 1 / ratio(parts[1])
        if abs(base.imag) <= 1e-12 * abs(base):
            # A number that is real but for rounding is real, and is on the upper side of the cut.
            base = complex(base.real, 0.0)
            if base.real < 0 and exponent.q % 2:
                return complex((-1) ** int(exponent.p) * abs(base) ** float(exponent))
        return base ** float(exponent)
    values = [value(each, at) for each in parts]
    functions = {"exp": sympy.exp, "abs": sympy.Abs, "ln": sympy.log, "asinh": sympy.asinh,
                 "asin": sympy.asin, "atan": sympy.atan, "sin": sympy.sin, "cos": sympy.cos, "tan": sympy.tan,
                 "sinh": sympy.sinh, "cosh": sympy.cosh, "tanh": sympy.tanh, "atanh": sympy.atanh}
    if head not in ("div", "add", "mul"):
        return complex(sympy.N(functions[head](values[0])))
    if head == "div":
        return values[0] / values[1]
    return sum(values) if head == "add" else complex(sympy.prod(values))


def slope(line, at, name):
    """The slope of a structure by a name where each name is the number `at` has for it, by a difference of
    its values (`value`) either side."""
    step = 1e-6
    above, below = ({**at, name: at[name] + way * step} for way in (1, -1))
    return (value(line, above) - value(line, below)) / (2 * step)


def put(line, name, replacement):
    """A structure with another in place of a name."""
    if isinstance(line, list):
        return [line[0]] + [put(part, name, replacement) for part in line[1:]]
    return replacement if line == name else line


def asked(operation, line, arguments=""):
    """The reply to an operation on a structure, read: its forms and all it says beside them. With no
    operation, the reply to a request for the other forms of the structure."""
    written = json.dumps(line, separators=(",", ":"))
    if operation is None:
        return json.loads(replies.reply(('{"version":6,"forms":%s}' % written).encode("utf-8")))
    return json.loads(replies.reply(request(written, operation, arguments)))


def drawn(seed, count):
    """Products, quotients and powers of odd and even roots of a and b, drawn from a seed."""
    draw = Draws(seed)

    def power():
        under = draw.choice(["a", "a", "b", ["mul", "a", "b"], ["pow", "a", 2], ["mul", -8, "a"]])
        index = 2 + draw.below(6)
        inner = draw.choice([under, under, ["root", under, 2 + draw.below(4)]])
        fraction = ["div", draw.choice([n for n in range(1, 9) if n % index]), index]
        return draw.choice([["root", inner, index], ["sqrt", inner], ["pow", ["root", inner, index], 2 + draw.below(4)],
                            ["pow", inner, fraction]])

    def product():
        return ["mul"] + [draw.choice([power(), power(), "a", ["pow", "b", 2], 3]) for _ in range(2 + draw.below(2))]
    return [draw.choice([product(), ["div", product(), product()], ["pow", product(), ["div", 2, 3]]])
            for _ in range(count)]


# Each name above 0 and below it, in turn and together.
BOTH_SIDES = [{"a": a, "b": b} for a, b in ((0.37, 1.3), (-0.37, 1.3), (1.9, -1.3), (-1.9, -1.3))]


class SimplifyTests(unittest.TestCase):
    def simplified(self, line):
        reply = asked("simplify", line)
        # What is said of how it was checked is of an integral in it alone.
        self.assertEqual(reply.get("checked"), "symbolically" if "integral" in str(line) else "no", reply)
        return reply["forms"][0]["expression"]

    def test_an_odd_root_is_joined_with_no_power_that_would_be_read_otherwise(self):
        third, sixth, half = ["root", "a", 3], ["root", "a", 6], ["sqrt", "a"]
        # SymPy has √a, ⁶√a, a^(1/6) and a^(5/6) for these, none of which is the line where a is below 0.
        for line, stays in ((["mul", third, sixth], ["mul", sixth, third]),
                            (["sqrt", third], ["sqrt", third]), (["div", half, third], ["div", half, third]),
                            (["mul", third, half], ["mul", third, half])):
            with self.subTest(line):
                self.assertEqual(self.simplified(line), stays)
        # What is beside them is simplified as it was, and the powers of one odd root are one power.
        self.assertEqual(self.simplified(["add", ["mul", third, sixth], "a", "a"]),
                         ["add", ["mul", sixth, third], ["mul", 2, "a"]])
        beside = ["div", ["add", ["pow", "x", 2], -1], ["add", "x", -1]]
        self.assertEqual(self.simplified(["mul", third, half, beside]), ["mul", third, half, ["add", "x", 1]])
        self.assertEqual(self.simplified(["mul", third, third, third, third, half]),
                         ["mul", half, ["pow", "a", ["div", 4, 3]]])

    def test_powers_that_read_the_same_once_joined_are_joined(self):
        third, half = ["root", "a", 3], ["sqrt", "a"]
        for line, joined in ((["mul", half, half], "a"), (["mul", third, third, third], "a"),
                             (["mul", ["pow", "a", ["div", 1, 2]], ["pow", "a", ["div", 3, 2]]], ["pow", "a", 2]),
                             (["mul", third, ["root", "a", 5]], ["pow", "a", ["div", 8, 15]]),
                             (["mul", third, "a"], ["pow", "a", ["div", 4, 3]]),
                             (["div", "a", third], ["pow", "a", ["div", 2, 3]]),
                             (["mul", ["root", "a", 4], ["root", "a", 4]], half),
                             # ∛(√a) is the principal root where a is below 0, as ⁶√a is: √a is never below 0.
                             (["root", half, 3], ["root", "a", 6]),
                             # The real cube root of a³ is a, and that of a⁶ is a².
                             (["root", ["pow", "a", 3], 3], "a"), (["root", ["pow", "a", 6], 3], ["pow", "a", 2]),
                             (["mul", third, ["root", "b", 3]], ["mul", third, ["root", "b", 3]])):
            with self.subTest(line):
                self.assertEqual(self.simplified(line), joined)

    def test_even_roots_that_come_to_an_odd_one_are_a_whole_power_of_one_root(self):
        sixth = ["root", "a", 6]
        # a^(2/3) and ∛a to SymPy, which the app would read as the real powers.
        self.assertEqual(self.simplified(["mul", ["sqrt", "a"], sixth]), ["pow", sixth, 4])
        self.assertEqual(self.simplified(["mul", sixth, sixth]), ["pow", sixth, 2])
        self.assertEqual(self.simplified(["pow", ["sqrt", "a"], ["div", 2, 3]]), ["pow", sixth, 2])
        self.assertEqual(self.simplified(["div", ["mul", ["root", "a", 3], sixth], ["sqrt", "a"]]),
                         ["div", ["root", "a", 3], ["pow", sixth, 2]])
        # e^(ln a/3) is the principal root, which SymPy writes ∛a.
        self.assertEqual(self.simplified(["exp", ["div", ["ln", "a"], 3]]), ["pow", sixth, 2])

    def test_what_is_never_below_0_and_a_line_of_numbers_have_powers_of_sympys_own(self):
        for above in (["add", ["pow", "a", 2], 1], ["add", ["pow", "a", 2], "a", 1]):
            self.assertEqual(self.simplified(["mul", ["root", above, 3], ["root", above, 6]]), ["sqrt", above])
        self.assertEqual(self.simplified(["mul", ["root", 2, 3], ["root", 2, 6]]), ["sqrt", 2])
        self.assertEqual(self.simplified(["mul", ["root", -8, 3], ["root", 64, 6]]), -4)

    def test_a_sum_or_a_function_under_an_odd_root_is_read_as_a_name_is(self):
        sine = ["sin", "x"]
        for under in (["add", "a", 5], sine):
            with self.subTest(under):
                self.assertEqual(self.simplified(["mul", ["root", under, 3], ["root", under, 5]]),
                                 ["pow", under, ["div", 8, 15]])
                self.assertEqual(self.simplified(["mul", ["root", under, 3], ["root", under, 6]]),
                                 ["mul", ["root", under, 6], ["root", under, 3]])
        self.assertEqual(self.simplified(["pow", ["sqrt", ["add", "a", 5]], ["div", 2, 6]]),
                         ["root", ["add", "a", 5], 6])
        # (⁹√u)³ is ∛u whatever u is, as SymPy has a power: sin x is on both sides of 0, and ln x is not
        # always real.
        for under in (sine, ["ln", "x"], ["div", "x", ["add", "x", 1]]):
            with self.subTest(under):
                self.assertEqual(self.simplified(["pow", ["root", under, 9], 3]), ["root", under, 3])
        self.assertEqual(self.simplified(["pow", ["root", sine, 15], 5]), ["root", sine, 3])
        self.assertEqual(self.simplified(["pow", ["root", ["root", sine, 3], 3], 3]), ["root", sine, 3])
        self.assertEqual(self.simplified(["mul", ["pow", sine, ["div", 1, 9]], ["pow", sine, ["div", 2, 9]]]),
                         ["root", sine, 3])

    def test_odd_roots_of_one_name_are_joined_however_many_names_are_beside_them(self):
        names = ["mul", ["root", "a", 3], ["root", "a", 5], "b", "c", "d", "f"]
        self.assertEqual(self.simplified(names), ["mul", ["pow", "a", ["div", 8, 15]], "b", "c", "d", "f"])
        self.assertEqual(self.simplified(["mul", ["pow", ["root", "a", 9], 3], "b", "c", "d", "f"]),
                         ["mul", ["root", "a", 3], "b", "c", "d", "f"])

    def test_what_a_limit_an_integral_or_a_derivative_in_a_line_came_to_is_read_as_the_line_is(self):
        third, sixth = ["root", "a", 3], ["root", "a", 6]
        for line, simplified in ((["limit", ["root", "x", 3], "x", -8], -2),
                                 (["limit", ["div", ["root", "x", 3], "x"], "x", 0], ["constant", "infinity"]),
                                 (["limit", ["root", "x", 3], "x", "a"], third),
                                 (["limit", ["root", ["add", ["pow", "x", 2], "a"], 3], "x", 1], ["root", ["add", "a", 1], 3]),
                                 (["add", ["limit", ["root", "x", 3], "x", -8], ["mul", third, sixth]],
                                  ["add", ["mul", sixth, third], -2]),
                                 (["mul", third, sixth, ["integral", ["mul", 2, "x"], "x"]],
                                  ["mul", sixth, third, ["pow", "x", 2]]),
                                 (["mul", ["root", "x", 3], ["integral", ["root", "x", 3], "x"]],
                                  ["div", ["mul", 3, ["pow", "x", ["div", 5, 3]]], 4]),
                                 (["mul", ["derivative", ["f", "x"], "x"], ["root", "x", 3], ["root", "x", 6]],
                                  ["mul", ["root", "x", 6], ["root", "x", 3], ["derivative", ["f", "x"], "x"]])):
            with self.subTest(line):
                self.assertEqual(self.simplified(line), simplified)
        # The integral of ∛x from −8 to 0, which SymPy has as 12 times a root of −1.
        between = ["mul", third, ["integral", ["root", "x", 3], "x", -8, 0]]
        self.assertEqual(asked("simplify", between)["forms"][0]["expression"], ["mul", -12, third])
        worked, own = [], templates._worked

        def counted(template, checks):
            worked.append(template)
            return own(template, checks)
        with patch.attribute(templates, "_worked", counted):
            self.simplified(["mul", ["root", "x", 3], ["integral", ["root", "x", 3], "x"]])
        self.assertEqual(len(worked), 1)

    def test_where_sympy_fails_at_a_line_with_an_odd_root_the_result_is_the_line_as_it_is_read(self):
        third, sixth = ["root", "a", 3], ["root", "a", 6]

        def raises(error):
            def raised(*_):
                raise error
            return raised
        for error in (operations.Failed("could-not-do-this"), ValueError("half done"), RecursionError()):
            for operation in operations.EQUAL:
                with self.subTest(error, operation=operation), \
                        patch.entry(operations.OPERATIONS, operation, raises(error)):
                    self.assertEqual(asked(operation, ["mul", third, sixth, "b"])["forms"][0]["expression"],
                                     ["mul", third, sixth, "b"])
                    # A line with no such root says what it said, and so does any other operation.
                    self.assertIn("failed", asked(operation, ["mul", ["sqrt", "a"], "a"]))
        with patch.entry(operations.OPERATIONS, "differentiate", raises(ValueError("half done"))):
            self.assertEqual(asked("differentiate", third, '"a"'), {"version": 6, "failed": "could-not-do-this"})
        # 0 to a power with a name in it, which SymPy writes with its complex infinity, has no writing.
        endless = ["mul", third, sixth, ["pow", 0, ["mul", -1, "a"]]]
        self.assertEqual(self.simplified(endless), endless)
        self.assertEqual(asked("simplify", ["mul", ["sqrt", "a"], endless[3]])["failed"], "not-defined")
        # A sum that came to what has no writing is not given back as it was typed, unworked.
        summed = ["mul", ["sum", ["pow", third, "n"], "n", 0, "m"], sixth]
        self.assertEqual(asked("simplify", summed), {"version": 6, "failed": "could-not-do-this"})
        # A line that was refused is refused as it was.
        self.assertEqual(replies.reply(request('["div",["root","a",3],0]')), coding.failure("not-defined"))

    def test_a_matrix_is_read_entry_by_entry(self):
        third, sixth, fifth = ["root", "a", 3], ["root", "a", 6], ["root", "a", 5]
        joined = ["matrix", [["mul", ["sqrt", "a"], ["sqrt", "a"]], ["mul", third, fifth]]]
        self.assertEqual(self.simplified(joined), ["matrix", ["a", ["pow", "a", ["div", 8, 15]]]])
        self.assertEqual(self.simplified(joined + [[["mul", third, sixth], 1]]),
                         ["matrix", ["a", ["pow", "a", ["div", 8, 15]]], [["mul", sixth, third], 1]])

    def test_lines_drawn_at_random_are_equal_to_what_they_are_simplified_to_on_both_sides_of_0(self):
        changed = 0
        for line in drawn(479, 60):
            answer = self.simplified(line)
            changed += answer != line
            for at in BOTH_SIDES:
                with self.subTest(line, at=at):
                    self.assertAlmostEqual(abs(value(answer, at) / value(line, at) - 1), 0, 9)
        self.assertGreater(changed, 40)

    def test_no_line_is_built_a_second_time_as_it_was_typed(self):
        def refused(_):
            raise AssertionError("built as typed, which empties SymPy's cache")
        with patch.attribute(build, "as_typed", refused):
            self.assertEqual(self.simplified(["mul", ["root", "a", 3], ["root", "a", 6], ["pow", "x", 2]]),
                             ["mul", ["root", "a", 6], ["root", "a", 3], ["pow", "x", 2]])
            self.assertEqual(self.simplified(["div", ["add", ["pow", "x", 2], -1], ["add", "x", -1]]), ["add", "x", 1])


class ReadingTests(unittest.TestCase):
    """Every operation but solve works on a line as the app reads its powers (issue #497)."""

    def given(self, operation, line, arguments=""):
        reply = asked(operation, line, arguments)
        self.assertNotIn("failed", reply, line)
        return reply["forms"][0]["expression"]

    def test_a_power_of_what_has_a_name_in_it_is_built_as_the_app_reads_it(self):
        a, x, third = sympy.Symbol("a"), sympy.Symbol("x"), sympy.Rational(1, 3)
        root, square = coding.structure(["root", "a", 3]), coding.structure(["root", ["pow", "a", 2], 3])
        self.assertEqual(build.build(root), rows.OddRoot(a, 3))
        self.assertEqual(build.build(coding.structure(["pow", "a", ["div", 4, 6]])), rows.OddRoot(a, 3) ** 2)
        self.assertEqual(build.build(coding.structure(["mul", ["root", "a", 3], ["root", "a", 6]])),
                         rows.OddRoot(a, 3) * a ** (third / 2))
        # The odd roots of one thing in a product are one power of one root, and with its whole powers beside
        # them once the whole product is known: SymPy joins those with a power of its own where there is one.
        joined = build.build(coding.structure(["mul", "a", ["root", "a", 3], ["root", "a", 5]]))
        self.assertEqual((joined, build.joined(joined)), (a * rows.OddRoot(a, 15) ** 8, rows.OddRoot(a, 15) ** 23))
        self.assertEqual(build.joined(build.build(coding.structure(["div", "a", ["root", "a", 3]]))),
                         rows.OddRoot(a, 3) ** 2)
        self.assertEqual(build.joined(build.build(coding.structure(["mul", "a", ["root", "a", 3], ["root", "a", 6]]))),
                         rows.OddRoot(a, 3) * a ** (7 * third / 2))
        # With what is shown of it, as it stands, or as SymPy's own power, by what is to work on it.
        self.assertEqual([build.build(square, root=how) for how in (rows.odd_root, rows.OddRoot, None)],
                         [(a ** 2) ** third, rows.OddRoot(a ** 2, 3), (a ** 2) ** third])
        self.assertEqual((build.build(root, root=None), build.as_typed(root).doit()), (a ** third, a ** third))
        asked_of = ("expand", "substitute", "solve", "eigenvalues")
        self.assertEqual([operations.root_for(operation) for operation in asked_of],
                         [rows.odd_root, rows.OddRoot, None, None])
        # A limit, a sum, a product and an integral from one number to another keep SymPy's own powers.
        for template in (["limit", ["root", "x", 3], "x", -8], ["sum", ["root", "x", 3], "x", 1, 3],
                         ["product", ["root", "x", 3], "x", 1, 3], ["integral", ["root", "x", 3], "x", -8, 0]):
            with self.subTest(template):
                self.assertEqual(build.build(coding.structure(template)).args[0], x ** third)
        for template in (["integral", ["root", "x", 3], "x"], ["derivative", ["root", "x", 3], "x"]):
            with self.subTest(template):
                self.assertEqual(build.build(coding.structure(template)).args[0], rows.OddRoot(x, 3))
        # What one came to is read as the app reads it written, and of a number below 0 the root is real.
        self.assertEqual(build.as_read(a ** third * (-sympy.Integer(1)) ** third), -rows.OddRoot(a, 3))
        self.assertEqual(build.build(coding.structure(["root", -8, 3])), -2)

    def test_expand_factor_and_the_forms_of_a_result_join_no_odd_root_with_an_even_one(self):
        third, sixth = ["root", "a", 3], ["root", "a", 6]
        # SymPy has √a for the first, a^(2/3) for the second and ∛a for the third.
        for line, stays in ((["mul", third, sixth], ["mul", sixth, third]),
                            (["mul", ["sqrt", "a"], sixth], ["pow", sixth, 4]),
                            (["pow", ["sqrt", "a"], ["div", 2, 3]], ["pow", sixth, 2]),
                            (["mul", third, ["root", "a", 5]], ["pow", "a", ["div", 8, 15]])):
            for operation in ("expand", "factor"):
                with self.subTest(line, operation=operation):
                    self.assertEqual(self.given(operation, line), stays)
            with self.subTest(line):
                self.assertEqual([form["expression"] for form in asked(None, line)["forms"]], [stays])
        self.assertEqual(self.given("expand", ["pow", ["add", third, 1], 3]),
                         ["add", ["mul", 3, ["pow", "a", ["div", 2, 3]]], ["mul", 3, third], "a", 1])
        self.assertEqual(self.given("factor", ["add", third, ["pow", third, 4]]), ["mul", third, ["add", "a", 1]])

    def test_a_derivative_is_the_slope_of_the_line_as_it_is_read(self):
        third, sixth = ["root", "a", 3], ["root", "a", 6]
        # 1/(2√a) to SymPy, which is the slope of √a.
        self.assertEqual(self.given("differentiate", ["mul", third, sixth], '"a"'),
                         ["div", third, ["mul", 2, ["pow", "a", ["div", 5, 6]]]])
        self.assertEqual(self.given("differentiate", third, '"a"'), ["div", 1, ["mul", 3, ["pow", "a", ["div", 2, 3]]]])
        self.assertEqual(self.given("differentiate", ["mul", "a", ["root", ["add", ["pow", "a", 2], -1], 3]], '"a"'),
                         ["div", ["add", ["mul", 5, ["pow", "a", 2]], -3],
                          ["mul", 3, ["pow", ["add", ["pow", "a", 2], -1], ["div", 2, 3]]]])

    def test_a_line_of_numbers_alone_is_not_given_as_a_root_the_app_reads_as_another_number(self):
        # ½ + (√3/2)i, which SymPy holds as the principal cube root of −1, and the app reads ∛(−1) as −1.
        line = ["pow", ["root", -1, 6], 2]
        for operation in ("simplify", "expand", "factor"):
            with self.subTest(operation):
                self.assertEqual(self.given(operation, line), line)
        reply = asked(None, line)
        self.assertEqual(reply["forms"][0]["expression"], line)
        self.assertTrue(reply["forms"][1]["approximate"])
        self.assertEqual(self.given("simplify", ["mul", ["root", -8, 6], ["root", -8, 6]]), ["mul", 2, line])
        # The real root of a number below 0 is the number it is.
        self.assertEqual(self.given("simplify", ["mul", ["root", -8, 3], ["root", -1, 6]]),
                         ["mul", -2, ["root", -1, 6]])

    def test_substitute_gives_the_line_with_the_value_put_in(self):
        third, sixth = ["root", "a", 3], ["root", "a", 6]
        # 8i to SymPy, which had √a for the line.
        self.assertEqual(self.given("substitute", ["mul", third, sixth], '"a",-64'), ["mul", -8, ["root", -1, 6]])
        self.assertEqual(self.given("substitute", third, '"a",-8'), -2)
        self.assertEqual(self.given("substitute", third, '"a",["mul",-1,["constant","pi"]]'),
                         ["mul", -1, ["root", ["constant", "pi"], 3]])
        self.assertEqual(self.given("substitute", third, '"a",["pow","y",3]'), "y")
        # a² is never below 0, and (√t)² is where t is: what is shown of a name is asked of what is put for it.
        self.assertEqual(self.given("substitute", ["root", ["pow", "a", 2], 3], '"a",["sqrt","t"]'), ["root", "t", 3])
        self.assertEqual(self.given("substitute", ["root", ["pow", "a", 2], 3], '"a",["add","t",1]'),
                         ["root", ["pow", ["add", "t", 1], 2], 3])

    def test_a_value_put_into_an_exponent_or_a_roots_index_is_read_as_the_line_with_it_in(self):
        third = ["div", 1, 3]
        # SymPy has the principal power once the value is in: ½ + (√3/2)i for the first where a is −1.
        for line, arguments, gives in (
                (["pow", "a", "b"], '"b",["div",1,3]', ["root", "a", 3]),
                (["pow", -8, "b"], '"b",["div",1,3]', -2),
                (["add", ["pow", "x", "n"], ["root", "x", 3]], '"n",["div",1,3]', ["mul", 2, ["root", "x", 3]]),
                (["root", "a", "b"], '"b",3', ["root", "a", 3]),
                (["pow", "a", ["add", "b", third]], '"b",["div",1,3]', ["pow", "a", ["div", 2, 3]]),
                (["pow", "a", "b"], '"b",["decimal",2,1]', ["root", "a", 5]),
                (["pow", ["pow", "a", "b"], "b"], '"b",["div",1,3]', ["root", "a", 9]),
                (["pow", "a", "b"], '"b",["div",1,2]', ["sqrt", "a"])):
            with self.subTest(line, arguments=arguments):
                self.assertEqual(self.given("substitute", line, arguments), gives)
        draw = Draws(7497)
        for _ in range(40):
            base = draw.choice(["a", ["mul", -8, "a"], ["add", "a", 1], ["pow", "a", 2]])
            exponent = draw.choice(["n", ["div", "n", 3], ["add", "n", third], ["mul", 2, "n"], ["div", 1, "n"]])
            line = draw.choice([["pow", base, exponent], ["root", base, "n"]])
            line = draw.choice([line, ["mul", line, ["root", "a", 3]], ["add", line, ["sqrt", "a"]]])
            replacement = draw.choice([third, ["div", 2, 3], ["div", 1, 5], 3, ["decimal", 2, 1], ["div", 1, 2], 5])
            answer = self.given("substitute", line, '"n",%s' % json.dumps(replacement, separators=(",", ":")))
            for at in BOTH_SIDES:
                with self.subTest(line, replacement=replacement, at=at):
                    self.assertAlmostEqual(abs(value(answer, at) / value(put(line, "n", replacement), at) - 1), 0, 9)

    def test_an_odd_root_of_what_an_integral_or_a_sum_with_a_name_came_to_is_the_real_root_of_that(self):
        # −12a, of which nothing is asked while it is an integral not yet worked out.
        integral = ["integral", ["mul", "a", ["root", "x", 3]], "x", -8, 0]
        summed = ["sum", ["mul", "a", ["root", ["mul", -1, "n"], 3]], "n", 1, 2]
        for line, comes_to in ((["root", integral, 3], lambda a: -abs(12 * a) ** (1 / 3) * (1 if a > 0 else -1)),
                               (["pow", integral, ["div", 2, 3]], lambda a: abs(12 * a) ** (2 / 3)),
                               (["root", summed, 3], lambda a: -abs(a * (1 + 2 ** (1 / 3))) ** (1 / 3) * (1 if a > 0 else -1))):
            answer = self.given("simplify", line)
            for a in (2.0, -2.0, 0.3):
                with self.subTest(line, a=a):
                    self.assertAlmostEqual(value(answer, {"a": a}), comes_to(a), 9)
        self.assertEqual(self.given("simplify", ["root", ["integral", ["root", "x", 3], "x", -8, 0], 3]),
                         ["mul", -1, ["root", 12, 3]])

    def test_an_odd_root_of_what_is_0_at_every_value_is_worked_on_as_any_other(self):
        x, a = sympy.Symbol("x"), sympy.Symbol("a")
        # Both it and what it is taken from 0 are shown never to be above 0: neither is turned twice.
        self.assertEqual(rows.odd_root(sympy.sqrt(x ** 4) - x ** 2, 3), -(x ** 2 - sympy.sqrt(x ** 4)) ** sympy.Rational(1, 3))
        nothing = ["root", ["add", ["sqrt", ["pow", "x", 4]], ["mul", -1, ["pow", "x", 2]]], 3]
        for operation, arguments in (("simplify", ""), ("expand", ""), ("factor", ""), ("differentiate", '"x"')):
            with self.subTest(operation):
                self.given(operation, nothing, arguments)
        self.given("simplify", ["root", ["add", ["pow", "x", 2], ["mul", -1, ["pow", ["abs", "x"], 2]]], 3])
        self.given("substitute", ["root", ["add", ["abs", "b"], "b"], 15], '"b",["mul",-1,["pow","t",2]]')
        self.given("substitute", ["root", ["add", ["sqrt", ["pow", "a", 2]], "a"], 3], '"a",["mul",-1,["exp","t"]]')
        self.assertEqual(rows.odd_root(-a ** 2, 3), -(a ** 2) ** sympy.Rational(1, 3))

    def test_an_odd_root_of_a_number_whose_sign_sympy_does_not_tell_is_the_real_root_once_it_is(self):
        i = ["constant", "i"]
        # −2, −64 and −4, written with i: SymPy's own power of each is the principal one.
        for line, comes_to in ((["root", ["mul", ["pow", ["add", 1, i], 2], i], 3], ["mul", -1, ["root", 2, 3]]),
                               (["root", ["pow", ["add", 2, ["mul", 2, i]], 4], 3], -4),
                               (["root", ["pow", ["add", 1, ["mul", -1, i]], 4], 5], ["mul", -1, ["pow", 2, ["div", 2, 5]]])):
            for operation in ("simplify", "expand"):
                with self.subTest(line, operation=operation):
                    self.assertEqual(self.given(operation, line), comes_to)
        forms = asked(None, ["root", ["mul", ["pow", ["add", 1, i], 2], i], 3])["forms"]
        self.assertEqual(forms[1]["expression"], ["decimal", -125992104989487316476721060728, 29])

    def test_what_simplify_gives_of_a_line_with_a_root_past_the_square_root_is_held_to_the_line(self):
        # SymPy has ¹²√(−1)·√a·¹²√(1 − eᵇ) for the first, which the line is not where b is above 0.
        twelfth = ["root", ["add", ["exp", "b"], -1], 12]
        self.assertEqual(self.given("simplify", ["mul", ["root", ["root", ["add", ["exp", "b"], -1], 4], 3], ["sqrt", "a"]]),
                         ["mul", ["sqrt", "a"], twelfth])
        fourth = ["root", ["add", ["exp", "x"], -1], 4]
        self.assertEqual(self.given("simplify", ["mul", fourth, ["pow", "x", 2]]), ["mul", ["pow", "x", 2], fourth])
        self.assertEqual(self.given("simplify", ["mul", fourth, ["cos", "x"]]), ["mul", fourth, ["cos", "x"]])
        # What it gives rightly is given.
        self.assertEqual(self.given("simplify", ["add", ["pow", ["root", "x", 3], 3], ["pow", ["root", "x", 4], 4]]),
                         ["mul", 2, "x"])
        # The product from −3 to m has m + 4 factors: what it is simplified to is that where m is a whole number,
        # and is not what SymPy has for the product, which cannot be written, at any other.
        product = ["product", ["mul", "a", ["root", ["mul", "a", "n"], 15]], "n", -3, "m"]
        self.assertEqual(self.given("simplify", product)[1], ["pow", "a", ["add", "m", 4]])

    def test_what_simplify_gives_of_any_line_is_held_to_the_line(self):
        # SymPy has √2·cosh(5π/4) for the first, which is 35.9 and not 11.6 + 11.5i.
        pi, i = ["constant", "pi"], ["constant", "i"]
        for angle in (pi, ["div", pi, 2], ["div", pi, 3], ["mul", 2, pi]):
            for sign in (1, -1):
                turned = ["mul", *([-1] if sign < 0 else []), i, ["sinh", angle]]
                pair = ["add", ["cosh", angle], turned]
                with self.subTest(pair):
                    self.assertEqual(self.given("simplify", pair), pair)
        pair = ["add", ["cosh", pi], ["mul", i, ["sinh", pi]]]
        self.assertEqual(self.given("simplify", ["mul", "a", pair]), ["mul", "a", pair])
        self.assertEqual(self.given("simplify", ["matrix", [pair, 1], [0, "a"]]), ["matrix", [pair, 1], [0, "a"]])
        # However small the number is, it is held by its size.
        self.assertNotIn("sqrt", str(self.given("simplify", ["mul", ["pow", 10, -30], pair])))
        # What it gives rightly is given: of what comes to 0 SymPy knows no digit.
        for line, wanted in ((["add", ["sinh", 1], ["cosh", 1], ["mul", -1, ["constant", "e"]]], 0),
                             (["mul", ["exp", -200], ["add", ["pow", ["sin", 2], 2], ["pow", ["cos", 2], 2]]], ["exp", -200]),
                             (["add", ["pow", ["cosh", "x"], 2], ["mul", -1, ["pow", ["sinh", "x"], 2]]], 1)):
            with self.subTest(line):
                self.assertEqual(self.given("simplify", line), wanted)

    def test_an_antiderivative_is_held_to_the_line_as_it_is_read(self):
        def integrated(line):
            return asked("integrate", line, '"x"')
        third, sixth = ["root", "x", 3], ["root", "x", 6]
        self.assertEqual(integrated(third), {"version": 6, "checked": "symbolically", "forms": [
            {"expression": ["div", ["mul", 3, ["pow", "x", ["div", 4, 3]]], 4], "approximate": False}]})
        self.assertEqual(integrated(["mul", "x", ["root", ["add", ["pow", "x", 2], -1], 3]])["checked"], "symbolically")
        # 2x^(3/2)/3 to SymPy, whose slope is √x and not the line: it is 2x/3 times the term where x is above 0,
        # and that times the term as it is read is held to the line.
        self.assertEqual(integrated(["mul", third, sixth]), {"version": 6, "checked": "symbolically", "forms": [
            {"expression": ["div", ["mul", 2, third, ["pow", "x", ["div", 7, 6]]], 3], "approximate": False}]})
        self.assertEqual(integrated(["add", ["mul", third, ["sqrt", "x"]], ["sin", "x"]])["forms"][0]["expression"],
                         ["add", ["div", ["mul", 6, third, ["pow", "x", ["div", 3, 2]]], 11],
                          ["mul", -1, ["cos", "x"]]])
        # SymPy's antiderivative of (x^(5/6) + 1)² is no multiple of the term, and is not one of the line.
        squared = ["pow", ["add", ["mul", third, ["sqrt", "x"]], 1], 2]
        self.assertEqual(integrated(squared), {"version": 6, "failed": "check-failed"})
        # What fails of the whole at a point is not passed term by term at other points: SymPy's
        # antiderivative of the first term is none where a is below 0.
        halved = ["mul", ["sqrt", ["div", "x", 2]], ["pow", ["add", "x", "a"], ["div", -3, 2]]]
        for line in (halved, ["add", halved, ["mul", 3, ["root", "x", 5]]]):
            with self.subTest(line):
                self.assertEqual(integrated(line), {"version": 6, "failed": "check-failed"})
        # One whose check at points would have SymPy search for minutes is checked with no search.
        self.assertEqual(integrated(["add", ["root", ["mul", ["pow", ["mul", -1, "x"], ["div", -1, 3]], "x"], 11],
                                     ["root", ["add", ["mul", 2, "x"], -3], 3]])["checked"], "numerically")

    def test_antiderivatives_of_products_of_roots_drawn_at_random_have_their_lines_for_slopes(self):
        draw, answered = Draws(6497), 0
        for _ in range(24):
            roots = [["root", "a", 2 + draw.below(6)] for _ in range(1 + draw.below(3))]
            line = ["mul", *roots, draw.choice(["a", ["pow", "a", 2], "b", ["sqrt", "a"], ["root", "b", 3]])]
            reply = asked("integrate", line, '"a"')
            answered += "failed" not in reply
            for at in BOTH_SIDES if "failed" not in reply else ():
                with self.subTest(line, at=at):
                    found = slope(reply["forms"][0]["expression"], at, "a")
                    self.assertAlmostEqual(abs(found - value(line, at)) / max(1, abs(found)), 0, 5)
        self.assertGreater(answered, 20)

    def test_an_antiderivative_that_has_the_line_for_its_slope_on_one_side_of_0_alone_is_not_given(self):
        # SymPy's own is −√(a/x + 1)/√x − sinh⁻¹(√a/√x)/√a, whose slope is minus the line where x is below 0.
        line = ["mul", ["pow", "x", -2], ["pow", ["add", "x", "a"], ["decimal", 5, 1]]]
        with patch.attribute(templates, "_by_its_root", lambda *_: None):
            self.assertEqual(asked("integrate", line, '"x"'), {"version": 6, "failed": "check-failed"})
        found = self.given("integrate", line, '"x"')
        for a, x in ((1, -0.5), (2, -1), (5, -1), (2, 3), (-1, 3)):
            with self.subTest(a=a, x=x):
                self.assertAlmostEqual(abs(slope(found, {"a": a, "x": x}, "x") - value(line, {"a": a, "x": x})), 0, 5)
        under = ["add", "a", "b"]
        self.assertEqual(self.given("integrate", ["mul", "a", ["sqrt", under]], '"a"'),
                         ["add", ["div", ["mul", -2, "b", ["pow", under, ["div", 3, 2]]], 3],
                          ["div", ["mul", 2, ["pow", under, ["div", 5, 2]]], 5]])
        # What is right on both sides is given as it was, though its value has an i on one of them, or is no real number.
        for line, gives in ((["div", 1, "x"], ["ln", "x"]), (["sqrt", "x"], ["div", ["mul", 2, ["pow", "x", ["div", 3, 2]]], 3])):
            with self.subTest(line):
                self.assertEqual(asked("integrate", line, '"x"'), {"version": 6, "checked": "symbolically", "forms": [
                    {"expression": gives, "approximate": False}]})

    def test_antiderivatives_drawn_at_random_with_a_root_and_a_name_have_their_lines_for_slopes_on_both_sides_of_0(self):
        draw, answered = Draws(1510), 0
        for _ in range(24):
            under = draw.choice([["add", "x", "a"], ["add", ["mul", 2, "x"], "a"], ["add", ["mul", "a", "x"], 1],
                                 ["add", ["mul", "a", "x"], "a"], ["add", ["pow", "x", 2], "a"], ["mul", "a", "x"]])
            line = ["mul", ["pow", "x", draw.choice([-3, -2, -1, 1, 2])],
                    ["pow", under, ["div", draw.choice([-3, -1, 1, 3]), 2]]]
            line = draw.choice([line, ["add", line, ["pow", "x", 2]]])
            reply = asked("integrate", line, '"x"')
            answered += "failed" not in reply
            for at in ({"a": a, "x": x} for a in (0.7, -0.7, 2.3, -2.3) for x in (0.37, -0.37, 1.9, -1.9)):
                there = value(line, at)
                if "failed" not in reply and abs(there.imag) <= 1e-12 * abs(there):
                    with self.subTest(line, at=at):
                        found = slope(reply["forms"][0]["expression"], at, "x")
                        self.assertAlmostEqual(abs(found - there) / max(1, abs(there)), 0, 4)
        self.assertGreater(answered, 15)

    def test_a_series_is_of_the_line_as_it_is_read(self):
        def series(line, order=2):
            return asked("series", line, '"x",%d' % order)
        # SymPy has the principal root of −1 for the first term.
        self.assertEqual(series(["root", ["add", "x", -1], 3])["forms"][0]["expression"],
                         ["add", ["div", ["pow", "x", 2], 9], ["div", "x", 3], -1])
        self.assertEqual(series(["root", ["add", "a", "x"], 3], 1)["forms"][0]["expression"],
                         ["add", ["root", "a", 3], ["div", "x", ["mul", 3, ["pow", "a", ["div", 2, 3]]]]])
        for line in (["root", "x", 3], ["mul", ["root", "x", 3], ["sin", "x"]], ["root", ["sin", "x"], 3]):
            with self.subTest(line):
                self.assertEqual(series(line), {"version": 6, "failed": "no-series"})
        # About a pole, and under an absolute value: each root is 1 at 0 times a power SymPy has the series of.
        self.assertEqual(series(["div", 1, ["add", ["root", ["add", "x", 1], 3], -1]], 1)["forms"][0]["expression"],
                         ["add", ["div", ["mul", -2, "x"], 9], 1, ["div", 3, "x"]])
        self.assertEqual(series(["abs", ["root", ["add", "x", 1], 3]], 1)["forms"][0]["expression"],
                         ["add", ["div", "x", 3], 1])
        # −1 at 0, which SymPy's own power is not: it had no −3 here.
        self.assertEqual(series(["div", 1, ["add", ["root", ["add", ["pow", "x", 2], -1], 7], 1]])["forms"][0]["expression"],
                         ["add", ["div", ["mul", -4, ["pow", "x", 2]], 7], -3, ["div", 7, ["pow", "x", 2]]])

    def test_a_series_is_told_by_its_first_term_where_that_is_past_the_order_or_to_a_fraction(self):
        above, a = sympy.Dummy(positive=True), sympy.Symbol("a")
        third = sympy.Rational(1, 3)
        for part, power in ((above ** 2 * (a + above), 2), (sympy.sin(above) ** third / above, -2 * third),
                            ((above + above ** 2) ** -2, -2), (a * above ** third + above, third), (a ** 2, 0),
                            (above * rows.OddRoot(a * above ** 2, 3), 5 * third),
                            # Two terms that may cancel, a cosine and a logarithm are not told.
                            (above + sympy.sin(above), None), (above * sympy.cos(above), None), (sympy.log(above), None)):
            with self.subTest(part):
                self.assertEqual(operations._first_power(part, above), power)
        root = ["root", ["add", 1, ["mul", -1, "x"]], 13]
        for line, order, gives in ((["mul", ["pow", "x", 3], root], 2, 0), (["mul", ["pow", "x", 3], root], 3, ["pow", "x", 3]),
                                   (["mul", ["pow", "x", 3], ["root", ["sin", "x"], 3]], 2, 0),
                                   # Not shown real on both sides of 0, and past the order on each.
                                   (["mul", ["pow", "x", 3], ["root", ["add", ["sqrt", ["mul", "a", "x"]], "a"], 13]], 2, 0)):
            with self.subTest(line, order=order):
                self.assertEqual(asked("series", line, '"x",%d' % order)["forms"][0]["expression"], gives)
        # To 7/3, between 2 and 3: what is to be left out of the terms to order 2 is no series of whole powers.
        for order in (2, 3):
            with self.subTest(order=order):
                self.assertEqual(asked("series", ["mul", ["pow", "x", 2], ["root", ["sin", "x"], 3]], '"x",%d' % order)["failed"],
                                 "no-series")

    def near(self, line, order, at):
        """How far the series is from the line at a small x, over x to the order."""
        found = self.given("series", line, '"x",%d' % order)
        return abs(value(found, at) - value(line, at)) / abs(at["x"]) ** order

    def test_a_series_makes_no_other_power_of_a_root_of_a_name_beside_the_variable(self):
        square = ["root", ["pow", "a", 2], 3]
        # SymPy has a^(2/3) for ∛(a²), which is that as the app reads it, and which the principal one is not.
        self.assertEqual(asked("series", ["pow", ["add", "x", square], 2], '"x",2')["forms"][0]["expression"],
                         ["add", ["pow", "a", ["div", 4, 3]], ["mul", 2, ["pow", "a", ["div", 2, 3]], "x"], ["pow", "x", 2]])
        lines = (["pow", ["add", "x", square], 2], ["div", 1, ["add", "x", square]],
                 ["root", ["add", "x", ["pow", "a", 2], 1], 3], ["pow", ["add", "x", ["pow", "a", 2], 1], ["div", 2, 3]],
                 ["root", ["add", "x", ["exp", "a"]], 3], ["root", ["add", ["pow", "a", 2], 1, ["mul", -1, "x"]], 3],
                 ["root", ["add", "x", "a"], 3], ["mul", ["sqrt", ["add", "a", "x"]], ["root", ["add", "a", "x"], 6]],
                 ["div", 1, ["add", ["root", ["add", "x", "a"], 3], ["mul", -1, ["root", "a", 3]]]],
                 ["root", ["add", ["root", ["pow", ["add", "x", -1], 2], 10], -3], 9],
                 # √(a²) is not a: a square root with no variable in it is not SymPy's to make another of.
                 ["mul", ["pow", ["add", ["sqrt", ["pow", "a", 2]], "x"], 2], ["root", ["add", "x", 1], 3]])
        for line in lines:
            for a in (1.7, -1.7):
                for x in (1e-3, -1e-3):
                    with self.subTest(line, a=a, x=x):
                        self.assertLess(self.near(line, 2, {"a": a, "x": x}), 1e-1)

    def test_a_series_is_of_the_line_where_the_sign_of_another_name_decides_a_root(self):
        square, less = ["sqrt", ["pow", "a", 2]], ["mul", "a", ["add", "x", -1]]
        # SymPy has 2ax for the second term of the first, and i·√a·x for the first of the second.
        self.assertEqual(self.given("series", ["pow", ["add", square, "x"], 2], '"x",2'),
                         ["add", ["pow", "a", 2], ["pow", "x", 2], ["mul", 2, "x", square]])
        root = ["sqrt", ["mul", -1, "a"]]
        self.assertEqual(self.given("series", ["mul", "x", ["sqrt", less]], '"x",2'),
                         ["add", ["div", ["mul", -1, ["pow", "x", 2], root], 2], ["mul", "x", root]])
        for line in (["pow", ["add", square, "x"], 2], ["mul", "x", ["sqrt", less]], ["div", 1, ["add", ["abs", "a"], "x"]],
                     ["pow", ["add", ["abs", "a"], "x"], 3], ["sqrt", ["pow", ["add", "x", "a"], 2]], ["root", less, 4],
                     ["div", 1, ["sqrt", less]], ["mul", ["sqrt", "a"], ["sqrt", less]],
                     ["sqrt", ["mul", ["pow", "x", 4], less]], ["pow", ["add", ["root", ["pow", "a", 4], 4], "x"], 2],
                     ["exp", ["mul", "x", ["sqrt", ["pow", "a", 2]]]], ["abs", ["add", "x", "a"]],
                     ["div", ["abs", ["add", ["sin", "x"], "a"]], ["add", ["abs", "a"], "x"]],
                     ["sqrt", ["add", ["exp", "x"], "a"]],
                     ["abs", ["sqrt", ["add", "x", "a"]]], ["abs", ["sqrt", ["add", ["mul", "a", "x"], 1]]],
                     ["abs", ["pow", ["add", ["pow", "x", 2], ["pow", "a", 2]], ["div", -1, 2]]]):
            for a in (1.7, -1.7):
                for x in (1e-3, -1e-3):
                    with self.subTest(line, a=a, x=x):
                        self.assertLess(self.near(line, 2, {"a": a, "x": x}), 1e-1)
        # Near −1, whose root is i, a number with i·x added has a root near i on one side of 0 and near −i on the
        # other. And SymPy takes what is under an absolute value for real, which a + i·x is not.
        for line in (["sqrt", ["add", "a", ["mul", ["constant", "i"], "x"]]],
                     ["sqrt", ["add", ["mul", -1, ["pow", "a", 2]], ["mul", ["constant", "i"], "x"]]],
                     ["abs", ["add", "a", ["mul", ["constant", "i"], "x"]]]):
            with self.subTest(line):
                self.assertEqual(asked("series", line, '"x",2'), {"version": 6, "failed": "no-series"})

    def test_series_drawn_at_random_with_a_name_under_an_even_root_are_near_their_lines_on_both_sides_of_0(self):
        draw = Draws(1509)

        def root(under):
            return draw.choice([["sqrt", under], ["root", under, 4], ["pow", under, ["div", draw.choice([-1, 3]), 2]]])
        for _ in range(24):
            beside = draw.choice([["sqrt", ["pow", "a", 2]], ["sqrt", ["mul", "a", "b"]], ["abs", "b"], root("a"),
                                  ["sqrt", ["div", "a", "b"]]])
            under = draw.choice([["mul", "a", ["add", "x", -1]], ["add", "x", "a"], ["add", ["mul", "a", "x"], "b"],
                                 ["mul", "a", ["add", "x", "b"]], ["pow", ["add", "x", "b"], 2]])
            line = draw.choice([["pow", ["add", beside, "x"], draw.choice([2, 3, -1])], ["mul", beside, root(under)],
                                ["add", root(under), ["mul", beside, "x"]], ["div", root(under), ["add", beside, "x"]]])
            for at in BOTH_SIDES:
                for x in (1e-4, -1e-4):
                    with self.subTest(line, at=at, x=x):
                        self.assertLess(self.near(line, 2, {**at, "x": x}), 1e-1)

    def test_a_line_that_is_one_about_0_has_its_series_taken_on_one_side(self):
        x, a = sympy.symbols("x a")
        one = sympy.sqrt(1 + (sympy.exp(x) - 1) / a)
        for line in (one, a / x + one, sympy.sin(x) / one ** 3, sympy.exp(one), sympy.sqrt(a)):
            with self.subTest(line):
                self.assertTrue(operations._is_one_about_0(line, x))
        for line in (sympy.sqrt(x), abs(x), sympy.sqrt(x - 1), sympy.ln(1 + x), sympy.exp(1 / x), one + sympy.sqrt(x ** 2),
                     sympy.sqrt(a + x), a ** x, sympy.atan(x)):
            with self.subTest(line):
                self.assertFalse(operations._is_one_about_0(line, x))
        # √(x²) is x on one side and −x on the other: what is made ready for each is not one line.
        self.assertEqual(asked("series", ["add", ["sqrt", ["add", "a", 1]], ["sqrt", ["pow", "x", 2]]], '"x",2'),
                         {"version": 6, "failed": "no-series"})
        taken = []
        with patch.attribute(sympy, "series", lambda *given, _series=sympy.series, **how:
                             taken.append(given) or _series(*given, **how)):
            self.given("series", ["sqrt", ["add", ["exp", "x"], "a"]], '"x",4')
        self.assertEqual(len(taken), 1)

    def test_a_line_with_no_name_under_a_root_is_sympys_own_to_take_the_series_of(self):
        def refuse(*_):
            raise AssertionError("made ready")
        with patch.attribute(operations, "_on_a_side", refuse):
            for line in (["sqrt", ["add", "x", 1]], ["exp", ["mul", "a", "x"]], ["mul", "a", ["root", ["add", 2, "x"], 4]]):
                with self.subTest(line):
                    self.assertNotIn("failed", asked("series", line, '"x",2'))

    def test_lines_drawn_at_random_are_equal_to_what_each_operation_gives_on_both_sides_of_0(self):
        for operation, seed in (("expand", 1497), ("factor", 2497)):
            changed = 0
            for line in drawn(seed, 40):
                answer = self.given(operation, line)
                changed += answer != line
                for at in BOTH_SIDES:
                    with self.subTest(line, operation=operation, at=at):
                        self.assertAlmostEqual(abs(value(answer, at) / value(line, at) - 1), 0, 9)
            self.assertGreater(changed, 25)
        for line in drawn(3497, 40):
            for form in asked(None, line)["forms"]:
                for at in BOTH_SIDES if not form["approximate"] else ():
                    with self.subTest(line, form=form, at=at):
                        self.assertAlmostEqual(abs(value(form["expression"], at) / value(line, at) - 1), 0, 9)

    def test_derivatives_drawn_at_random_are_the_slopes_of_their_lines_on_both_sides_of_0(self):
        for line in drawn(4497, 40):
            answer = self.given("differentiate", line, '"a"')
            for at in BOTH_SIDES:
                with self.subTest(line, at=at):
                    found = slope(line, at, "a")
                    self.assertAlmostEqual(abs(value(answer, at) - found) / max(1, abs(found)), 0, 5)

    def test_lines_drawn_at_random_with_a_value_put_in_are_what_substitute_gives(self):
        draw = Draws(5497)
        for line in drawn(5497, 40):
            replacement = draw.choice([-64, -8, ["div", -1, 2], 8, ["div", 7, 3], ["mul", -1, ["pow", "t", 2]],
                                       ["pow", "t", 3], ["add", "t", -1], ["sqrt", "t"]])
            answer = self.given("substitute", line, '"a",%s' % json.dumps(replacement, separators=(",", ":")))
            for at in ({"t": 0.37, "b": 1.3}, {"t": -0.37, "b": 1.3}, {"t": 1.9, "b": -1.3}, {"t": -1.9, "b": -1.3}):
                with self.subTest(line, replacement=replacement, at=at):
                    self.assertAlmostEqual(abs(value(answer, at) / value(put(line, "a", replacement), at) - 1), 0, 9)


class PartialFractionsTests(unittest.TestCase):
    def test_an_odd_root_among_the_coefficients_is_joined_with_no_even_one(self):
        third, sixth, under = ["root", "a", 3], ["root", "a", 6], ["mul", ["add", "x", -1], ["add", "x", 1]]
        # With ∛a alone above, the quotient is two, as it was.
        given = asked("partial-fractions", ["div", ["add", ["mul", 2, "x"], third], under], '"x"')
        self.assertEqual(given["forms"][0]["expression"],
                         ["add", ["div", ["add", 2, ["mul", -1, third]], ["add", ["mul", 2, "x"], 2]],
                          ["div", ["add", third, 2], ["add", ["mul", 2, "x"], -2]]])
        # With ∛a·⁶√a, which SymPy had as √a, it is the line: what it gives is equal to it where a is below 0.
        line = ["div", ["add", ["mul", 2, "x"], ["mul", third, sixth]], under]
        given = asked("partial-fractions", line, '"x"')["forms"][0]["expression"]
        for at in ({"a": 1.9, "x": 0.37}, {"a": -1.9, "x": 0.37}):
            self.assertAlmostEqual(abs(value(given, at) / value(line, at) - 1), 0, 9)
        of_x = ["div", ["root", "x", 3], under]
        self.assertEqual(asked("partial-fractions", of_x, '"x"'), {"version": 6, "failed": "not-rational"})

    def fractions(self, expression, arguments='"x"'):
        return replies.reply(request(expression, "partial-fractions", arguments))

    def test_a_quotient_of_polynomials_is_a_sum_of_quotients(self):
        self.assertEqual(self.fractions('["div",1,["add",["pow","x",2],-1]]'),
                         exact('["add",["div",-1,["add",["mul",2,"x"],2]],["div",1,["add",["mul",2,"x"],-2]]]'))
        # Another name is a parameter of the polynomials in the variable.
        self.assertEqual(self.fractions('["div",1,["add",["pow","x",2],["mul",-1,["pow","a",2]]]]'),
                         exact('["add",["div",-1,["mul",2,"a",["add","a","x"]]],'
                               '["div",1,["mul",2,"a",["add",["mul",-1,"a"],"x"]]]]'))
        # A denominator that does not factor over the rationals is kept.
        self.assertEqual(self.fractions('["div",["add","x",1],["add",["pow","x",2],1]]'),
                         exact('["div",["add","x",1],["add",["pow","x",2],1]]'))

    def test_anything_but_a_quotient_of_polynomials_in_the_variable_says_so(self):
        for expression in ('["div",["sqrt","x"],["add","x",1]]', '["div",["exp","x"],["add","x",1]]',
                           '["div",1,["add",["sqrt","x"],1]]'):
            with self.subTest(expression):
                self.assertEqual(self.fractions(expression), coding.failure("not-rational"))

    def test_a_variable_that_is_not_a_name_and_the_wrong_count_of_arguments_are_refused(self):
        quotient = '["div",1,["add",["pow","x",2],-1]]'
        for arguments in ("2", '["add","x",1]', "", '"x","y"'):
            with self.subTest(arguments):
                self.assertEqual(self.fractions(quotient, arguments), coding.failure("arguments-do-not-fit"))


class SeriesTests(unittest.TestCase):
    def series(self, expression, arguments='"x",6'):
        return replies.reply(request(expression, "series", arguments))

    def test_a_series_about_zero_goes_up_to_the_order_and_has_no_remainder(self):
        self.assertEqual(self.series('["cos","x"]'),
                         exact('["add",["div",["mul",-1,["pow","x",6]],720],["div",["pow","x",4],24],'
                               '["div",["mul",-1,["pow","x",2]],2],1]'))
        self.assertEqual(self.series('["exp","x"]', '"x",2'),
                         exact('["add",["div",["pow","x",2],2],"x",1]'))
        # A polynomial past the order is cut there.
        self.assertEqual(self.series('["add",["pow","x",9],"x"]'), exact('"x"'))
        # Another name is a coefficient.
        self.assertEqual(self.series('["exp",["mul","a","x"]]', '"x",2'),
                         exact('["add",["div",["mul",["pow","a",2],["pow","x",2]],2],["mul","a","x"],1]'))

    def test_about_a_pole_the_series_is_a_laurent_series(self):
        self.assertEqual(self.series('["div",1,["sin","x"]]', '"x",3'),
                         exact('["add",["div",["mul",7,["pow","x",3]],360],["div","x",6],["div",1,"x"]]'))
        self.assertEqual(self.series('["div",1,"x"]'), exact('["div",1,"x"]'))

    def test_a_series_whose_two_sides_differ_says_so(self):
        # From the right of 0 alone, |x| and √(x²) would be x.
        for expression in ('["abs","x"]', '["sqrt",["pow","x",2]]', '["sqrt","x"]',
                           '["mul","x",["abs","x"]]'):
            with self.subTest(expression):
                self.assertEqual(self.series(expression), coding.failure("no-series"))
        self.assertEqual(self.series('["pow",["abs","x"],2]'), exact('["pow","x",2]'))

    def test_no_term_past_the_order_is_given_and_a_fractional_power_is_one_sided(self):
        # From the right alone, √(x + x²) to the third power would end in a
        # term in x^(7/2); its two sides differ.
        self.assertEqual(self.series('["sqrt",["add","x",["pow","x",2]]]', '"x",3'), coding.failure("no-series"))
        self.assertEqual(self.series('["div",1,["sin","x"]]', '"x",2'),
                         exact('["add",["div","x",6],["div",1,"x"]]'))

    def test_what_has_no_series_of_powers_about_zero_says_so(self):
        for expression in ('["ln","x"]', '["exp",["div",1,"x"]]', '["mul",["ln","x"],"x"]'):
            with self.subTest(expression):
                self.assertEqual(self.series(expression), coding.failure("no-series"))

    def test_an_order_out_of_range_a_variable_not_a_name_and_the_wrong_count_of_arguments_are_refused(self):
        for arguments in ('"x",0', '"x",101', '"x",-1', '"x",["div",1,2]', '"x","y"', "2,6", '"x"', "",
                          '"x",6,6'):
            with self.subTest(arguments):
                self.assertEqual(self.series('["exp","x"]', arguments), coding.failure("arguments-do-not-fit"))


class SubstituteTests(unittest.TestCase):
    def substituted(self, expression, arguments):
        return replies.reply(request(expression, "substitute", arguments))

    def test_the_replacement_takes_the_variables_place_and_what_that_leaves_is_worked_out(self):
        self.assertEqual(self.substituted('["add",["pow","x",2],"y"]', '"x",["add","y",1]'),
                         exact('["add","y",["pow",["add","y",1],2]]'))
        self.assertEqual(self.substituted('["derivative",["pow","x",2],"x"]', '"x",2'), exact("4"))
        self.assertEqual(self.substituted('["sum","k","k",1,"n"]', '"n",3'), exact("6"))
        # A name not in the expression leaves it as it was.
        self.assertEqual(self.substituted('["add","x",1]', '"y",2'), exact('["add","x",1]'))

    def test_a_bound_variable_is_not_replaced(self):
        self.assertEqual(self.substituted('["sum",["mul","a","k"],"k",1,3]', '"k",5'),
                         exact('["mul",6,"a"]'))

    def test_a_replacement_that_leaves_no_value_or_work_undone_says_so(self):
        self.assertEqual(self.substituted('["div",1,"x"]', '"x",0'), coding.failure("not-defined"))
        self.assertEqual(self.substituted('["integral",["pow","x","x"],"x",0,"a"]', '"a",1'),
                         coding.failure("no-antiderivative"))

    def test_a_replacement_that_is_not_an_expression_and_the_wrong_count_of_arguments_are_refused(self):
        for arguments in ('"x",["eq","y",1]', '"x",["list",1,2]', '"x",["matrix",[1,2]]', '2,3',
                          '["add","x",1],3', '"x"', "", '"x",2,3'):
            with self.subTest(arguments):
                self.assertEqual(self.substituted('["add","x",1]', arguments), coding.failure("arguments-do-not-fit"))


if __name__ == "__main__":
    unittest.main()
