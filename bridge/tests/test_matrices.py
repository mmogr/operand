"""The operations on a matrix, past their worked examples, and the ordinary
operations on matrices: what each gives, and the key each says when a
matrix's shape or its determinant does not allow it."""

import unittest

from bridge import coding
from bridge.tests import replies
from bridge.tests.test_coding import request

SINGULAR = '["matrix",[1,2],[2,4]]'
WIDE = '["matrix",[1,2,3],[4,5,6]]'
SQUARE = '["matrix",[1,2],[3,4]]'
# atan 1 + atan 2 + atan 3, which is pi, though SymPy cannot simplify it to pi.
PI = '["constant","pi"]'
PI_SUMMED = '["add",["atan",1],["atan",2],["atan",3]]'
HIDDEN_ZERO = '["add",%s,["mul",-1,%s]]' % (PI_SUMMED, PI)


def reply(expression, operation="simplify", arguments=""):
    return replies.reply(request(expression, operation, arguments))


def given(structure, checked="no", approximate="false"):
    return ('{"version":6,"forms":[{"expression":%s,"approximate":%s}],"checked":"%s"}'
            % (structure, approximate, checked)).encode("utf-8")


class MatrixOperationTests(unittest.TestCase):
    def test_a_singular_matrix_has_no_inverse(self):
        self.assertEqual(reply(SINGULAR, "inverse"), coding.failure("no-inverse"))
        self.assertEqual(reply('["matrix",["a","b"],[["mul",2,"a"],["mul",2,"b"]]]', "inverse"),
                         coding.failure("no-inverse"))
        self.assertEqual(reply(SINGULAR, "determinant"), given("0"))

    def test_what_needs_a_square_matrix_says_so_of_any_other(self):
        for operation in ("determinant", "inverse", "eigenvalues"):
            with self.subTest(operation):
                self.assertEqual(reply(WIDE, operation), coding.failure("not-square"))
        self.assertEqual(reply(WIDE, "transpose"), given('["matrix",[1,4],[2,5],[3,6]]'))
        self.assertEqual(reply(WIDE, "row-reduce"), given('["matrix",[1,0,-1],[0,1,2]]'))

    def test_each_eigenvalue_comes_as_often_as_its_multiplicity_in_order_and_checked(self):
        self.assertEqual(reply('["matrix",[1,1,0],[0,1,0],[0,0,2]]', "eigenvalues"),
                         given('["list",1,1,2]', "symbolically"))
        self.assertEqual(reply('["matrix",[3,0],[0,3]]', "eigenvalues"), given('["list",3,3]', "symbolically"))
        self.assertEqual(reply('["matrix",[5]]', "eigenvalues"), given("5", "symbolically"))
        self.assertEqual(reply('["matrix",[0,-1],[1,0]]', "eigenvalues"),
                         given('["list",["mul",-1,["constant","i"]],["constant","i"]]', "symbolically"))

    def test_eigenvalues_whose_exact_form_is_too_long_are_decimals_checked_at_points(self):
        # The companion matrix of x⁴ + x + 1, whose roots are nested
        # radicals past the length given exactly.
        found = reply('["matrix",[0,0,0,-1],[1,0,0,-1],[0,1,0,0],[0,0,1,0]]', "eigenvalues")
        self.assertTrue(found.endswith(b'"approximate":true}],"checked":"numerically"}'))
        self.assertEqual(found.count(b'"decimal"'), 8)
        for part in (b'"re"', b'"im"', b'"root"', b"failed"):
            self.assertNotIn(part, found)

    def test_what_is_not_a_matrix_and_any_argument_are_refused(self):
        for operation in ("determinant", "inverse", "transpose", "eigenvalues", "row-reduce"):
            with self.subTest(operation):
                self.assertEqual(reply('"x"', operation), coding.failure("arguments-do-not-fit"))
                self.assertEqual(reply(SQUARE, operation, '"x"'), coding.failure("arguments-do-not-fit"))


