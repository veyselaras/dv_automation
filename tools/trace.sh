#!/usr/bin/env bash
# trace.sh: matrix requirement -> VP -> test case -> test -> result -> logs (log/trace.csv, opens in Excel) and what is still open.
#           vp/update.csv: what has to be added to the VP because of the approved test cases.
. "$(dirname "$0")/common.sh"
HEADER='req;listed_in_the_vp_under;test_case;state;vp_test;test_file;last_run;result;checks;rtl;accepted_by;acceptance_date;independent_reviewer;review_record;logs_with_a_check_of_the_requirement'
UPDATE='vp_test;req;what;steps;expected_result;test_case;state'
rm -f log/trace.csv vp/update.csv; open=0; none=''; not_in_vp=0; by_other=0; total=0; finished=0
last_result() { csv_read log/results.csv 2>/dev/null | awk -F'\t' -v t="$1" '
  $2 == t { s[$4] = $5; k[$4] = $9; date = $1; rtl = $11 }
  END { for (i in s) { n++; if (s[i] == "PASS") p++; if (min == "" || k[i] + 0 < min) min = k[i] + 0 } if (n) printf "%s\t%d/%d passed\t%s\t%s", date, p, n, min, rtl; else printf "\t\t\t" }'; }
tools/req_log.sh > /dev/null 2>&1      # log/req_log.csv
logs_of() { csv_read log/req_log.csv 2>/dev/null | R="$1" T="$2" awk -F'\t' '$1 == ENVIRON["R"] && $3 == ENVIRON["T"] && $2 ~ /^log\// { if (!($2 in n)) log_[++m] = $2; n[$2] += $6 }
  END { for (i = 1; i <= m; i++) s = s (i > 1 ? ", " : "") log_[i] " (" n[log_[i]] " checks)"; print s }'; }      # <req> <tc>
last_field() { csv_read "$1" 2>/dev/null | awk -F'\t' -v t="$2" -v a="$3" '$2 == t { x = $a } END { printf "%s", x }'; }
for f in req/*.txt; do
  [ -f "$f" ] || die 'the folder req/ is empty. First run: %s' 'tools/split_reqs.sh'
  r=$(basename "$f" .txt); total=$((total + 1)); found=0; all_done=1; in_vp=''
  if vp_there; then in_vp=$(vp_of "$r" | paste -sd'|' - | sed 's/|/ | /g'); [ -n "$in_vp" ] || no_test "$r" || { in_vp='NOT IN THE VP'; not_in_vp=$((not_in_vp + 1)); }; fi
  for y in tc/*/*.yaml; do
    [ -f "$y" ] || continue
    req_ids "$y" | grep -q -x -F -- "$r" || continue
    found=1; tc=$(tc_name "$y"); d=$(basename "$(dirname "$y")"); [ "$d" = 'done' ] || all_done=0
    s=$(last_result "$tc"); t=''; [ -f "tests/generated/$tc.svh" ] && t="tests/generated/$tc.svh"
    csv_add log/trace.csv "$HEADER" "$r" "$in_vp" "$tc" "$d" "$(yaml_get "$y" vp_test | one_line)" "$t" "$(printf '%s' "$s" | cut -f1)" "$(printf '%s' "$s" | cut -f2)" "$(printf '%s' "$s" | cut -f3)" \
      "$(printf '%s' "$s" | cut -f4)" "$(last_field log/accepted.csv "$tc" 4)" "$(last_field log/accepted.csv "$tc" 1)" "$(last_field log/independent_review.csv "$tc" 3)" "$(last_field log/independent_review.csv "$tc" 4)" "$(logs_of "$r" "$tc")"
  done
  if [ "$found" = 0 ] && no_test "$r"; then by_other=$((by_other + 1)); csv_add log/trace.csv "$HEADER" "$r" "$in_vp" 'NOT BY A TEST' '' '' '' '' '' '' '' '' '' '' '' ''
  elif [ "$found" = 0 ]; then none="$none $r"; csv_add log/trace.csv "$HEADER" "$r" "$in_vp" 'NO TEST CASE' '' '' '' '' '' '' '' '' '' '' '' ''
  elif [ "$all_done" = 1 ]; then finished=$((finished + 1)); fi
done
say 'Requirements: %s, with all test cases done: %s, without a test case: %s' "$total" "$finished" "$(printf '%s' "$none" | wc -w)"
[ -n "$none" ] && say 'Without a test case:%s' "$none"
[ "$by_other" = 0 ] || say 'Not verified by a test (NO_TEST in settings.sh): %s' "$by_other"
for y in tc/*/*.yaml; do
  [ -f "$y" ] || continue
  for r in $(req_ids "$y"); do [ -f "req/$r.txt" ] || { say 'Requirement that is not in the list: %s (%s)' "$r" "$(tc_name "$y")"; open=1; }; done
done
for t in tests/generated/*.svh; do
  [ -f "$t" ] || continue; tc=$(basename "$t" .svh); tc_find "$tc" > /dev/null 2>&1 || { say 'Test without a test case: %s' "$t"; open=1; }
done
lines() { yaml_get "$y" "$1" | sed 's/^[ ]*- *//' | tr '\t' ' ' | paste -sd "$(printf '\036')" -; }      # one cell with line breaks
if vp_there; then      # approved test cases that the VP does not have yet, sorted by the test of the VP
  for y in tc/*/*.yaml; do
    [ -f "$y" ] || continue; case "$y" in tc/draft/*) continue ;; esac
    s=$(vp_state "$y"); case "$s" in NEW) what='new test'; ids=$(req_ids "$y") ;; MISSING*) what='add the requirement to this test'; ids=${s#MISSING} ;; *) continue ;; esac
    t=$(yaml_get "$y" vp_test | one_line)
    for r in $ids; do
      printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "${t#NEW }" "$r" "$what" "$(lines stimulus)" "$(lines expected)" "$(tc_name "$y")" "$(basename "$(dirname "$y")")"
    done
  done | sort > log/.vp_update
  n=$(wc -l < log/.vp_update); csv_write vp/update.csv "$UPDATE" < log/.vp_update; rm -f log/.vp_update
  say 'Requirements that are not in the VP: %s. Rows to add to the VP: %s (%s)' "$not_in_vp" "$n" 'vp/update.csv'
fi
say 'Matrix: %s' 'log/trace.csv'; exit "$open"
