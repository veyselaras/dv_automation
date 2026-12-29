#!/usr/bin/env bash
# split_vp.sh <vp.csv>                                             shows the first rows with the numbers of the columns
# split_vp.sh [--fill] <vp.csv> <test column> <requirement column>  reads the VP, compares it with the RS -> vp/gaps.csv
#   Test column: its name in the header, its number, or "=NAME" if the whole file is one test.
#   An empty test cell means "same test as above" (merged cells). --fill: an empty requirement cell also means "same as above".
#   One test cell can hold several tests (one per line, or test IDs with commas), one requirement cell several IDs.
#   "REQ-001, 002" and "REQ-001..005" are expanded only to IDs that are in the RS, and this is listed.
#   vp/<test>.txt gets the text of each test, word for word. If the VP is in several lists, run it once for each file.
# split_vp.sh --compare                                            compares what was read before with the RS again
. "$(dirname "$0")/common.sh"
fill=0; [ "${1:-}" = --fill ] && { fill=1; shift; }
[ $# -eq 1 ] || [ $# -eq 3 ] || die 'Usage: %s' 'tools/split_vp.sh [--fill] <vp.csv> [<test column> <requirement column>]'
tmp=$(mktemp -d) || exit 1; trap 'rm -rf "$tmp"' EXIT
if [ "$1" != --compare ]; then
  [ -f "$1" ] || die '%s does not exist' "$1"
  csv_table "$1" "$tmp/table"
  [ $# -eq 3 ] || { for_model; csv_preview "$tmp/table"; exit 0; }
fi
for f in req/*.txt; do [ -f "$f" ] && f=${f#req/} && printf '%s\n' "${f%.txt}"; done > "$tmp/ids"
[ -s "$tmp/ids" ] || die 'the RS comes first, the VP is compared with it: %s' 'tools/split_reqs.sh <rs.csv> <ID column> <text column>'
mkdir -p vp log; touch vp/rows.tsv vp/notes.tsv

if [ "$1" != --compare ]; then
  one=''; a=$2; case "$2" in =?*) one=${2#=}; a=$3 ;; esac
  read -r head kt kr < <(csv_header "$tmp/table" "$a" "$3") || { csv_preview "$tmp/table"; die "there is no row with the columns '%s' and '%s' among the first 30. The rows above show the columns" "$2" "$3"; }
  list=$(list_name "$1"); : > "$tmp/notes"
  LIST="$list" H="$head" KT="$kt" KR="$kr" ONE="$one" FILL="$fill" IDS="$tmp/ids" NOTES="$tmp/notes" PATTERN="^($REQ_PATTERN)" ANY="$REQ_PATTERN" awk -F'\t' "$AWK_TEXT"'
    # the same letters and numbers: REQ_DEMO_1 = REQ-DEMO-001
    function norm(x,   w, out) { x = toupper(x); while (match(x, /[0-9]+|[A-Z]+/)) { w = substr(x, RSTART, RLENGTH); x = substr(x, RSTART + RLENGTH)
        if (w ~ /^[0-9]/) { sub(/^0+/, "", w); w = "#" w } out = out w } return out }
    function front(id) { match(id, /[0-9]+$/); return RSTART ? substr(id, 1, RSTART - 1) : "" }
    function last_number(id) { return match(id, /[0-9]+$/) ? substr(id, RSTART) + 0 : -1 }
    function take(id) { if (!(id in got)) { got[id] = 1; found = found (found == "" ? "" : " ") id } }
    function note(kind, what, hint) { noted[NR] = 1; printf "%s\t%d\t%s\t%s\t%s\t%s\n", ENVIRON["LIST"], NR, test, kind, what, hint > ENVIRON["NOTES"] }
    function expand(a, b, what,   p, i, all) {      # IDs of the RS with the same front part and a number from a to b
      p = front(last); if (b < a || b - a > 1000) return 0
      for (i = a; i <= b; i++) if ((p, i) in number) { take(number[p, i]); all = all " " number[p, i] }
      if (all == "") return 0
      note("EXPANDED", what, substr(all, 2)); return 1
    }
    function read_ids(cell,   s, w, i, gap, range, dots, rest) {
      split("", got); found = ""; last = ""; range = dots = 0; gap = ""; s = cell; gsub(/\[|\]/, " ", s)
      while (s != "") {
        if (match(s, /^[ ,;:\/&+|()\036]+/)) { gap = gap substr(s, 1, RLENGTH); s = substr(s, RLENGTH + 1); continue }
        if (last != "" && match(s, /^(\.\.+|\342\200\246|\342\200\223|\342\200\224|-|~|to |TO |thru |through |until )/)) { range = 1; dots = (s ~ /^(\.|\342\200\246)/); s = substr(s, RLENGTH + 1); continue }
        if (match(s, ENVIRON["PATTERN"]) && RLENGTH > 0) {
          w = substr(s, 1, RLENGTH); s = substr(s, RLENGTH + 1)
          if (!(w in rs)) for (i = length(w) - 1; i > 0; i--) if (substr(w, i + 1, 1) ~ /[-_.]/ && substr(w, 1, i) in rs) { s = substr(w, i + 1) s; w = substr(w, 1, i); break }     # REQ-001-005
          if (w in rs) { if (!range || front(w) != front(last) || !expand(last_number(last), last_number(w), last " - " w)) take(w); last = w }
          else if (norm(w) in near) { take(near[norm(w)]); note("WRITTEN DIFFERENTLY", w, near[norm(w)]); last = near[norm(w)] }
          else { note("NOT IN RS", w, ""); last = w }
          range = dots = 0; gap = ""; continue
        }
        if (last != "" && (range || gap ~ /[,;\/&+\036]/) && s ~ /^[0-9]/) {      # REQ-001, 002 or REQ-001..005, but not "REQ-001, 10 clock cycles"
          rest = s; sub(/\036.*/, "", rest); if (match(rest, ENVIRON["ANY"])) rest = substr(rest, 1, RSTART - 1); gsub(/ (and|ve) /, " ", rest)
          match(s, /^[0-9]+/); w = substr(s, 1, RLENGTH); s = substr(s, RLENGTH + 1)
          if (rest !~ /^[-0-9 ,;\/&+.~]*$/ && !dots) { if (range || length(w) == length(last) - length(front(last))) note("NOT READ", last (range ? " - " : ", ") w, ""); last = "" }
          else if (!expand(range ? last_number(last) : w + 0, w + 0, last (range ? ".." : ", ") w)) note("NOT READ", last (range ? ".." : ", ") w, "")
          if (last != "" && (front(last), w + 0) in number) last = number[front(last), w + 0]
          range = dots = 0; gap = ""; continue
        }
        if (!match(s, /^[^ ,;:\/&+|()\036]+/)) RLENGTH = 1
        w = substr(s, 1, RLENGTH); s = substr(s, RLENGTH + 1); range = dots = 0
        if (w == "and" || w == "ve") { gap = gap ","; continue }
        if (w ~ /[0-9]/ && norm(w) in near) { take(near[norm(w)]); note("WRITTEN DIFFERENTLY", w, near[norm(w)]); last = near[norm(w)] } else last = ""
        gap = ""
      }
      if (found == "" && cell ~ /[A-Za-z0-9]/ && cell !~ /^([Nn]\/?[Aa]|[Nn]one|[Yy]ok|TB[DC])$/ && !(NR in noted)) note("NOT READ", cut(flat(cell), 80), "")
      return found
    }
    function read_tests(cell,   n, i, a, ok) {      # fills name_of[1..count]. Several tests: one per line, or test IDs separated by commas
      ok = 1; n = split(cell, a, /[ ]*\036[ \036]*/); for (i = 1; i <= n; i++) if (a[i] !~ /^[A-Za-z0-9_.-]+$/) ok = 0
      if (n < 2 || !ok) { ok = 1; n = split(cell, a, /[ ]*[,;][ \036]*/); for (i = 1; i <= n; i++) if (a[i] !~ /^[A-Za-z0-9_.-]+$/ || a[i] !~ /[0-9_]/) ok = 0 }
      if (n < 2 || !ok) { count = 1; name_of[1] = flat(cell); return }
      count = n; for (i = 1; i <= n; i++) name_of[i] = a[i]
    }
    BEGIN { while ((getline x < ENVIRON["IDS"]) > 0) { rs[x] = 1; near[norm(x)] = x; if (front(x) != "") number[front(x), last_number(x)] = x }
            h = ENVIRON["H"] + 0; kt = ENVIRON["KT"] + 0; kr = ENVIRON["KR"] + 0; one = ENVIRON["ONE"] }
    NR == h { for (i = 1; i <= NF; i++) name[i] = flat($i) }
    NR <= h { next }
    { text = ""; for (i = 1; i <= NF; i++) if ($i != "" && (one != "" || i != kt)) text = text (text == "" ? "" : "\035") (name[i] == "" ? "column " i : name[i]) ": " $i
      t = (one != "" ? one : $kt); if (t == "" && text == "") next
      if (t != "") { read_tests(t); test = name_of[1] }
      ids = read_ids($kr); if (ids == "" && ENVIRON["FILL"] == 1 && $kr == "") ids = before; before = ids
      if (test == "") { if (ids != "") note("NOT READ", "a requirement without a test: " ids, ""); next }
      for (i = 1; i <= count; i++) printf "%s\t%d\t%s\t%s\t%s\n", ENVIRON["LIST"], NR, name_of[i], (ids == "" ? "-" : ids), text }' "$tmp/table" > "$tmp/rows"
  awk -F'\t' '$4 != "-" { f = 1 } END { exit !f }' "$tmp/rows" || { csv_preview "$tmp/table"; die "no requirement of the RS was found in the column '%s'. Compare the IDs above with the names of the files below req/" "$3"; }
  csv_replaced vp/rows.tsv "$tmp/rows" "$list" > "$tmp/old"
  while IFS= read -r o; do [ "$o" = "$list" ] || say '%s replaces %s (most of the tests are the same)' "$list" "$o"; done < "$tmp/old"; printf '%s\n' "$list" >> "$tmp/old"
  for f in rows notes; do { O="$tmp/old" awk -F'\t' 'BEGIN { while ((getline x < ENVIRON["O"]) > 0) old[x] = 1 } !($1 in old)' "vp/$f.tsv"; cat "$tmp/$f"; } > "$tmp/all"; cat "$tmp/all" > "vp/$f.tsv"; done

  # One file per test. A row with nothing but a name in the test column is a heading, not a test
  rm -f vp/*.txt; : > vp/tests.tsv; : > vp/map.tsv
  SEVERAL="$(cut -f1 vp/rows.tsv | sort -u | wc -l)" awk -F'\t' "$AWK_TEXT"'
    !($3 in seen) { seen[$3] = 1; name[++n] = $3 }
    { if ($5 != "" || $4 != "-") full[$3] = 1
      k = split($4, a, " "); for (i = 1; i <= k; i++) if (a[i] != "-" && !(($3, a[i]) in has)) { has[$3, a[i]] = 1; reqs[$3] = reqs[$3] " " a[i]; print $3 "\t" a[i] > "vp/map.tsv" }
      x = $5; gsub(/\036/, "\n  ", x); gsub(/\035/, "\n", x); body[$3] = body[$3] "--- " rows("VP", $1, $2) "\n" x "\n" }
    END { for (i = 1; i <= n; i++) { t = name[i]; if (!(t in full)) continue
        f = t; gsub(/[^A-Za-z0-9_.-]+/, "_", f); f = substr(f, 1, 60); if (f !~ /[A-Za-z0-9]/) f = "test_" i; while (tolower(f) in used) f = f "_2"; used[tolower(f)] = 1
        print t "\t" f ".txt" > "vp/tests.tsv"
        f = "vp/" f ".txt"; printf "VP test: %s\nRequirements listed in the VP:%s\n%s", t, (reqs[t] == "" ? " none" : reqs[t]), body[t] > f; close(f) } }' vp/rows.tsv
fi
vp_there || die 'no VP was read yet: %s' 'tools/split_vp.sh <vp.csv>'

# ------------------------------------------------------- Comparison -------
for y in tc/*/*.yaml; do [ -f "$y" ] && for r in $(req_ids "$y"); do printf '%s\t%s\n' "$r" "$(tc_name "$y")"; done; done > "$tmp/tc"
while IFS= read -r r; do no_test "$r" && printf '%s\n' "$r"; done < "$tmp/ids" > "$tmp/no_test"
touch req/rows.tsv
IDS="$tmp/ids" TC="$tmp/tc" NO="$tmp/no_test" ANY="$REQ_PATTERN" SEVERAL="$(cut -f1 vp/rows.tsv | sort -u | wc -l)" awk -F'\t' "$AWK_TEXT"'
  function row(l, n) { return rows("VP", l, n) }
  function words(x, set,   n, a, i, c) { split("", set); n = split(tolower(x), a, /[^a-z0-9\200-\377]+/); for (i = 1; i <= n; i++) if (a[i] != "" && !(a[i] in set)) { set[a[i]] = 1; c++ } return c + 0 }
  function only(x, set,   n, w, i, s, seen) { n = split(tolower(x), w, /[^a-z0-9\200-\377]+/); for (i = 1; i <= n; i++) if (w[i] != "" && !(w[i] in set) && !(w[i] in seen)) { seen[w[i]] = 1; s = s " " w[i] } return s == "" ? " -" : cut(s, 120) }
  function around(w, n, at,   i, s) { for (i = (at > 3 ? at - 3 : 1); i <= n && i <= at + 3; i++) s = s (s == "" ? "" : " ") w[i]; return "\047" (at > 4 ? "... " : "") s (at + 3 < n ? " ..." : "") "\047" }
  function first_difference(x, y,   a, b, n, m, i) {      # the words around the first place where the two texts are not the same
    x = flat(x); y = flat(y); sub(/^[^A-Za-z0-9\200-\377]+/, "", x); sub(/^[^A-Za-z0-9\200-\377]+/, "", y); n = split(x, a, " "); m = split(y, b, " ")
    for (i = 1; i <= n && i <= m; i++) if (plain(a[i]) != plain(b[i])) break
    return "RS: " around(a, n, i) " / VP: " around(b, m, i)
  }
  function no_ids(x) { while (match(x, ENVIRON["ANY"])) x = substr(x, 1, RSTART - 1) " " substr(x, RSTART + RLENGTH); return x }
  function plain(x) { x = tolower(x); gsub(/[^a-z0-9\200-\377]+/, "", x); return x }
  function one_typo(a, b,   i, n, m) {      # one character changed, added or left out, or two neighbors swapped
    n = length(a); m = length(b); if (n > m) return one_typo(b, a)
    if (m - n > 1) return 0
    i = 1; while (i <= n && substr(a, i, 1) == substr(b, i, 1)) i++
    if (n < m) return substr(a, i) == substr(b, i + 1)
    return substr(a, i + 1) == substr(b, i + 1) || (substr(a, i, 1) == substr(b, i + 1, 1) && substr(a, i + 1, 1) == substr(b, i, 1) && substr(a, i + 2) == substr(b, i + 2))
  }
  function similar(x,   i, k, one) { for (i = 1; i <= n; i++) if (!(id[i] in in_vp) && one_typo(x, id[i])) { k++; one = id[i] } return k == 1 ? ", maybe " one " is meant (it is not in the VP)" : "" }
  function out(o, kind, req, test, where, detail, todo) { printf "%d\t%s\t%s\t%s\t%s\t%s\t%s\n", o, kind, req, test, where, detail, todo }
  BEGIN { while ((getline x < ENVIRON["IDS"]) > 0) { rs[x] = 1; id[++n] = x }
          while ((getline x < ENVIRON["NO"]) > 0) no_test[x] = 1
          while ((getline x < ENVIRON["TC"]) > 0) { split(x, f, "\t"); tc[f[1]] = tc[f[1]] " " f[2] } }
  FILENAME == "req/rows.tsv" { if ($3 != "-") text[$3] = $4; next }
  FILENAME == "vp/map.tsv"   { in_vp[$2] = 1; count[$1]++; next }
  FILENAME == "vp/notes.tsv" {
    # what was read earlier can fit the RS now, for example after a requirement was added to the RS
    if ($4 == "NOT IN RS" && $5 in rs) { out(4, "NOT READ", $5, $3, row($1, $2), "the ID is in the RS now", "read the VP again: tools/split_vp.sh"); next }
    if ($4 == "NOT IN RS" || $4 == "NOT READ") trouble[$3] = 1
    if ($4 == "NOT IN RS")           out(2, $4, $5, $3, row($1, $2), "this ID is not in the RS" similar($5), "correct the ID in the VP, or the requirement was removed from the RS")
    if ($4 == "NOT READ")            out(4, $4, "", $3, row($1, $2), $5, "write the IDs in full in the VP")
    if ($4 == "WRITTEN DIFFERENTLY") out(6, $4, $6, $3, row($1, $2), $5 " was read as " $6, "write the ID in the VP as in the RS")
    if ($4 == "EXPANDED")            out(7, $4, "", $3, row($1, $2), $5 " was read as " $6, "is this right?")
    next }
  FILENAME == "vp/tests.tsv" { if (!($1 in count) && !($1 in trouble)) out(5, "NO REQUIREMENT", "", $1, "", "no requirement is listed under this test", "add the requirement in the VP, or it is not a test"); next }
  FILENAME == "vp/rows.tsv" {      # a copy of the requirement text in the VP that is no longer the same as in the RS
    if ($4 == "-" || $4 ~ / / || !($4 in text)) next
    k = split($5, part, "\035"); t = no_ids(text[$4]); nr = words(t, R)
    for (i = 1; i <= k; i++) { v = part[i]; sub(/^[^:]*: /, "", v); v = no_ids(v); nv = words(v, V); if (nv < 5 || plain(v) == plain(t)) continue
      same = 0; for (w in V) if (w in R) same++
      if (same < 0.7 * nr || same < 0.7 * nv) continue                    # not a copy of the text
      a = only(t, V); b = only(v, R); if ((same < 0.9 * nr || same < 0.9 * nv) && a b !~ /[0-9]| not( |$)/) continue
      out(3, "TEXT DIFFERS", $4, $3, row($1, $2), first_difference(t, v), "the RS counts: correct the VP and look at the test") } }
  END { for (i = 1; i <= n; i++) if (!(id[i] in in_vp) && !(id[i] in no_test)) out(1, "NOT IN VP", id[i], "", "", cut(text[id[i]], 300), (id[i] in tc ? "test case:" tc[id[i]] : "draft a test case: tools/draft.sh " id[i])) }
