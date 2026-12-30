#!/usr/bin/env bash
# reject.sh <tc> <code> "<short explanation in English>" [minutes]
#   Records it (log/rejected.csv), writes the explanation into the test case, moves the test to tests/rejected/ and sends the
#   test case back. If the same test case is rejected a second time, it is not given to the AI again and is marked "WRITE BY HAND".
#   An explanation that starts with "requirement changed" is not a mistake of the AI and does not count.
. "$(dirname "$0")/tools/common.sh"
by_person
CODES='R1 wrong_expected_result draft
R2 ambiguous_requirement draft
R3 missing_boundary_case draft
R4 wrong_stimulus approved
R5 fake_check approved
R6 wrong_place_or_time approved
R8 checker_error waiting_checker
R9 rule_violation approved
R10 other draft'
usage() { say 'Usage: %s' './reject.sh <tc> <code> "<short explanation in English>" [minutes]'; echo "$CODES" | awk '{ printf "  %-4s %-24s -> %s\n", $1, $2, $3 }'; exit 1; }
[ $# -ge 2 ] || usage
tc=$(tc_name "$1"); code=$(printf '%s' "$2" | tr 'r' 'R'); text=${3:-}
read -r _ name target < <(echo "$CODES" | grep -E "^$code ") || { say 'Unknown code: %s' "$2"; usage; }
[ -n "${text// /}" ] || die 'the explanation cannot be empty: the model reads it when it writes the test again'
need_english "$text"
state=$(tc_find "$tc") || exit 1
case "$state" in draft|approved|waiting_checker) die "%s is in '%s', there is no test to reject" "$tc" "$state" ;; esac
y="tc/$state/$tc.yaml"; t="tests/generated/$tc.svh"; info_file="log/$tc/info.txt"
info() { sed -n "s/^$1=//p" "$info_file" 2>/dev/null | head -1; }

nth=$(( $(csv_read log/rejected.csv 2>/dev/null | awk -F'\t' -v t="$tc" '$2 == t && $5 !~ /^requirement changed/' | wc -l) + 1 ))
case "$text" in 'requirement changed'*) nth=0 ;; esac
csv_add log/rejected.csv 'date;tc;req;code;explanation;model;skill;count;from' \
  "$(now)" "$tc" "$(req_ids "$y" | tr '\n' ' ')" "$code $name" "$text" "$(info author)" "$(info skill)" "$nth" "$state"
[ -n "${4:-}" ] && csv_add log/time.csv 'date;tc;step;seconds' "$(now)" "$tc" review "$(( $4 * 60 ))"

tools/technique.sh used "$tc" rejected "$code $name" "$text"
if [ -n "$LIBRARY" ]; then tools/library.sh lesson "$tc" "$code $name" "$text"; tools/library.sh forget "$tc"; fi
entry="$code $name: $text"
earlier=$(yaml_get "$y" reject_note | one_line); earlier=${earlier#WRITE BY HAND | }
[ -n "$earlier" ] && entry="$entry | earlier: $earlier"
if [ "$nth" -ge 2 ]; then entry="WRITE BY HAND | $entry"; fi
yaml_set "$y" reject_note "$entry"
if [ "$target" = draft ]; then yaml_set "$y" approved_by ''; yaml_set "$y" approval_date ''; fi     # needs a new approval
if [ -f "$t" ]; then
  mkdir -p tests/rejected; e="tests/rejected/$tc.$(date +%Y%m%d_%H%M%S).svh"; mv "$t" "$e"; say 'the test was kept: %s' "$e"
fi
if [ -f "reviews/$tc.md" ]; then mkdir -p log/archive; mv "reviews/$tc.md" "log/archive/$tc.rejected$nth.md"; fi
tc_move "$tc" "$target" && say '%s -> %s (%s, reject no. %s)' "$tc" "$target" "$code $name" "$nth"
[ "$nth" -ge 2 ] && say 'WRITE BY HAND: this test case will not be given to the AI again. Write the test as %s, then: %s' "tests/generated/$tc.svh" "./nightly.sh --rerun $tc"
exit 0
