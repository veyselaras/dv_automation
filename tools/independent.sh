#!/usr/bin/env bash
# independent.sh <tc> <reviewer> "<review record no. / note>": records the result of the independent review -> done
#   The reviewer cannot be the person who approved or accepted the test. If the review rejects the test, use ./reject.sh.
. "$(dirname "$0")/common.sh"
by_person
[ $# -eq 3 ] && [ -n "$2" ] && [ -n "$3" ] || die 'Usage: %s' 'tools/independent.sh <tc> <reviewer> "<review record no.>"'
need_english "$3"
tc=$(tc_name "$1"); state=$(tc_find "$tc") || exit 1
[ "$state" = independent_review ] || die '%s is not in independent_review (%s)' "$tc" "$state"
y="tc/$state/$tc.yaml"; t="tests/generated/$tc.svh"
acc=$(csv_read log/accepted.csv | awk -F'\t' -v t="$tc" '$2 == t' | tail -1)
[ -n "$acc" ] || die 'there is no record of %s in log/accepted.csv' "$tc"
lower() { printf '%s' "$1" | tr 'A-Z' 'a-z' | one_line; }
for k in "$(yaml_get "$y" approved_by)" "$(printf '%s' "$acc" | cut -f4)"; do
  [ "$(lower "$k")" != "$(lower "$2")" ] || die "'%s' approved or accepted this test and does not count as independent" "$2"
done
[ "$(printf '%s' "$acc" | cut -f5)" = "$(sha "$t")" ] || die 'the test has changed since it was accepted'
[ "$(printf '%s' "$acc" | cut -f6)" = "$(sha "$y")" ] || die 'the test case has changed since it was accepted'
csv_add log/independent_review.csv 'date;tc;reviewer;record;test_sha' "$(now)" "$tc" "$2" "$3" "$(sha "$t")"
tc_move "$tc" 'done' && echo "$tc -> done"