' req/rows.tsv vp/map.tsv vp/notes.tsv vp/tests.tsv vp/rows.tsv > "$tmp/all" || die 'the comparison did not run to its end'
sort -s -t"$(printf '\t')" -k1,1n "$tmp/all" > "$tmp/gaps"
cut -f2- "$tmp/gaps" | csv_write vp/gaps.csv 'kind;req;vp_test;where;detail;what_to_do'

of() { awk -F'\t' -v k="$1" '$2 == k' "$tmp/gaps"; }
count() { of "$1" | wc -l; }
names() { of "$1" | awk -F'\t' -v c="$2" '!($c in s) { s[$c] = 1; if (++n <= 12) printf " %s", $c } END { if (n > 12) printf " ..." }'; }
say 'RS: %s requirements. VP: %s tests with %s of these requirements' "$(wc -l < "$tmp/ids")" "$(wc -l < vp/tests.tsv)" "$(cut -f2 vp/map.tsv | sort -u | wc -l)"
[ ! -s "$tmp/no_test" ]             || say 'Not verified by a test (NO_TEST in settings.sh), not looked for in the VP: %s' "$(wc -l < "$tmp/no_test")"
[ "$(count 'NOT IN VP')" = 0 ]      || say 'In the RS but not in the VP: %s:%s' "$(count 'NOT IN VP')" "$(names 'NOT IN VP' 3)"
[ "$(count 'NOT IN RS')" = 0 ]      || say 'In the VP but not in the RS: %s:%s' "$(count 'NOT IN RS')" "$(names 'NOT IN RS' 3)"
[ "$(count 'TEXT DIFFERS')" = 0 ]   || say 'The requirement text in the VP is not the same as in the RS: %s:%s' "$(count 'TEXT DIFFERS')" "$(names 'TEXT DIFFERS' 3)"
[ "$(count 'NOT READ')" = 0 ]       || say 'Cells of the VP that could not be read completely: %s:%s' "$(count 'NOT READ')" "$(names 'NOT READ' 5)"
[ "$(count 'NO REQUIREMENT')" = 0 ] || say 'Tests in the VP without a requirement: %s' "$(count 'NO REQUIREMENT')"
n=$(( $(count 'WRITTEN DIFFERENTLY') + $(count EXPANDED) )); [ "$n" = 0 ] || say 'IDs that were completed or corrected while reading, look at them once: %s' "$n"
say 'All of them with their row: %s' 'vp/gaps.csv'
exit 0
