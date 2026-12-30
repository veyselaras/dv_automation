#!/usr/bin/env bash
# req_log.sh                        which log checked which requirement: the last run of each test and the newest official run -> log/req_log.csv (Excel)
# req_log.sh <log or folder...>     the same for other logs, for example of your existing regression -> log/req_log_other.csv
# req_log.sh <Req ID or test...>    shows the logs of a requirement, or the requirements of a test
#   Everything comes from the logs: the numbers of the checkers (lines CHECKS_REQ). If a log has none, the messages that name a requirement are
#   counted: UVM_INFO as passed, UVM_ERROR and UVM_FATAL as failed ("messages" in the last column).
# Option -o <file>: where the list goes
. "$(dirname "$0")/common.sh"
HEADER='req;log;test;seed;checker;checks;failed;result_of_the_log;line_of_the_first_check;line_of_the_first_error;listed_in_the_test_case;counted_by'
case "${1:-}" in -h|--help) sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;; esac
out=''; [ "${1:-}" != -o ] || { out=$2; shift 2; }
tmp=$(mktemp -d) || exit 1; trap 'rm -rf "$tmp"' EXIT
mkdir -p log
ask=''; for a in "$@"; do if [ ! -e "$a" ]; then ask="$ask $a"; fi; done      # names of requirements and tests, not files
[ -z "$ask" ] || set --
if [ $# -eq 0 ]; then
  newest=$(ls -d official/*/ 2>/dev/null | tail -1); out=${out:-log/req_log.csv}
  # shellcheck disable=SC2086
  { find log -mindepth 2 -maxdepth 2 -name 'seed_*.log' ! -path 'log/archive/*' 2>/dev/null | sort; [ -z "$newest" ] || find "$newest" -name '*.log' | sort; } > "$tmp/logs"
else
  out=${out:-log/req_log_other.csv}
  for f in "$@"; do if [ -d "$f" ]; then find "$f" -type f \( -name '*.log' -o -name '*.txt' -o -name '*.out' -o -name 'transcript*' \) | sort; else printf '%s\n' "$f"; fi; done > "$tmp/logs"
fi
for r in req/*.txt; do [ -f "$r" ] && basename "$r" .txt; done > "$tmp/known"
matters='^## |\[DV_COUNT\]|\[RNTST\] Running test |--- UVM Report Summary ---|^#?[[:space:]]*UVM_(ERROR|FATAL)|^#?[[:space:]]*\*\* (Error|Fatal)|%Error|^#?[[:space:]]*Errors: [0-9]|[Ss][Vv]_?[Ss][Ee][Ee][Dd]'
while IFS= read -r f; do printf '\001%s\n' "$f"; grep -a -n -E "$matters|$REQ_PATTERN" "$f"; done < "$tmp/logs" |
  PATTERN="$REQ_PATTERN" KNOWN="$tmp/known" awk -f tools/req_log.awk > "$tmp/all"
grep -a "^$(printf '\002')" "$tmp/all" | tr -d '\002' > "$tmp/runs"; grep -a -v "^$(printf '\002')" "$tmp/all" | sort -t"$(printf '\t')" -k1,1 -k2,2 -k5,5 > "$tmp/rows"

if [ -n "$ask" ]; then
  for a in $ask; do
    a=$(tc_name "$a"); A="$a" awk -F'\t' '$1 == ENVIRON["A"] || $3 == ENVIRON["A"]' "$tmp/rows" > "$tmp/hit"
    [ -s "$tmp/hit" ] || { say '%s: no log checks it' "$a"; continue; }
    printf '%s\n' "$a"
    while IFS=$'\t' read -r r f test _ checker checks bad state line wrong own _; do
      [ "$bad" = 0 ] || [ "$wrong" = - ] || line=$wrong
      [ "$own" != no ] || state="$state, $(say 'not the subject of this test case')"
      say '  %s  %s:%s  %s check(s) by %s, %s failed, log: %s' "$([ "$r" = "$a" ] && printf '%s' "$test" || printf '%s' "$r")" "$f" "$line" "$checks" "$checker" "$bad" "$state"
    done < "$tmp/hit"
  done
  exit 0
fi

cut -f1 "$tmp/rows" | sort -u > "$tmp/checked"; none=''; n_none=0
while IFS= read -r r; do grep -q -x -F -- "$r" "$tmp/checked" && continue; if no_test "$r"; then printf '%s\tNOT BY A TEST\n' "$r"; else printf '%s\tNO LOG\n' "$r"; fi; done < "$tmp/known" > "$tmp/gaps"
n_none=$(grep -c 'NO LOG$' "$tmp/gaps"); none=$(grep 'NO LOG$' "$tmp/gaps" | cut -f1 | head -10 | tr '\n' ' ')
sort -t"$(printf '\t')" -k1,1 -k2,2 -k5,5 "$tmp/rows" "$tmp/gaps" | csv_write "$out" "$HEADER"
say '%s log(s) of tests, %s requirement(s) were checked in them' "$(wc -l < "$tmp/runs")" "$(grep -c -v -x NO_REQ "$tmp/checked")"
[ "$n_none" = 0 ] || say 'Requirements that no log checks: %s: %s' "$n_none" "$none$([ "$n_none" -le 10 ] || echo "(+$((n_none - 10)))")"
silent=$(awk -F'\t' '$3 == 0 { n++; if (n <= 3) s = s " " $1 } END { if (n) print n "\t" s }' "$tmp/runs")
[ -z "$silent" ] || say 'Logs that do not name any requirement: %s, for example:%s. To put the IDs into the messages of a checker, in OpenCode: %s' "$(printf '%s' "$silent" | cut -f1)" "$(printf '%s' "$silent" | cut -f2)" '/add-req-ids <file>'
awk -F'\t' '$7 > 0 && !(($1, $2) in s) { s[$1, $2] = 1; if (++n <= 5) print $1 "\t" $2 ":" ($10 == "-" ? $9 : $10) }' "$tmp/rows" | while IFS=$'\t' read -r r f; do say 'Failed check of %s: %s' "$r" "$f"; done
say 'The list: %s' "$out"
