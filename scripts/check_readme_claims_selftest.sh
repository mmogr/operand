#!/bin/sh
# For a `make check-claims` that passes a claim nothing keeps true: a marker
# that names no test or no check, one with a slip in it, or a claim with none.
# Each plant changes docs/what-is-true-today.md, README.md, a test or the
# Makefile in the fixture scripts/selftest_fixture.sh builds, whose claims and
# tests are written here.
set -eu

selftest=check_readme_claims_selftest
# shellcheck source=scripts/selftest_fixture.sh
. "$(dirname "$0")/selftest_fixture.sh"

page=docs/what-is-true-today.md
tests=Tests/ExpressionCoreTests/Planted.swift
c="check_readme_claims: "

# The fixture's own claims and tests, each form of them in use, must pass.
# The backticks are the page's and Swift's own.
# shellcheck disable=SC2016
printf '%s\n' '# Planted' '' 'A marker is `<!-- test: Planted.shown -->`.' '' \
	'- A claim over' '  two lines. <!-- test: ExpressionCoreTests.planted -->' \
	'- Two things keep it. <!-- test: ExpressionCoreTests.named --> <!-- gate: scripts/check_no_network.sh -->' \
	'1. Numbered. <!-- gate: scripts/check_swift_reads.sh -->' > "$fixture/$page"
printf '%s\n' '# Planted' '' '- A claim. <!-- test: ExpressionCoreTests.planted -->' > "$fixture/README.md"
cat > "$fixture/$tests" <<'SWIFT'
import Testing

@Test func planted() {}

struct Planted {
    @Test("func fake()", arguments: [1, 2])
    @MainActor
    func named(value: Int) async throws {}
}

func helper() {}
// @Test func commented() {}
let text = "@Test func quoted() {}"
SWIFT
git -C "$fixture" add -A
git -C "$fixture" -c user.name=selftest -c user.email=selftest@invalid -c commit.gpgsign=false \
	-c core.hooksPath=/dev/null commit -q -m claims
if make -C "$fixture" -s check-claims > "$scratch/log" 2>&1; then
	echo "make check-claims passes claims whose tests and checks exist"
else
	echo "$selftest: make check-claims failed on claims whose tests and checks exist:" >&2
	cat "$scratch/log" >&2
	failed=1
fi

for name in missing helper commented quoted fake; do
	edit $page 'ExpressionCoreTests\.planted' "ExpressionCoreTests.$name"
	judge check-claims "$c$page:6: no function $name marked @Test in a file under Tests/ExpressionCoreTests" "a marker for $name, which is no test"
done
edit $page 'ExpressionCoreTests\.planted' 'ExpressionCore.planted'
judge check-claims "$c$page:6: no function planted marked @Test in a file under Tests/ExpressionCore$" "a test under another target"
edit $tests '^@Test func planted' '@Test func renamed'
judge check-claims "$c$page:6: no function planted marked @Test" "a test renamed under its claim"
mkdir "$fixture/Tests/PlantedTests"
git -C "$fixture" mv $tests Tests/PlantedTests/Planted.swift
judge check-claims "$c$page:6: no function planted marked @Test" "a test moved to another target"

edit $page 'check_no_network\.sh' 'check_planted.sh'
judge check-claims "$c$page:7: make enforce does not run scripts/check_planted\\.sh" "a check that does not exist"
edit $page 'check_no_network\.sh' 'check_workflows.sh'
judge check-claims "$c$page:7: make enforce does not run scripts/check_workflows\\.sh" "a check make enforce does not run"
edit Makefile '^(CHECKS := .*) check-network' '\1'
judge check-claims "$c$page:7: make enforce does not run scripts/check_no_network\\.sh" "a check dropped from make enforce"

plant check-claims "$c$page:9: a claim with no marker" $page '- Planted.'
plant check-claims "$c$page:9: a claim with no marker" $page '- Planted.

<!-- test: ExpressionCoreTests.planted -->'
for slip in 'tests: ExpressionCoreTests.planted' 'test: planted' 'test: ExpressionCoreTests.planted()' 'gate: check-network' 'TODO'; do
	plant check-claims "$c$page:9: a comment that is not a marker: <!-- " $page "- Planted. <!-- $slip -->"
done
plant check-claims "${c}README\\.md:[0-9]+: no function missing marked @Test" README.md '<!-- test: ExpressionCoreTests.missing -->'

plant check-claims "${c}README\\.md:4: a claim with no marker" README.md '- Planted.'

printf '# Planted\n' > "$fixture/$page"
judge check-claims "$c$page: no claim" "a page with no claim"
rm "${fixture:?}/${page:?}"
judge check-claims "$c$page: cannot read it" "the page taken out"
rm "${fixture:?}/README.md"
judge check-claims "${c}README\\.md: cannot read it" "the README taken out"

# Through make enforce: this check runs, and runs after another that fails.
expect $page ':9: a claim with no marker' '- Planted.'
expect Sources/ExpressionCore/Import.swift ':1: ExpressionCore imports SwiftUI' 'import SwiftUI'
refuses enforce

finish
