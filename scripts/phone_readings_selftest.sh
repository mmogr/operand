#!/bin/sh
# For a reader of the app's intervals that gives other figures than its log
# holds, counts a line that is not one, or passes a log with none. Runs `make
# phone-readings` on fixtures/phone-readings.log, which is 51 lines of the
# console of the app started in a simulator, less their carriage returns: its
# launch, and a graph as a test of touch panned it, among what else the system
# and XCTest wrote there.
# Then on made-up logs, one for each thing a log may hold. What is expected
# is the reader's literal text.
# shellcheck disable=SC2016
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
failed=0
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
log=$scratch/log

# reading <log>: what `make phone-readings` says of it, in `said`, and whether
# it passed, in `status`.
reading() {
	status=0
	make -C "$root" -s phone-readings LOG="$1" > "$scratch/said" 2>&1 || status=$?
}

# gives <what> <lines>: expects the reader to pass on `log` and to say exactly
# <lines> after its first line, which names the log.
gives() {
	reading "$log"
	printf '%s\n' "$2" > "$scratch/expected"
	if [ "$status" = 0 ] && sed 1d "$scratch/said" | cmp -s - "$scratch/expected"; then
		echo "phone_readings: $1"
	else
		echo "phone_readings_selftest: $1: exit $status, and it said:" >&2
		cat "$scratch/said" >&2
		failed=1
	fi
}

# refuses <what> <words> [log]: expects the reader to fail on `log`, or on the
# log named, with a line holding <words>.
refuses() {
	reading "${3-$log}"
	if [ "$status" != 0 ] && grep -Fq -- "$2" "$scratch/said"; then
		echo "phone_readings: refuses $1"
	else
		echo "phone_readings_selftest: $1: exit $status with no line holding '$2':" >&2
		cat "$scratch/said" >&2
		failed=1
	fi
}

cp "$root/fixtures/phone-readings.log" "$log"
kept='              count     median       95th    longest
First frame       1     99.735     99.735     99.735
Engine ready      1   1577.622   1577.622   1577.622
Redraw           17      1.207      1.342      1.342
Sample curve     13      2.074     25.303     25.303
At launch `First frame` ended before `Engine ready` did: `First frame` took 99.735 ms and `Engine ready` 1577.622 ms.'
gives "the figures of the log kept with the tests" "$kept"
grep -q "^phone_readings: 32 intervals in " "$scratch/said" ||
	{ echo "phone_readings_selftest: the first line does not count the intervals: $(sed -n 1p "$scratch/said")" >&2; failed=1; }

# As a console that ends each line with a carriage return and a line feed.
sed "s/\$/$(printf '\r')/" "$root/fixtures/phone-readings.log" > "$log"
gives "the same of a log whose lines end in a carriage return" "$kept"

# 95 in 100 of 20 readings are 19 of them, and of 21 are 20.
for count in 19 20 21; do
	seq 1 "$count" | sed 's/.*/[graph] interval Redraw &.000 ms/' > "$scratch/$count"
done
cp "$scratch/19" "$log"
gives "the longest of 19 as their 95th percentile" '        count     median       95th    longest
Redraw     19     10.000     19.000     19.000
The launch is not read: the log holds no `First frame` or `Engine ready`.'
cp "$scratch/20" "$log"
gives "the 19th of 20 as their 95th percentile, and the mean of the middle two as their median" '        count     median       95th    longest
Redraw     20     10.500     19.000     20.000
The launch is not read: the log holds no `First frame` or `Engine ready`.'
cp "$scratch/21" "$log"
gives "the 20th of 21 as their 95th percentile" '        count     median       95th    longest
Redraw     21     11.000     20.000     21.000
The launch is not read: the log holds no `First frame` or `Engine ready`.'

# Whatever comes before the line, and readings out of order.
cat > "$log" <<'LOG'
interval Sample curve 7.250 ms
2026-01-01 00:00:00.000000+0000 Operand[1:2] [graph] interval Sample curve 0.007 ms
2026-01-01 00:00:00.000 Df Operand[1:2] [com.mattogrady.operand:graph] interval Sample curve 61000.000 ms
	interval Redraw 2.000 ms
LOG
gives "a line with anything before it, by its name" '              count     median       95th    longest
Sample curve      3      7.250  61000.000  61000.000
Redraw            1      2.000      2.000      2.000
The launch is not read: the log holds no `First frame` or `Engine ready`.'

cat > "$log" <<'LOG'
[engine] interval Engine ready 90.000 ms
[launch] interval First frame 250.500 ms
LOG
gives "the engine as ready first where its line comes first" '              count     median       95th    longest
Engine ready      1     90.000     90.000     90.000
First frame       1    250.500    250.500    250.500
At launch `Engine ready` ended before `First frame` did: `First frame` took 250.500 ms and `Engine ready` 90.000 ms.'

printf '%s\n' '[launch] interval First frame 250.500 ms' > "$log"
gives "no launch of a log cut short before the engine is ready" '             count     median       95th    longest
First frame      1    250.500    250.500    250.500
The launch is not read: the log holds no `Engine ready`.'

cat > "$log" <<'LOG'
[launch] interval First frame 250.500 ms
[engine] interval Engine ready 1900.000 ms
[launch] interval First frame 150.500 ms
[engine] interval Engine ready 2100.000 ms
LOG
gives "no launch of a log of two" '              count     median       95th    longest
First frame       2    200.500    250.500    250.500
Engine ready      2   2000.000   2100.000   2100.000
The launch is not read: the log holds 2 of `First frame` and 2 of `Engine ready`, and a launch has one of each.'

# Lines that are near the form and not in it, with one that is.
cat > "$log" <<'LOG'
[graph] interval Redraw 1.5 ms
[graph] interval Redraw 1.500
[graph] interval Redraw 1.500 ms later
[graph] subinterval Redraw 1.500 ms
[graph] interval 1.500 ms
[graph] interval Redraw -1.500 ms
[graph] Interval Redraw 1.500 ms
{"eventMessage":"interval Redraw 1.500 ms"}
[graph] interval Redraw 3.125 ms
LOG
gives "only the line that is in the form" '        count     median       95th    longest
Redraw      1      3.125      3.125      3.125
The launch is not read: the log holds no `First frame` or `Engine ready`.'

sed '$d' "$log" > "$scratch/near"
refuses "a log with no line in the form" "holds no line that ends \`interval <name> <milliseconds> ms\`, in 8 lines" "$scratch/near"
grep -v ' interval ' "$root/fixtures/phone-readings.log" > "$scratch/release"
refuses "the kept log without its intervals, as a release build writes it" "a release build writes none" "$scratch/release"
: > "$scratch/empty"
refuses "an empty log" "holds no line" "$scratch/empty"
refuses "a log that is not there" "cannot read $scratch/absent: No such file or directory" "$scratch/absent"
refuses "a folder" "cannot read $scratch: Is a directory" "$scratch"
refuses "no log named" "name the log to read, as \`make phone-readings LOG=<file>\`" ""

exit "$failed"