class PivotTests(unittest.TestCase):
    def test_a_determinant_that_cannot_be_told_from_zero_gives_no_inverse_and_no_reduction(self):
        singular = '["matrix",[%s,%s],[1,1]]' % (PI_SUMMED, PI)
        # The determinant is given as it is, a sum that is zero.
        self.assertIn(b'["atan",2],["atan",3]', reply(singular, "determinant"))
        larger = '["matrix",[%s,1,2,3],[%s,1,0,0],[0,1,1,0],[0,0,1,1]]' % (HIDDEN_ZERO, HIDDEN_ZERO)
        for matrix in (singular, larger):
            for operation in ("inverse", "row-reduce"):
                with self.subTest(operation, matrix=matrix):
                    self.assertEqual(reply(matrix, operation), coding.failure("could-not-do-this"))
            self.assertEqual(reply('["pow",%s,-1]' % matrix), coding.failure("could-not-do-this"))

    def test_a_pivot_that_cannot_be_told_from_zero_is_passed_over_for_one_that_can(self):
        matrix = '["matrix",[%s,1],[1,1]]' % HIDDEN_ZERO
        self.assertEqual(reply(matrix, "row-reduce"), given('["matrix",[1,0],[0,1]]'))
        self.assertIn(b'"forms"', reply(matrix, "inverse"))
        larger = '["matrix",[%s,1,2,3],[1,1,0,0],[0,1,1,0],[0,0,1,1]]' % HIDDEN_ZERO
        self.assertEqual(reply(larger, "row-reduce"), given('["matrix",[1,0,0,0],[0,1,0,0],[0,0,1,0],[0,0,0,1]]'))
        self.assertIn(b'"forms"', reply(larger, "determinant"))

    def test_a_tiny_exact_determinant_is_not_zero(self):
        tiny = '["matrix",[["div",1,%d],0],[0,1]]' % 10**30
        self.assertEqual(reply(tiny, "inverse"), given('["matrix",[%d,0],[0,1]]' % 10**30))
        self.assertEqual(reply(tiny, "row-reduce"), given('["matrix",[1,0],[0,1]]'))

    def test_a_zero_sympy_can_show_is_zero(self):
        for matrix in ('["matrix",[["sqrt",2],1],[2,["sqrt",2]]]',
                       '["matrix",[["pow",["sin","x"],2],["add",1,["mul",-1,["pow",["cos","x"],2]]]],[1,1]]'):
            with self.subTest(matrix):
                self.assertEqual(reply(matrix, "inverse"), coding.failure("no-inverse"))
                self.assertTrue(reply(matrix, "row-reduce").endswith(b',[0,0]],"approximate":false}],"checked":"no"}'))

    def test_a_pivot_with_a_name_in_it_is_read_as_the_name_is_in_general(self):
        self.assertEqual(reply('["matrix",["a",1],[1,"a"]]', "row-reduce"), given('["matrix",[1,0],[0,1]]'))


class CubicEigenvalueTests(unittest.TestCase):
    def test_a_cubics_complex_eigenvalues_are_checked_exactly(self):
        # Checked as they stood, each took minutes.
        for matrix in ('["matrix",[-5,-5,-1],[2,-1,1],[-3,4,-3]]', '["matrix",[-1,5,2],[-1,4,4],[0,-3,0]]'):
            with self.subTest(matrix):
                self.assertTrue(reply(matrix, "eigenvalues").endswith(b'"approximate":false}],"checked":"symbolically"}'))

    def test_real_eigenvalues_solve_gives_as_decimals_are_decimals(self):
        found = reply('["matrix",[1,2,3],[2,4,5],[3,5,6]]', "eigenvalues")
        self.assertTrue(found.endswith(b'"approximate":true}],"checked":"numerically"}'))
        self.assertEqual(found.count(b'"decimal"'), 3)
        self.assertNotIn(b'"i"', found)


class OrdinaryOperationTests(unittest.TestCase):
    def test_sums_products_and_powers_of_matrices_are_worked_out(self):
        other = '["matrix",[0,1],[1,0]]'
        self.assertEqual(reply('["add",%s,%s]' % (SQUARE, other)), given('["matrix",[1,3],[4,4]]'))
        self.assertEqual(reply('["mul",%s,%s]' % (SQUARE, other)), given('["matrix",[2,1],[4,3]]'))
        self.assertEqual(reply('["mul",2,%s]' % SQUARE), given('["matrix",[2,4],[6,8]]'))
        self.assertEqual(reply('["pow",%s,2]' % SQUARE), given('["matrix",[7,10],[15,22]]'))
        self.assertEqual(reply('["pow",%s,-1]' % SQUARE),
                         given('["matrix",[-2,1],[["div",3,2],["div",-1,2]]]'))

    def test_sizes_that_do_not_fit_say_so(self):
        self.assertEqual(reply('["mul",%s,%s]' % (SQUARE, WIDE.replace("[4,5,6]", "[4,5,6],[7,8,9]"))),
                         coding.failure("shapes-do-not-fit"))
        self.assertEqual(reply('["add",%s,%s]' % (SQUARE, WIDE)), coding.failure("shapes-do-not-fit"))
        self.assertEqual(reply('["pow",%s,2]' % WIDE), coding.failure("not-square"))
        self.assertEqual(reply('["pow",%s,-1]' % SINGULAR), coding.failure("no-inverse"))


if __name__ == "__main__":
    unittest.main()
