#!/usr/bin/env bash
# fail_digest.sh <tc>: everything needed to analyze a failing test in one output: result, log around the first error, test case, code.
. "$(dirname "$0")/common.sh"
[ $# -eq 1 ] || die 'Usage: %s' 'tools/fail_digest.sh <tc>'
for_model
tc=$(tc_name "$1"); state=$(tc_find "$tc") || exit 1; d="log/$tc"; t="tests/generated/$tc.svh"
echo "## Test case: $tc (state: $state)"
[ -f "$d/result.tsv" ] || { echo "There is no result of a run. Last outputs:"; tail -n 20 "$d"/{unauthorized,missing,check,compile}.txt 2>/dev/null; }
echo; echo "## Run"; grep -E '^(date|vsim|rtl|tb)=' "$d/info.txt" 2>/dev/null
[ -f "$d/result.tsv" ] && awk -F'\t' '{ printf "seed %s: %s UVM_ERROR=%s UVM_FATAL=%s checks=%s %s\n", $1, $2, $3, $4, $6, $7 }' "$d/result.tsv"
s=$(awk -F'\t' '$2 != "PASS" { print $1; exit }' "$d/result.tsv" 2>/dev/null)
if [ -n "$s" ]; then
  l="$d/seed_$s.log"; first=$(grep -a -n -m1 -E '^#?[[:space:]]*(UVM_(ERROR|FATAL)[^:]*[@(]|\*\* (Error|Fatal)|%Error)' "$l" | cut -d: -f1)
  k=${RUN_CMD//@TEST@/$tc}; echo "to reproduce: ${k//@SEED@/$s}"
  echo; echo "## Log: $l (first error in line ${first:-none}, up to 25 lines before and 10 after it)"
  from=$(grep -a -n -m1 '\[RNTST\]' "$l" | cut -d: -f1); from=${from:-1}      # do not show the compile lines before the test starts
  if [ -n "$first" ]; then [ $((first - 25)) -gt "$from" ] && from=$((first - 25)); [ "$from" -le "$first" ] || from=$first; sed -n "${from},$((first + 10))p" "$l" | tr -d '\r' | cut -c1-260; else tail -n 30 "$l" | tr -d '\r' | cut -c1-260; fi
  echo; echo "## All error lines (first 15)"; grep -a -E '^#?[[:space:]]*(UVM_(ERROR|FATAL)[^:]*[@(]|\*\* (Error|Fatal)|%Error)' "$l" | tr -d '\r' | cut -c1-260 | head -15
  echo; echo "## Figures of the checkers (same log)"; grep -a -o -E '(CHECKS_REQ|SCOREBOARD|SUBSCRIBER|NOT_MEASURED|ADAPTER) .*' "$l" | tr -d '\r'
fi
case "$state" in fail|not_compiled) echo; echo "## Group of this failure"; tools/triage.sh --about "$tc" ;; esac
echo; echo "## Content of the test case"; grep -v -E '^(#|approved_by:|approval_date:)' "tc/$state/$tc.yaml" | tr -d '\r'
[ -f "$t" ] && { echo; echo "## Test code: $t"; cat -n "$t" | tr -d '\r'; }
exit 0
