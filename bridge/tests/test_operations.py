"""Simplify, partial fractions, series and substitute, past their worked
examples: what each gives, what each refuses, and the key each says it by."""

import json
import unittest

import sympy

import bridge
from bridge import build, coding, operations, templates
from bridge.tests import patch
from bridge.tests.test_coding import request


def exact(structure):
    return ('{"version":5,"forms":[{"expression":%s,"approximate":false}],"checked":"no"}'
            % structure).encode("utf-8")


def ratio(part):
    """The fraction a whole number, or one over another, is."""
    return sympy.Rational(part) if isinstance(part, int) else sympy.Rational(part[1], part[2])


class Draws:
    """Whole numbers drawn one after another from a seed, the same every time."""

    def __init__(self, seed):
        self.state = seed

    def below(self, count):
        self.state = (self.state * 6364136223846793005 + 1442695040888963407) % 2 ** 64
        return (self.state >> 33) % count

    def choice(self, items):
        return items[self.below(len(items))]


def value(part, at):
    """The value of a structure as the app reads it, where each name is the number `at` has for it, by
    Python's own complex numbers and none of the bridge: a power to a fraction whose denominator is odd, of a
    real number below 0, is the real power, and any other the principal one."""
    if isinstance(part, (int, str)):
        return complex(at[part] if isinstance(part, str) else part)
    head, parts = part[0], part[1:]
    if head in ("sqrt", "root", "pow"):
        base = value(parts[0], at)
        exponent = sympy.S.Half if head == "sqrt" else ratio(parts[1]) if head == "pow" else 1 / ratio(parts[1])
        if abs(base.imag) <= 1e-12 * abs(base):
            # A number that is real but for rounding is real, and is on the upper side of the cut.
            base = complex(base.real, 0.0)
            if base.real < 0 and exponent.q % 2:
                return complex((-1) ** int(exponent.p) * abs(base) ** float(exponent))
        return base ** float(exponent)
    values = [value(each, at) for each in parts]
    if head == "div":
        return values[0] / values[1]
    return sum(values) if head == "add" else complex(sympy.prod(values))


