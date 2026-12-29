#!/usr/bin/env bash
# weekly.sh [days]: figures and rejects of the last 7 (or given) days. This is the input for improving the rules.
. "$(dirname "$0")/common.sh"
days=${1:-7}; from=$(date -d "-$days days" '+%Y-%m-%d %H:%M:%S')
period() { csv_read "$1" 2>/dev/null | awk -F'\t' -v e="$from" '$1 >= e'; }
ratio() { awk -v a="$1" -v b="$2" -v none="$NO_DATA" 'BEGIN { if (b > 0) printf "%d%% (%d/%d)", 100 * a / b + 0.5, a, b; else printf "%s", none }'; }
NO_DATA='no data'; [ "$SCREEN_OUT" = 1 ] && NO_DATA=$(local_text "$NO_DATA")
accepted=$(period log/accepted.csv | wc -l); rejected=$(period log/rejected.csv | wc -l)
say '=== Last %s days (%s)' "$days" "$(now)"
say 'Accepted tests          : %s' "$accepted"
say 'Reject rate             : %s' "$(ratio "$rejected" $((accepted + rejected)))"
first=$(period log/compile.csv | awk -F'\t' '!seen[$2 FS $3]++ { n++; if ($4 == "compiled") c++ } END { print c + 0, n + 0 }')
# shellcheck disable=SC2086
say 'Compiled at first try   : %s' "$(ratio $first)"
say 'Found after the review  : %s' "$(period log/rejected.csv | awk -F'\t' '$9 == "independent_review" || $9 == "done"' | wc -l)"
say 'Minutes per test        : %s' "$(period log/time.csv | awk -F'\t' -v none="$NO_DATA" '{ s[$3] += $4; t[$2] = 1; sum += $4 } END { for (i in t) n++
  if (!n) { printf "%s", none; exit }
  printf "%.1f (%d tc:", sum / n / 60, n; for (a in s) printf " %s %.1f", a, s[a] / n / 60; printf ")" }')"
[ "$rejected" -gt 0 ] || exit 0
echo; say 'Reasons for rejection:'
period log/rejected.csv | awk -F'\t' '{ s[$4]++ } END { for (k in s) printf "%3d  %s\n", s[k], k }' | sort -rn
echo; say 'Where to look:'
period log/rejected.csv | awk -F'\t' '{ split($4, p, " "); k = p[1]
  if (k ~ /^R[123]$/) a[".opencode/commands/tc.md"]++; else if (k ~ /^R[4569]$/) a[".opencode/skills/uvm-test/SKILL.md"]++; else if (k == "R8") a["checker"]++; else a["-"]++ }
  END { for (i in a) printf "%3d  %s\n", a[i], i }' | sort -rn
again=$(period log/rejected.csv | awk -F'\t' '{ s[$4]++ } END { for (k in s) if (s[k] >= 2) printf "%s, ", k }')
[ -n "$again" ] && { echo; say 'Two or more times: %s. For a new rule, in OpenCode: %s' "${again%, }" '/summarize-rejects'; }
exit 0
