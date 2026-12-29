#!/usr/bin/env bash
# lang_check.sh [-v] [file or folder...]: finds Turkish text in evidence and in the testbench. Exit code 1 if there is any.
#   Without arguments: test cases, tests, testbench, review packets, official runs, records and logs.
#   Accepted: names of people and of VP tests, words in LANG_ALLOW (settings.sh) and the text of the RS, which is copied word for word.
#   The folder tr/ and log/archive are left out. Shows up to 5 different lines per file, -v shows all of them.
. "$(dirname "$0")/common.sh"
[ -f tr/words.txt ] || say 'Note: tr/words.txt is missing, only Turkish letters are searched'
MAX=5; [ "${1:-}" = -v ] && { MAX=1000000; shift; }
if [ $# -eq 0 ]; then
  # shellcheck disable=SC2086
  set -- tc tests/generated tests/examples prompt $TB_DIRS reviews official log checker_locks.csv
fi
tmp=$(mktemp -d) || exit 1; trap 'rm -rf "$tmp"' EXIT
{ cat req/*.txt; cut -f4 req/rows.tsv; } 2>/dev/null | sed -e 's/\r$//' -e 's/^[ \t]*//' -e 's/[ \t]*$//' | grep . | sort -u > "$tmp/req"
for a in "$@"; do
  a=${a%/}; own=none; [ -f "$a/tr/words.txt" ] && own=$a/tr      # the tr folder of this package, not a folder of the project
  if [ -d "$a" ]; then find "$a" \( -name .svn -o -name .git -o -path "$own" -o -path log/archive -o -path "$a/log/archive" \) -prune -o -type f -print 2>/dev/null; elif [ -f "$a" ]; then printf '%s\n' "$a"; fi
done | sort -u > "$tmp/files"

n_files=0; bad_files=0; bad_lines=0
while IFS= read -r f; do
  grep -Iq . "$f" 2>/dev/null || continue                 # empty or binary
  n_files=$((n_files + 1))
  as_utf8 "$f" | REQ="$tmp/req" awk '
    BEGIN { while ((getline l < ENVIRON["REQ"]) > 0) req[l] = 1 }
    { l = $0; sub(/\r$/, "", l); sub(/^[ \t]*(> ?)?[ \t]*(\[RS row [^]]*\] )?/, "", l); sub(/[ \t]*$/, "", l); if (l in req || l ~ /^library: .[a-z0-9_]+\/[0-9]+ /) print ""; else print }' |
  turkish > "$tmp/hits" || continue
  bad_files=$((bad_files + 1)); n=$(wc -l < "$tmp/hits"); bad_lines=$((bad_lines + n))
  say '%s: %s line(s)' "$f" "$n"
  # The same message at different times or with different numbers is shown once
  awk -v max="$MAX" '{ k = $0; sub(/^[0-9]+: /, "", k); gsub(/[0-9]+/, "#", k); if (!(k in c)) { order[++m] = k; first[k] = $0 } c[k]++ }
    END { for (i = 1; i <= m && i <= max; i++) printf "  %6dx  line %s\n", c[order[i]], first[order[i]]; if (m > max) printf "  ... +%d\n", m - max }' "$tmp/hits"
done < "$tmp/files"
if [ "$bad_lines" = 0 ]; then say 'No Turkish text, %s file(s) checked' "$n_files"; exit 0; fi
say 'Turkish text: %s line(s) in %s of %s file(s)' "$bad_lines" "$bad_files" "$n_files"
say 'If a word is a name in the design, add it to LANG_ALLOW in settings.sh'
exit 1
