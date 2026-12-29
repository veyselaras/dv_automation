#!/usr/bin/env bash
# split_reqs.sh <list.csv>                          lists the columns
# split_reqs.sh <list.csv> <ID column> <text column> writes each requirement to req/<ID>.txt
#   Column: name in the header or its number. Save as "CSV UTF-8" in Excel; the separator (; or ,) is found automatically.
#   Other columns that are not empty go to req/<ID>.extra as "header: value" (DAL, verification method...).
#   A script carries the text, not a model, so it stays the same word for word.
#   Run it again when the list changes: it prints the requirements that changed and the test cases they affect.
. "$(dirname "$0")/common.sh"
[ $# -eq 1 ] || [ $# -eq 3 ] || die 'Usage: %s' 'tools/split_reqs.sh <list.csv> [<ID column> <text column>]'
[ -f "$1" ] || die '%s does not exist' "$1"
tmp=$(mktemp -d) || exit 1; trap 'rm -rf "$tmp"' EXIT
# The plain "CSV" of Excel is written in cp1254 on a Turkish Windows
if iconv -f UTF-8 -t UTF-8 "$1" > "$tmp/list" 2>/dev/null; then :; else
  iconv -f CP1254 -t UTF-8 "$1" > "$tmp/list" || die "the character encoding is not clear, save it as 'CSV UTF-8' in Excel"
  say 'Note: the file was not UTF-8, it was read as Windows-1254. Check the special characters below req/.'
fi
MISSING_COL='ERROR: column not found. Headers:'; TWICE='ERROR: %s is in the list twice'; SKIPPED='skipped, line %d: ID="%s" text="%s"'; COUNTED='%d requirements read, %d lines skipped'
if [ "$SCREEN_OUT" = 1 ]; then MISSING_COL=$(local_text "$MISSING_COL"); TWICE=$(local_text "$TWICE"); SKIPPED=$(local_text "$SKIPPED"); COUNTED=$(local_text "$COUNTED"); fi
mkdir -p "$tmp/req"
IDS="${2:-}" TXS="${3:-}" TARGET="$tmp/req" PATTERN="^($REQ_PATTERN)\$" MISSING_COL="$MISSING_COL" TWICE="$TWICE" SKIPPED="$SKIPPED" COUNTED="$COUNTED" awk '
  BEGIN { RS = "\001" }
  function cell_end() { h[++c] = s; s = "" }
  function trim(x) { gsub(/^[ \t\r\n]+|[ \t\r\n]+$/, "", x); return x }
  function column(name,   i) { if (name ~ /^[0-9]+$/) return name + 0; for (i = 1; i <= nb; i++) if (b[i] == name) return i; return 0 }
  function line_end(   i, id, m, f) {
    cell_end(); line++
    if (line == 1) {
      nb = c; for (i = 1; i <= c; i++) b[i] = trim(h[i])
      if (ENVIRON["IDS"] == "") { for (i = 1; i <= nb; i++) print i ": " b[i]; exit }
      ki = column(ENVIRON["IDS"]); km = column(ENVIRON["TXS"])
      if (!ki || !km) { print ENVIRON["MISSING_COL"]; for (i = 1; i <= nb; i++) print "  " i ": " b[i]; code = 1; exit }
    } else {
      id = trim(h[ki]); m = trim(h[km]); gsub(/\r/, "", m)
      if (id ~ ENVIRON["PATTERN"] && id !~ /\// && m != "") {
        if (id in known) { printf ENVIRON["TWICE"] "\n", id; code = 1 }
        known[id] = 1; n_read++
        f = ENVIRON["TARGET"] "/" id ".txt"; print m > f; close(f)
        f = ENVIRON["TARGET"] "/" id ".extra"
        for (i = 1; i <= c; i++) if (i != ki && i != km && trim(h[i]) != "") { x = trim(h[i]); gsub(/[\r\n]+/, " ", x); print b[i] ": " x > f }
        close(f)
      } else if (id != "" || m != "") { n_skip++; if (n_skip <= 10) printf ENVIRON["SKIPPED"] "\n", line, id, substr(m, 1, 60) }
    }
    for (i in h) delete h[i]; c = 0
  }
  { n = length($0); i = 1
    if (substr($0, 1, 3) == "\357\273\277") i = 4                      # BOM
    p = index($0, "\n"); head = substr($0, 1, p ? p : n)
    ns = gsub(/;/, ";", head); nc = gsub(/,/, ",", head); sep = (ns >= nc ? ";" : ",")
    for (; i <= n; i++) {
      ch = substr($0, i, 1)
      if (quoted) { if (ch == "\"") { if (substr($0, i + 1, 1) == "\"") { s = s "\""; i++ } else quoted = 0 } else s = s ch }
      else if (ch == "\"") quoted = 1
      else if (ch == sep) cell_end()
      else if (ch == "\n") line_end()
      else if (ch != "\r") s = s ch
    }
    if (s != "" || c > 0) line_end()
  }
  END { if (ENVIRON["IDS"] != "" && !code) printf ENVIRON["COUNTED"] "\n", n_read, n_skip; exit code + 0 }' "$tmp/list" || exit 1
[ $# -eq 3 ] || exit 0

mkdir -p req log
new=0; changed=''; removed=''
for f in "$tmp"/req/*.txt; do
  [ -f "$f" ] || continue
  a=$(basename "$f")
  if [ ! -f "req/$a" ]; then new=$((new + 1))
  elif ! cmp -s "$f" "req/$a"; then changed="$changed ${a%.txt}"; fi
done
for f in req/*.txt; do [ -f "$f" ] && [ ! -f "$tmp/req/$(basename "$f")" ] && removed="$removed $(basename "$f" .txt)"; done
cp "$tmp"/req/* req/ 2>/dev/null
say 'new: %s, changed: %s, no longer in the list: %s' "$new" "$(printf '%s' "$changed" | wc -w)" "$(printf '%s' "$removed" | wc -w)"
affected() { local y; for y in tc/*/*.yaml; do [ -f "$y" ] && req_ids "$y" | grep -q -x -F -- "$1" && printf ' %s' "$(tc_name "$y")"; done; }
for r in $changed $removed; do
  a=$(affected "$r"); a=${a:- -}
  f='%s changed. Affected test cases:%s'; case " $removed " in *" $r "*) f='%s is no longer in the list. Affected test cases:%s' ;; esac
  say "$f" "$r" "$a"
  # shellcheck disable=SC2059
  { printf '%s ' "$(now)"; printf "$f\n" "$r" "$a"; } >> log/req_changes.txt
done
[ -z "$changed$removed" ] || say 'To rework the affected ones: %s' './reject.sh <tc> R10 "requirement changed"'
n=$(cat req/*.txt 2>/dev/null | turkish | wc -l)
[ "$n" = 0 ] || say 'NOTE: %s line(s) of the requirement texts are not in English. They are copied as they are into test cases and review packets.' "$n"
