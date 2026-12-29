#!/usr/bin/env bash
# split_reqs.sh <rs.csv>                           shows the first rows with the numbers of the columns
# split_reqs.sh <rs.csv> <ID column> <text column> [<column>=<value>]
#                                                  writes each requirement of the RS to req/<ID>.txt
#   Column: its name in the header or its number. Save as "CSV UTF-8" in Excel; the separator is found automatically.
#   If one cell has the ID and then the text, give the same column twice.
#   <column>=<value>: only these rows are requirements, e.g. "Type=Requirement" if headings and notes have an ID, too.
#   Other columns go to req/<ID>.extra as "header: value" (DAL, verification method...).
#   Rows without an ID (headings, interface definitions, notes) are kept in req/rows.tsv: a requirement often needs them.
#   A script carries the text, not a model, so it stays the same word for word.
#   If the RS is in several lists (one per sheet), run it once for each file.
#   Run it again when the RS changes: it prints the requirements that changed and the test cases they affect.
. "$(dirname "$0")/common.sh"
[ $# -eq 1 ] || [ $# -eq 3 ] || [ $# -eq 4 ] || die 'Usage: %s' 'tools/split_reqs.sh <rs.csv> [<ID column> <text column> [<column>=<value>]]'
[ -f "$1" ] || die '%s does not exist' "$1"
tmp=$(mktemp -d) || exit 1; trap 'rm -rf "$tmp"' EXIT
csv_table "$1" "$tmp/table"
[ $# -ge 3 ] || { for_model; csv_preview "$tmp/table"; exit 0; }
read -r head ki km < <(csv_header "$tmp/table" "$2" "$3") || { csv_preview "$tmp/table"; die "there is no row with the columns '%s' and '%s' among the first 30. The rows above show the columns" "$2" "$3"; }
only=0; value=''
if [ $# -eq 4 ]; then
  case "$4" in ?*=?*) value=${4#*=} ;; *) die 'Usage: %s' 'tools/split_reqs.sh <rs.csv> <ID column> <text column> "<column>=<value>"' ;; esac
  only=$(H="$head" C="${4%%=*}" awk -F'\t' "$AWK_TEXT"'NR == ENVIRON["H"] + 0 { for (i = 1; i <= NF; i++) if (tolower(flat($i)) == tolower(flat(ENVIRON["C"]))) { print i; exit } }' "$tmp/table")
  case "${4%%=*}" in *[!0-9]*) ;; *) only=${4%%=*} ;; esac
  [ -n "$only" ] || die "there is no column '%s'" "${4%%=*}"
fi
list=$(list_name "$1"); mkdir -p "$tmp/req" req log/archive
LIST="$list" H="$head" KI="$ki" KM="$km" TARGET="$tmp/req" OUT="$tmp" ONLY="$only" VALUE="$value" PATTERN="^($REQ_PATTERN)\$" START="^[[(]?($REQ_PATTERN)" awk -F'\t' "$AWK_TEXT"'
  BEGIN { h = ENVIRON["H"] + 0; ki = ENVIRON["KI"] + 0; km = ENVIRON["KM"] + 0; only = ENVIRON["ONLY"] + 0; value = "^(" tolower(ENVIRON["VALUE"]) ")$" }
  NR == h { for (i = 1; i <= NF; i++) name[i] = flat($i) }
  NR <= h { next }
  { id = $ki; m = $km; all = ""
    if (ki == km && match(id, ENVIRON["START"])) {      # "REQ-001: The timer shall ...", "[REQ-001] The timer shall ..."
      id = substr($ki, 1, RLENGTH); m = substr($ki, RLENGTH + 1); sub(/^[[(]/, "", id); sub(/^[])]/, "", m); sub(/^[ \036]*([:.-]|\342\200\223|\342\200\224)?[ \036]+/, "", m)
    } else if (ki == km) id = ""
    for (i = 1; i <= NF; i++) if ($i != "") all = all (all == "" ? "" : " | ") flat($i)
    if (all == "") next
    ok = (id ~ ENVIRON["PATTERN"] && id !~ /\// && m != "" && (!only || tolower(flat($only)) ~ value))
    printf "%s\t%d\t%s\t%s\n", ENVIRON["LIST"], NR, (ok ? id : "-"), (ok ? flat(m) : all) > (ENVIRON["OUT"] "/rows")
    if (!ok) { if (id != "" && !(only && tolower(flat($only)) !~ value)) printf "%d\t%s\t%s\n", NR, cut(flat(id), 60), cut(flat(m), 60) > (ENVIRON["OUT"] "/odd"); next }
    if (id in known) { if (known[id] != flat(m)) print id > (ENVIRON["OUT"] "/twice"); next }
    known[id] = flat(m); f = ENVIRON["TARGET"] "/" id ".txt"; x = m; gsub(/\036/, "\n", x); print x > f; close(f)
    f = ENVIRON["TARGET"] "/" id ".extra"
    for (i = 1; i <= NF; i++) if (i != ki && i != km && i != only && $i != "") print (name[i] == "" ? "column " i : name[i]) ": " flat($i) > f
    print "RS row: " NR > f; close(f) }' "$tmp/table"
touch "$tmp/rows" "$tmp/odd" "$tmp/twice"
while IFS= read -r r; do say 'ERROR: %s is in the list twice with different texts' "$r"; done < "$tmp/twice"
[ -s "$tmp/twice" ] && exit 1
read_n=$(awk -F'\t' '$3 != "-"' "$tmp/rows" | wc -l)
[ "$read_n" -gt 0 ] || { csv_preview "$tmp/table"; die "no requirement found: no cell of the column '%s' matches REQ_PATTERN in settings.sh (%s)" "$2" "$REQ_PATTERN"; }
say '%s requirements read, %s other rows (headings, definitions) kept in %s' "$read_n" "$(awk -F'\t' '$3 == "-"' "$tmp/rows" | wc -l)" 'req/rows.tsv'
head -10 "$tmp/odd" | while IFS=$'\t' read -r n id text; do say "not read as a requirement, row %s: ID='%s' text='%s'" "$n" "$id" "$text"; done
[ "$(wc -l < "$tmp/odd")" -le 10 ] || say '... and %s more rows like this' "$(( $(wc -l < "$tmp/odd") - 10 ))"

new=0; changed=''; removed=''
for f in "$tmp"/req/*.txt; do
  a=$(basename "$f")
  if [ ! -f "req/$a" ]; then new=$((new + 1))
  elif ! cmp -s "$f" "req/$a"; then changed="$changed ${a%.txt}"; fi
done
# The new list replaces the one it is a new version of. No longer in the RS: it was in the old one, and is in no list now
touch req/rows.tsv; csv_replaced req/rows.tsv "$tmp/rows" "$list" > "$tmp/old"
while IFS= read -r o; do [ "$o" = "$list" ] || say '%s replaces %s (most of the requirements are the same)' "$list" "$o"; done < "$tmp/old"
O="$tmp/old" KEEP="$tmp/keep" awk -F'\t' 'BEGIN { while ((getline x < ENVIRON["O"]) > 0) old[x] = 1; printf "" > ENVIRON["KEEP"] }
  $1 in old { if ($3 != "-") print $3; next } { print > ENVIRON["KEEP"] }' req/rows.tsv | sort -u > "$tmp/before"
[ -s req/rows.tsv ] || for f in req/*.txt; do [ -f "$f" ] && basename "$f" .txt; done > "$tmp/before"       # files from before req/rows.tsv was used
while IFS= read -r r; do
  [ -f "$tmp/req/$r.txt" ] || cut -f3 "$tmp/keep" | grep -q -x -F -- "$r" || removed="$removed $r"
done < "$tmp/before"
cat "$tmp/keep" "$tmp/rows" > req/rows.tsv
cp "$tmp"/req/* req/
say 'new: %s, changed: %s, no longer in the list: %s' "$new" "$(printf '%s' "$changed" | wc -w)" "$(printf '%s' "$removed" | wc -w)"
affected() { local y; for y in tc/*/*.yaml; do [ -f "$y" ] && req_ids "$y" | grep -q -x -F -- "$1" && printf ' %s' "$(tc_name "$y")"; done; }
work=0
for r in $changed $removed; do
  a=$(affected "$r"); [ -n "$a" ] && work=1; a=${a:- -}
  f='%s changed. Affected test cases:%s'
  case " $removed " in *" $r "*) f='%s is no longer in the list. Affected test cases:%s'; mv "req/$r.txt" "log/archive/$r.removed_$(date +%Y%m%d).txt"; rm -f "req/$r.extra" ;; esac
  say "$f" "$r" "$a"
  # shellcheck disable=SC2059
  { printf '%s ' "$(now)"; printf "$f\n" "$r" "$a"; } >> log/req_changes.txt
done
stale=''; for y in tc/*/*.yaml; do [ -f "$y" ] && [ -n "$(rs_quoted "$y" stale)" ] && stale="$stale $(tc_name "$y")"; done
if [ -n "$stale" ]; then work=1
  f='a definition row of the RS that is quoted in a test case has changed. Affected test cases:%s'; say "$f" "$stale"
  # shellcheck disable=SC2059
  { printf '%s ' "$(now)"; printf "$f\n" "$stale"; } >> log/req_changes.txt
fi
[ "$work" = 0 ] || say 'To rework the affected ones: %s' './reject.sh <tc> R10 "requirement changed"'
n=$(cat req/*.txt 2>/dev/null | turkish | wc -l)
[ "$n" = 0 ] || say 'NOTE: %s line(s) of the requirement texts are not in English. They are copied as they are into test cases and review packets.' "$n"
[ -z "$LIBRARY" ] || tools/library.sh compare
if vp_there; then tools/split_vp.sh --compare; else say 'Next: %s' 'tools/split_vp.sh <vp.csv>'; fi
exit 0
