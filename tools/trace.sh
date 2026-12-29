#!/usr/bin/env bash
# trace.sh: matrix requirement -> test case -> test -> result (log/trace.csv, opens in Excel) and what is still open.
. "$(dirname "$0")/common.sh"
HEADER='req;test_case;state;test_file;last_run;result;checks;rtl;accepted_by;acceptance_date;independent_reviewer;review_record'
rm -f log/trace.csv; open=0; none=''; total=0; finished=0
last_result() { csv_read log/results.csv 2>/dev/null | awk -F'\t' -v t="$1" '
  $2 == t { s[$4] = $5; k[$4] = $9; date = $1; rtl = $11 }
  END { for (i in s) { n++; if (s[i] == "PASS") p++; if (min == "" || k[i] + 0 < min) min = k[i] + 0 } if (n) printf "%s\t%d/%d passed\t%s\t%s", date, p, n, min, rtl; else printf "\t\t\t" }'; }
last_field() { csv_read "$1" 2>/dev/null | awk -F'\t' -v t="$2" -v a="$3" '$2 == t { x = $a } END { printf "%s", x }'; }
for f in req/*.txt; do
  [ -f "$f" ] || die 'the folder req/ is empty. First run: %s' 'tools/split_reqs.sh'
  r=$(basename "$f" .txt); total=$((total + 1)); found=0; all_done=1
  for y in tc/*/*.yaml; do
    [ -f "$y" ] || continue
    req_ids "$y" | grep -q -x -F -- "$r" || continue
    found=1; tc=$(tc_name "$y"); d=$(basename "$(dirname "$y")"); [ "$d" = 'done' ] || all_done=0
    s=$(last_result "$tc"); t=''; [ -f "tests/generated/$tc.svh" ] && t="tests/generated/$tc.svh"
    csv_add log/trace.csv "$HEADER" "$r" "$tc" "$d" "$t" "$(printf '%s' "$s" | cut -f1)" "$(printf '%s' "$s" | cut -f2)" "$(printf '%s' "$s" | cut -f3)" \
      "$(printf '%s' "$s" | cut -f4)" "$(last_field log/accepted.csv "$tc" 4)" "$(last_field log/accepted.csv "$tc" 1)" "$(last_field log/independent_review.csv "$tc" 3)" "$(last_field log/independent_review.csv "$tc" 4)"
  done
  if [ "$found" = 0 ]; then none="$none $r"; csv_add log/trace.csv "$HEADER" "$r" 'NO TEST CASE' '' '' '' '' '' '' '' '' '' ''
  elif [ "$all_done" = 1 ]; then finished=$((finished + 1)); fi
done
say 'Requirements: %s, with all test cases done: %s, without a test case: %s' "$total" "$finished" "$(printf '%s' "$none" | wc -w)"
[ -n "$none" ] && say 'Without a test case:%s' "$none"
for y in tc/*/*.yaml; do
  [ -f "$y" ] || continue
  for r in $(req_ids "$y"); do [ -f "req/$r.txt" ] || { say 'Requirement that is not in the list: %s (%s)' "$r" "$(tc_name "$y")"; open=1; }; done
done
for t in tests/generated/*.svh; do
  [ -f "$t" ] || continue; tc=$(basename "$t" .svh); tc_find "$tc" > /dev/null 2>&1 || { say 'Test without a test case: %s' "$t"; open=1; }
done
say 'Matrix: %s' 'log/trace.csv'; exit "$open"
