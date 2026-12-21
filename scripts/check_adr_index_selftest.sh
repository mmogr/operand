#!/bin/sh
# For a `make check-adrs` that passes a decision or a log
# docs/adr/README.md does not list, or lists wrongly. Each plant changes
# docs/adr in the fixture scripts/selftest_fixture.sh builds, where the index
# is written here, so one that is stale in the tree fails the check alone.
set -eu

selftest=check_adr_index_selftest
# shellcheck source=scripts/selftest_fixture.sh
. "$(dirname "$0")/selftest_fixture.sh"

index=docs/adr/README.md
c='check_adr_index: '

# The fixture's decisions are one decision and one log of its own.
git -C "$fixture" rm -rq docs/adr
mkdir -p "$fixture/docs/adr"
printf '# ADR 0001: Planted\n\nText.\n' > "$fixture/docs/adr/0001-planted.md"
printf '# Log 0002: planted\n' > "$fixture/docs/adr/log-0002.md"
printf '%s\n' '# Decisions' '' '- [ADR 0001: Planted](0001-planted.md)' '- [Log 0002: planted](log-0002.md)' > "$fixture/$index"
git -C "$fixture" add -A
git -C "$fixture" -c user.name=selftest -c user.email=selftest@invalid -c commit.gpgsign=false \
	-c core.hooksPath=/dev/null commit -q -m index
if make -C "$fixture" -s check-adrs > "$scratch/log" 2>&1; then
	echo "make check-adrs passes an index that lists a decision and a log"
else
	echo "$selftest: make check-adrs failed on an index that lists every file:" >&2
	cat "$scratch/log" >&2
	failed=1
fi

plant check-adrs "${c}docs/adr/0003-planted\\.md: not listed" docs/adr/0003-planted.md '# ADR 0003: Planted'
plant check-adrs "${c}docs/adr/log-0003\\.md: not listed" docs/adr/log-0003.md '# Log 0003: planted'
edit $index '^- \[Log 0002.*\n' ''
judge check-adrs "${c}docs/adr/log-0002\\.md: not listed" "a log taken out of the index"
edit docs/adr/0001-planted.md 'Planted$' 'Renamed'
judge check-adrs "${c}docs/adr/0001-planted\\.md: not listed in docs/adr/README\\.md as: - \\[ADR 0001: Renamed\\]" "a decision renamed since it was listed"
plant check-adrs "$c$index: an item that names no file" $index '- [ADR 0009: Planted](0009-planted.md)'
git -C "$fixture" rm -q $index
judge check-adrs "${c}cannot read $index" "the index taken out"
git -C "$fixture" rm -q docs/adr/0001-planted.md docs/adr/log-0002.md
printf '# Decisions\n' > "$fixture/$index"
judge check-adrs "${c}git lists no decision" "no decision at all"

# Through make enforce: this check runs, and runs after another that fails.
expect docs/adr/0003-planted.md ': not listed' '# ADR 0003: Planted'
expect Sources/ExpressionCore/Import.swift ':1: ExpressionCore imports SwiftUI' 'import SwiftUI'
refuses enforce

finish
