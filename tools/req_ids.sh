#!/usr/bin/env bash
# req_ids.sh <file>   puts the requirement IDs into the messages of an existing checker, so that its logs show which requirement was checked.
#                     Which message belongs to which requirement is in code_drafts/<name>.ids. The command /add-req-ids fills it in, or you do.
#   1. shows every check below its requirement; you decide whether that is right
#   2. changes only the messages (tb/dv_common/req_macros.svh) and counts the checks that pass. The script does this, not a model.
#      Conditions, limits and expected values stay as they are. The old file goes to log/archive/
# req_ids.sh --list <file> [<Req ID>...]   makes the list, for the command /add-req-ids. Without IDs: the requirements that fit the file best
. "$(dirname "$0")/common.sh"
make=0; [ "${1:-}" != --list ] || { make=1; shift; }
f=${1:-}; [ -n "$f" ] && [ "${f#-}" = "$f" ] || { sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'; exit 1; }
[ -f "$f" ] || die '%s does not exist' "$f"
case "$f" in *dv_common/*) die 'the common layer has the IDs already: %s' "$f" ;; esac
shift; name=$(basename "$f"); ids="code_drafts/${name%.*}.ids"; mkdir -p code_drafts log/archive
tmp=$(mktemp -d) || exit 1; trap 'rm -rf "$tmp"' EXIT
messages() { MODE="$1" IDS="${2:-}" PATTERN="$REQ_PATTERN" awk -f tools/req_ids.awk "$f"; }

if [ "$make" = 1 ]; then
  for_model
  if ! grep -q -x "sha256: $(sha "$f")" "$ids" 2>/dev/null; then      # a list for this file that is already filled in stays
    messages list > "$tmp/list"; [ -s "$tmp/list" ] || die 'there is no UVM message inside a class in %s. An assertion in a module uses dv_counter::sva_fail, see tb/dv_common/dv_counter.svh' "$f"
    { printf '# Which requirement does each message of %s belong to? Used by tools/req_ids.sh\n' "$f"
      printf '# After the line number: one or more requirement IDs, "-" if the message does not report a check of a requirement, "?" if it is not clear\nsha256: %s\n\n' "$(sha "$f")"
      awk -F'\t' '{ printf "%s: %s | %s | %s | %s\n", $1, ($6 == "-" ? "?" : $6), $2, ($4 == "-" ? "no condition" : "if " $4), substr($5, 1, 160) }' "$tmp/list"; } > "$ids"
  fi
  if [ $# -gt 0 ]; then
    for r in "$@"; do [ -f "req/$r.txt" ] || { echo "req/$r.txt does not exist"; continue; }; printf 'Requirement %s: %s\n' "$r" "$(one_line < "req/$r.txt")"; done
  else      # the requirements that share the rarest words with the file: names of signals and registers, numbers, words of the messages
    echo 'Requirements that have the most in common with this file, best first (words of the file, the rare ones count more). The right one can be missing:'
    for r in req/*.txt; do [ -f "$r" ] && printf '%s\t%s\n' "$(basename "$r" .txt)" "$(one_line < "$r")"; done > "$tmp/reqs"
    awk -F'\t' '
      function words(s, W,   w) { split("", W); s = tolower(s); while (match(s, /[a-z][a-z0-9]*|[0-9]+(\.[0-9]+)?/)) { w = substr(s, RSTART, RLENGTH); s = substr(s, RSTART + RLENGTH); if (length(w) > 2 || w ~ /^[0-9][0-9]/) W[w] = 1 } }
      FILENAME == ARGV[1] { words($0, w); for (x in w) code[x] = 1; next }
      { id[++n] = $1; text[n] = $2; words($2, w); for (x in w) { df[x]++; if (x in code) hit[n] = hit[n] " " x } }
      END { for (i = 1; i <= n; i++) { m = split(hit[i], w, " "); s = 0; for (j = 1; j <= m; j++) if (df[w[j]] < 0.3 * n || n < 8) s += 1 / df[w[j]]; if (s > 0) printf "%.4f\t%s: %s\n", s, id[i], text[i] } }' "$f" "$tmp/reqs" |
      sort -t"$(printf '\t')" -k1,1rn -k2,2 | head -15 | cut -f2-
  fi
  printf '\nThe list to fill in: %s\n' "$ids"; cat "$ids"
  exit 0
fi

[ -f "$ids" ] || die 'there is no list for this file. In OpenCode: %s' "/add-req-ids $f"
grep -q -x "sha256: $(sha "$f")" "$ids" || die '%s was made for another state of the file. Delete it and make it again: %s' "$ids" "/add-req-ids $f"
tr -d '\r' < "$ids" | grep -E '^[0-9]+(/[0-9]+)?:' | sed -E 's/^([0-9\/]+):[[:space:]]*([^|]*).*/\1\t\2/; s/[[:space:],]+$//; s/([A-Za-z0-9])[ ,]+/\1 /g' | awk -F'\t' '$2 != "-" && $2 != "?" && $2 != ""' > "$tmp/ids"
[ -s "$tmp/ids" ] || die 'no message in %s has a requirement ID' "$ids"
messages show "$tmp/ids" > "$tmp/show"; errors=0
while IFS=$'\t' read -r place r; do
  grep -q "^$place	" "$tmp/show" || { say 'ERROR: there is no message in line %s of %s' "$place" "$f"; errors=1; }
  for x in $r; do
    if ! printf '%s' "$x" | grep -q -x -E -- "$REQ_PATTERN"; then say "ERROR: line %s: '%s' is not a requirement ID" "$place" "$x"; errors=1
    elif [ ! -f "req/$x.txt" ]; then say 'ERROR: line %s: %s does not exist' "$place" "req/$x.txt"; errors=1; fi
  done
done < "$tmp/ids"
[ "$errors" = 0 ] || die 'correct these first: %s' "$ids"

show() {  # <place> <kind> <condition> <text>
  local at; at=$(printf '%-6s' "$1")
  case "$2" in
    info) say '    %s passed' "$at" ;;
    warning) say '    %s warning, gets the ID but is not counted' "$at" ;;
    *) if [ "$3" = - ]; then say '    %s error, without a condition around it' "$at"; else say '    %s error if %s' "$at" "${3:0:150}"; fi ;;
  esac
  printf '           %s\n' "${4:0:150}"
}
for r in $(cut -f2 "$tmp/ids" | tr ' ' '\n' | sort -u); do
  printf '\n%s\n  | %s\n' "$r" "$(one_line < "req/$r.txt")"
  while IFS=$'\t' read -r place kind how cond text found; do
    case " $found " in *" $r "*) ;; *) continue ;; esac
    show "$place" "$kind" "$cond" "$text"
    [ "$how" != none ] || { printf '           '; say 'counted only when it fails. By hand, where the code goes on if it passes: %s' "\`req_passed(\"$found\")"; }
  done < "$tmp/show"