class SimplifyTests(unittest.TestCase):
    def simplified(self, line):
        reply = json.loads(bridge.reply(request(json.dumps(line, separators=(",", ":")))))
        # What is said of how it was checked is of an integral in it alone.
        self.assertEqual(reply.get("checked"), "symbolically" if "integral" in str(line) else "no", reply)
        return reply["forms"][0]["expression"]

    def test_an_odd_root_is_joined_with_no_power_that_would_be_read_otherwise(self):
        third, sixth, half = ["root", "a", 3], ["root", "a", 6], ["sqrt", "a"]
        # SymPy has √a, ∛a, ⁶√a twice and a^(5/6) for these, none of which is the line where a is below 0.
        for line, stays in ((["mul", third, sixth], ["mul", sixth, third]),
                            (["pow", half, ["div", 2, 3]], ["pow", half, ["div", 2, 3]]),
                            (["sqrt", third], ["sqrt", third]), (["div", half, third], ["div", half, third]),
                            (["mul", third, half], ["mul", half, third])):
            with self.subTest(line):
                self.assertEqual(self.simplified(line), stays)
        # What is beside them is simplified as it was, and a whole power of an odd root is taken out.
        self.assertEqual(self.simplified(["add", ["mul", third, sixth], "a", "a"]),
                         ["add", ["mul", sixth, third], ["mul", 2, "a"]])
        beside = ["div", ["add", ["pow", "x", 2], -1], ["add", "x", -1]]
        self.assertEqual(self.simplified(["mul", third, half, beside]), ["mul", half, ["add", "x", 1], third])
        self.assertEqual(self.simplified(["mul", third, third, third, third, half]),
                         ["mul", ["pow", "a", ["div", 3, 2]], third])

    def test_powers_that_read_the_same_once_joined_are_joined_as_before(self):
        third, half = ["root", "a", 3], ["sqrt", "a"]
        for line, joined in ((["mul", half, half], "a"), (["mul", third, third, third], "a"),
                             (["mul", ["pow", "a", ["div", 1, 2]], ["pow", "a", ["div", 3, 2]]], ["pow", "a", 2]),
                             (["mul", third, ["root", "a", 5]], ["pow", "a", ["div", 8, 15]]),
                             (["mul", third, "a"], ["pow", "a", ["div", 4, 3]]),
                             (["div", "a", third], ["pow", "a", ["div", 2, 3]]),
                             (["mul", ["root", "a", 4], ["root", "a", 4]], half),
                             # ∛(√a) is the principal root where a is below 0, as ⁶√a is.
                             (["root", half, 3], ["root", "a", 6]),
                             # Both of these are below 0 together, and so is the product that SymPy has.
                             (["mul", ["sqrt", ["root", ["div", "a", 2], 5]], half, ["pow", "a", 4]],
                              ["div", ["mul", ["pow", 2, ["div", 9, 10]], ["pow", "a", ["div", 23, 5]]], 2]),
                             (["root", ["pow", "a", 3], 3], ["root", ["pow", "a", 3], 3]),
                             (["mul", third, ["root", "b", 3]], ["mul", third, ["root", "b", 3]])):
            with self.subTest(line):
                self.assertEqual(self.simplified(line), joined)

    def test_even_roots_that_come_to_an_odd_one_are_a_whole_power_of_one_root(self):
        sixth = ["root", "a", 6]
        # a^(2/3) and ∛a to SymPy, which the app would read as the real powers.
        self.assertEqual(self.simplified(["mul", ["sqrt", "a"], sixth]), ["pow", sixth, 4])
        self.assertEqual(self.simplified(["mul", sixth, sixth]), ["pow", sixth, 2])
        self.assertEqual(self.simplified(["div", ["mul", ["root", "a", 3], sixth], ["sqrt", "a"]]),
                         ["div", ["root", "a", 3], ["pow", sixth, 2]])

    def test_what_is_never_below_0_and_a_line_of_numbers_are_simplified_as_before(self):
        above = ["add", ["pow", "a", 2], 1]
        self.assertEqual(self.simplified(["mul", ["root", above, 3], ["root", above, 6]]), ["sqrt", above])
        self.assertEqual(self.simplified(["mul", ["root", 2, 3], ["root", 2, 6]]), ["sqrt", 2])
        self.assertEqual(self.simplified(["mul", ["root", -8, 3], ["root", 64, 6]]), -4)

    def test_a_sum_under_a_root_is_taken_on_each_side_of_0_as_a_name_is(self):
        under = ["add", "a", 5]
        # a + 5 is on neither side of 0 wherever a is on one, and the two odd roots of it are still one power.
        self.assertEqual(self.simplified(["mul", ["root", under, 3], ["root", under, 5]]),
                         ["pow", under, ["div", 8, 15]])
        self.assertEqual(self.simplified(["pow", ["sqrt", under], ["div", 2, 6]]), ["root", under, 6])
        self.assertEqual(self.simplified(["mul", ["root", under, 3], ["root", under, 6]]),
                         ["mul", ["root", under, 6], ["root", under, 3]])

    def test_a_function_under_a_root_is_taken_on_each_side_of_0_too_and_a_power_of_a_root_is_in_lowest_terms(self):
        sine = ["sin", "x"]
        # (⁹√u)³ is ∛u whatever u is, as SymPy has it: sin x is on both sides of 0, and ln x is not always real.
        for under in (sine, ["ln", "x"], ["div", "x", ["add", "x", 1]]):
            with self.subTest(under):
                self.assertEqual(self.simplified(["pow", ["root", under, 9], 3]), ["root", under, 3])
        self.assertEqual(self.simplified(["pow", ["root", sine, 15], 5]), ["root", sine, 3])
        self.assertEqual(self.simplified(["pow", ["root", ["root", sine, 3], 3], 3]), ["root", sine, 3])
        self.assertEqual(self.simplified(["mul", ["pow", sine, ["div", 1, 9]], ["pow", sine, ["div", 2, 9]]]),
                         ["root", sine, 3])
        self.assertEqual(self.simplified(["mul", ["root", sine, 3], ["root", sine, 5]]), ["pow", sine, ["div", 8, 15]])
        self.assertEqual(self.simplified(["mul", ["root", sine, 3], ["root", sine, 6]]),
                         ["mul", ["root", sine, 6], ["root", sine, 3]])

    def test_with_more_names_than_are_taken_in_turn_powers_stay_that_are_not_the_same_as_they_stand(self):
        # ∛a·⁵√a is a^(8/15) at every a. It is not shown: five names are more than operations.MOST_NAMES.
        names = ["mul", ["root", "a", 3], ["root", "a", 5], "b", "c", "d", "f"]
        self.assertEqual(self.simplified(names), ["mul", "b", "c", "d", "f", ["root", "a", 5], ["root", "a", 3]])
        self.assertEqual(self.simplified(names[:5]), ["mul", ["pow", "a", ["div", 8, 15]], "b", "c"])
        # What is the same as it stands needs no name taken in turn.
        self.assertEqual(self.simplified(["mul", ["pow", ["root", "a", 9], 3], "b", "c", "d", "f"]),
                         ["mul", ["root", "a", 3], "b", "c", "d", "f"])

    def test_an_answer_that_has_an_odd_root_where_the_line_has_none_is_held_to_the_line_too(self):
        # e^(ln a/3) is the principal root, which SymPy writes ∛a.
        self.assertEqual(self.simplified(["exp", ["div", ["ln", "a"], 3]]), ["pow", ["root", "a", 6], 2])

    def test_what_a_limit_an_integral_or_a_derivative_in_a_line_came_to_is_read_and_is_not_worked_out_again(self):
        third, sixth = ["root", "a", 3], ["root", "a", 6]
        for line, simplified in ((["limit", ["root", "x", 3], "x", -8], -2),
                                 (["limit", ["div", ["root", "x", 3], "x"], "x", 0], ["constant", "infinity"]),
                                 (["limit", ["root", "x", 3], "x", "a"], third),
                                 (["limit", ["root", ["add", ["pow", "x", 2], "a"], 3], "x", 1], ["root", ["add", "a", 1], 3]),
                                 (["add", ["limit", ["root", "x", 3], "x", -8], ["mul", third, sixth]],
                                  ["add", ["mul", sixth, third], -2]),
                                 (["mul", third, sixth, ["integral", ["mul", 2, "x"], "x"]],
                                  ["mul", sixth, ["pow", "x", 2], third]),
                                 (["mul", ["root", "x", 3], ["integral", ["root", "x", 3], "x"]],
                                  ["div", ["mul", 3, ["pow", "x", ["div", 5, 3]]], 4])):
            with self.subTest(line):
                self.assertEqual(self.simplified(line), simplified)
        worked, own = [], templates._worked

        def counted(template, checks):
            worked.append(template)
            return own(template, checks)
        with patch.attribute(templates, "_worked", counted):
            self.simplified(["mul", ["root", "x", 3], ["integral", ["root", "x", 3], "x"]])
        self.assertEqual(len(worked), 1)

    def test_nothing_past_sympys_own_answer_makes_a_refusal_of_a_line(self):
        line = ["mul", ["root", "a", 3], ["root", "a", 6]]

        def raises(error):
            def raised(*_):
                raise error
            return raised
        # Held apart in a way that does not read as the line, as √a does not: the line as it was typed.
        with patch.attribute(operations, "_apart", lambda _: sympy.sqrt(sympy.Symbol("a"))):
            self.assertEqual(self.simplified(line), line)
        # And where the bridge or SymPy raises on the way.
        for error in (coding.failure, ValueError("half done"), RecursionError()):
            error = operations.Failed("could-not-do-this") if error is coding.failure else error
            with self.subTest(error), patch.attribute(operations, "_reads_as", raises(error)):
                self.assertEqual(self.simplified(line), line)
        # The derivative of a function with no rule cannot be taken on each side of 0 of its variable.
        undone = ["mul", ["derivative", ["f", "x"], "x"], ["root", "x", 3], ["root", "x", 6]]
        self.assertEqual(self.simplified(undone), undone)
        # The reading declines what has ∞ in it.
        endless = ["mul", ["root", "a", 3], ["root", "a", 6], ["constant", "infinity"]]
        self.assertEqual(self.simplified(endless), endless)
        # A line that was refused is refused as it was.
        self.assertEqual(bridge.reply(request('["div",["root","a",3],0]')), coding.failure("not-defined"))

    def test_a_matrix_is_read_whole_as_one_line_is(self):
        third, sixth, fifth = ["root", "a", 3], ["root", "a", 6], ["root", "a", 5]
        joined = ["matrix", [["mul", ["sqrt", "a"], ["sqrt", "a"]], ["mul", third, fifth]]]
        self.assertEqual(self.simplified(joined), ["matrix", ["a", ["pow", "a", ["div", 8, 15]]]])
        # Where one entry of SymPy's is not the line's, every odd root of the matrix is apart.
        self.assertEqual(self.simplified(joined + [[["mul", third, sixth], 1]]),
                         ["matrix", ["a", ["mul", fifth, third]], [["mul", sixth, third], 1]])

    def test_lines_drawn_at_random_are_equal_to_what_they_are_simplified_to_on_both_sides_of_0(self):
        draw = Draws(479)

        def power():
            under = draw.choice(["a", "a", "b", ["mul", "a", "b"], ["pow", "a", 2], ["mul", -8, "a"]])
            index = 2 + draw.below(6)
            inner = draw.choice([under, under, ["root", under, 2 + draw.below(4)]])
            fraction = ["div", draw.choice([n for n in range(1, 9) if n % index]), index]
            return draw.choice([["root", inner, index], ["sqrt", inner], ["pow", ["root", inner, index], 2 + draw.below(4)],
                                ["pow", inner, fraction]])

        def product():
            return ["mul"] + [draw.choice([power(), power(), "a", ["pow", "b", 2], 3]) for _ in range(2 + draw.below(2))]

        changed = 0
        for _ in range(60):
            line = draw.choice([product(), ["div", product(), product()], ["pow", product(), ["div", 2, 3]]])
            answer = self.simplified(line)
            changed += answer != line
            for a, b in ((0.37, 1.3), (-0.37, 1.3), (1.9, -1.3), (-1.9, -1.3)):
                at = {"a": a, "b": b}
                with self.subTest(line, at=at):
                    self.assertAlmostEqual(abs(value(answer, at) / value(line, at) - 1), 0, 9)
        self.assertGreater(changed, 40)

    def test_a_line_with_no_root_but_a_square_root_is_not_built_as_typed(self):
        def refused(_):
            raise AssertionError("built as typed, which empties SymPy's cache")
        with patch.attribute(build, "as_typed", refused):
            self.assertEqual(self.simplified(["mul", ["sqrt", "a"], ["sqrt", "a"], ["pow", "x", 2]]),
                             ["mul", "a", ["pow", "x", 2]])
            self.assertEqual(self.simplified(["div", ["add", ["pow", "x", 2], -1], ["add", "x", -1]]), ["add", "x", 1])

    def test_a_root_of_minus_one_and_of_i_is_so_many_half_turns_from_the_numbers_above_0(self):
        i, sixth = sympy.I, sympy.Rational(1, 6)
        for number, turns in ((sympy.Integer(2), 0), (sympy.Integer(-2), 1), (i, sympy.S.Half), ((-1) ** sixth, sixth),
                              (i ** (2 * sixth), sixth), (2 * i ** (2 * sixth) / i, -2 * sixth),
                              # The principal power of −i is taken from −1/2, and not from 3/2.
                              (sympy.Pow(-i, 2 * sixth, evaluate=False), -sixth)):
            with self.subTest(number):
                # Two turns more or fewer is the same number.
                self.assertEqual((operations._turns(number) - turns) % 2, 0)
        self.assertIsNone(operations._turns(1 + i))


class PartialFractionsTests(unittest.TestCase):
    def fractions(self, expression, arguments='"x"'):
        return bridge.reply(request(expression, "partial-fractions", arguments))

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
        return bridge.reply(request(expression, "series", arguments))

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
        return bridge.reply(request(expression, "substitute", arguments))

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
