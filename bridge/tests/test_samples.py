"""An equation SymPy takes every number, or none, to solve, held to the
samples of samples.py: what is false at a number, and what is true of most,
is never given as every-number or no-solution."""

import unittest

import bridge
from bridge.tests.test_coding import request
from bridge.tests.test_failures import failed


def power(base, exponent):
    return '["pow",%s,%s]' % (base, exponent)


def root(of):
    return '["sqrt",%s]' % of


def over(top, bottom):
    return '["div",%s,%s]' % (top, bottom)


def add(*terms):
    return '["add",%s]' % ",".join(terms)


def times(*factors):
    return '["mul",%s]' % ",".join(factors)


X, I, E = '"x"', '["constant","i"]', '["constant","e"]'
LESS = add(X, "-1")
MORE = add(X, "1")
# x + 10⁷, past 0 only below every sample.
FAR = add(X, "10000000")


class SampleTests(unittest.TestCase):
    def assert_solve(self, key, equations):
        for left, right in equations:
            with self.subTest(left=left, right=right):
                self.assertEqual(bridge.reply(request('["eq",%s,%s]' % (left, right), "solve", X)), failed(key))

    def test_an_equation_false_of_some_numbers_is_not_said_to_be_solved_by_every_one(self):
        square = power(X, "2")
        self.assert_solve("cannot-solve", [
            (root(square), X), (root(square), times("-1", X)), (power(square, over("1", "2")), X),
            (power(square, over("3", "2")), power(X, "3")), (root(power(X, "4")), square),
            (times(root(X), root(LESS)), root(times(X, LESS))), (root(add(square, "-1")), times(root(LESS), root(MORE))),
            (root(power(X, "3")), times(X, root(X))), (root(times("-1", X)), times(I, root(X))),
            (power(power(X, "4"), over("1", "4")), X), (power(square, over("1", "4")), root(X)),
            (root(power(E, times("2", X))), power(E, X)), (power(power(E, X), over("1", "2")), power(E, over(X, "2"))),
            # False only of numbers beyond the samples.
            (root(power(FAR, "2")), FAR), ('["root",%s,3]' % power(FAR, "3"), FAR),
            # An odd root of a negative number is the real one.
            *((times(power(of, over("1", "2")), power(of, over("1", "3"))), power(of, over("5", "6"))) for of in (X, FAR)),
        ])

    def test_an_equation_true_but_where_it_has_no_value_is_not_said_to_have_no_solution(self):
        self.assert_solve("cannot-solve", [
            (over(add(times("2", X), "2"), MORE), "2"),
            (add(over(X, LESS), times("-1", over("1", LESS))), "1"),
            (add(over("1", X), times("-1", over("1", MORE))), over("1", times(X, MORE))),
            (add(over("1", X), over("1", LESS)), over(add(times("2", X), "-1"), times(X, LESS))),
            (over(add(X, over("1", "2")), add(times("2", X), "1")), over("1", "2")),
            (over("1", add("1", times("-1", over("1", X)))), over(X, LESS)),
            (power(X, over("-1", "3")), power(X, over("-1", "3"))),
        ])

    def test_an_equation_with_a_part_that_has_no_value_at_a_number_cannot_be_solved(self):
        self.assert_solve("cannot-solve", [
            ('["f","x"]', "2"), ('["derivative",["f","x"],"x"]', "0"),
            ('["derivative",["abs","x"],"x"]', '["derivative",["abs","x"],"x"]'),
        ])

    def test_an_equation_the_same_on_both_sides_but_with_no_value_at_some_number_is_not_solved_by_every_one(self):
        self.assert_solve("cannot-solve", [(side, side) for side in (
            power(X, times("-1", X)), power(X, I), power("0", X), power(LESS, add(X, "-2")),
            power(X, add(X, over("-1", "2"))), power(X, times("-1", '"a"')))])

    def test_an_equation_every_number_solves_says_so(self):
        half = over("1", "2")
        self.assert_solve("every-number", [
            (X, X), (power(MORE, "2"), add(power(X, "2"), times("2", X), "1")),
            (power(root(X), "2"), X), (power(root(FAR), "2"), FAR), ('["root","x",3]', power(X, over("1", "3"))),
            (add(power('["sin","x"]', "2"), power('["cos","x"]', "2"), "-1"), "0"),
            (add(power('["cosh","x"]', "2"), times("-1", power('["sinh","x"]', "2"))), "1"),
            ('["sinh","x"]', times(half, add(power(E, X), times("-1", power(E, times("-1", X)))))),
            (add(add(power(E, X), "1"), times("-1", power(E, X))), "1"),
            (over("1", power(E, X)), power(E, times("-1", X))), (times(power("2", X), power("2", X)), power("4", X)),
            (times('"a"', X), times(X, '"a"')), (add(X, '["log",3]'), add('["log",3]', X)),
            ('["integral",%s,"x",1,2]' % over("1", X), '["ln",2]'),
            ('["limit",%s,"x",1]' % over(add(power(X, "2"), "-1"), LESS), "2"),
        ])

    def test_an_equation_no_number_solves_says_so(self):
        self.assert_solve("no-solution", [
            (X, MORE), ('["abs","x"]', "-1"), (root(X), "-2"), (power(E, X), "0"), (over("1", X), "0"),
            (power(E, times("-1", power(X, "2"))), "0"), (over("1", '["sin","x"]'), "0"),
            (over("1", '["cosh","x"]'), "0"), (over("1", add(power(E, X), "1")), "0"), ('["tanh","x"]', "1"),
            ('["tanh",%s]' % times("10", X), "1"), (times("0", X), "1"), ('"a"', '"b"'),
            (add(power(E, times("100", X)), "1"), power(E, times("100", X))),
        ])


if __name__ == "__main__":
    unittest.main()