done
printf '\n'; none=$(awk -F'\t' '$6 == "-" && ($2 == "error" || $2 == "fatal") { print $1 }' "$tmp/show" | paste -sd, - | sed 's/,/, /g')
[ -z "$none" ] || say 'Errors that stay without a requirement, lines: %s' "$none"
unclear=$(tr -d '\r' < "$ids" | grep -E '^[0-9]+(/[0-9]+)?:[[:space:]]*\?' | cut -d: -f1 | paste -sd, - | sed 's/,/, /g')
[ -z "$unclear" ] || say 'Not decided yet (? in the list), lines: %s' "$unclear"
by_person; say 'Does each check belong to the requirement above it? [y/n]'; read -r answer
case " $(local_text 'y yes') " in *" $(printf '%s' "${answer:-none}" | tr 'A-Z' 'a-z') "*) ;; *) echo; say 'Nothing was changed. To correct it: %s' "$ids"; exit 1 ;; esac

messages apply "$tmp/ids" > "$tmp/new"; [ -s "$tmp/new" ] || die '%s could not be changed' "$f"
old="log/archive/$name.$(date +%Y%m%d_%H%M%S)"; cp "$f" "$old"; cat "$tmp/new" > "$f"; rm -f "$ids"
say '%s: %s message(s) name their requirement now. The file before it: %s' "$f" "$(wc -l < "$tmp/ids")" "$old"
say 'Compile it: %s. To see the changes: %s' './compile.sh' "diff $old $f"
csv_read checker_locks.csv 2>/dev/null | awk -F'\t' -v f="$f" '$2 == f { print $1 }' | sort -u | while IFS= read -r c; do say 'It was locked, lock it again after a look at the changes: %s' "tools/lock.sh \"$c\" \"<evidence>\" $f"; done
# shellcheck disable=SC2086
grep -rq 'dv_counter::report' $TB_DIRS --include='*.sv' --include='*.svh' --exclude-dir=dv_common 2>/dev/null ||
  say 'One line is missing in report_phase of your own base test, then the numbers of each requirement are at the end of every log: %s' 'dv_common_pkg::dv_counter::report();'
exit 0
