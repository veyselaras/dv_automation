#!/usr/bin/env bash
# library.sh                          what is in the library: interfaces with their versions, and how often each was seen
# library.sh show <interface>         the requirements of an interface, and what is different between them
# library.sh compare [REQ...]         compares the RS of this project with the library -> req/library.csv. split_reqs.sh does it, too
# library.sh remember [interface...]  stores the requirements of this project with their accepted tests, or, for a project from before this
#                                     package, with the text of the VP and the old tests (OLD_TESTS). Without a name: every interface
# library.sh import <project> <rs.csv> <ID column> <text column> [<vp.csv> <test column> <requirement column> [<folder of its tests>]]
#                                     the same for an old project where this package is not installed: its exported RS and VP are enough
# library.sh keep <version> <file...>  stores the subscriber, scoreboard or SVA files of a version, e.g. i2c_2 old/tb/i2c_subscriber.svh
# library.sh rename <version> <name>  gives a version your own name, e.g. i2c_2 i2c_smbus
# library.sh code <REQ...>            checkers of other projects for requirements that are known -> code_drafts/library/ (cases: their tests)
#
# The library is a folder that all projects can reach (LIBRARY in settings.sh). accept.sh stores each accepted test there with its
# requirement. When a requirement comes that was seen before, its test is used again; when nothing is like it, the test says so.
#   <interface>/<number>/text.txt                   one folder for each text of a requirement
#   <interface>/<number>/<project>__<Req ID>/       one folder for each place it was seen: accepted test cases and tests, old VP text
#   versions.tsv, lessons.tsv                       which requirements a project had for an interface; reasons of rejected tests
#   code/<project>/, code/version_<version>/        locked checkers of the projects; files stored with "keep"
# Used by the other scripts: match, apply, mark, write, template, stamp, add, forget, lesson
. "$(dirname "$0")/common.sh"
cmd=${1:-}; [ $# -gt 0 ] && shift
L=$LIBRARY; export WORDS="$ROOT/tr/library_words.tsv"      # words of requirements that are not in English
[ -n "$L" ] || { case "$cmd" in match|apply|mark|write|template|stamp|add|forget|lesson|code) [ "$cmd" = apply ] || [ "$cmd" = write ] && exit 1; exit 0 ;; esac; die 'LIBRARY is empty in settings.sh. Write a folder there that all your projects can reach'; }
ME=$(project_name)
tmp=$(mktemp -d) || exit 1; trap 'rm -rf "$tmp"; [ -z "${LOCKED:-}" ] || rmdir "$L/.lock" 2>/dev/null' EXIT

lib_lock() {  # only one project writes at a time
  local i
  mkdir -p "$L" || die '%s cannot be written' "$L"
  for ((i = 0; i < 60; i++)); do mkdir "$L/.lock" 2>/dev/null && { LOCKED=1; return; }
    [ -z "$(find "$L/.lock" -maxdepth 0 -mmin +10 2>/dev/null)" ] || rmdir "$L/.lock" 2>/dev/null; sleep 0.5; done
  die 'the library is locked by another run: %s' "$L/.lock"
}
lib_index() {  # texts.tsv: entry, places it was seen, places with an accepted test, text without Req IDs. Everything is searched in this one file
  find "$L" -mindepth 3 -maxdepth 4 \( -name plain.txt -o -name info.txt -o -name '*.yaml' \) 2>/dev/null | L="$L" awk '
    { f = substr($0, length(ENVIRON["L"]) + 2); n = split(f, p, "/"); e = p[1] "/" p[2]
      if (p[3] == "plain.txt" && n == 3) { getline t < $0; close($0); text[e] = t }
      else if (n == 4 && p[4] == "info.txt") places[e] = places[e] (places[e] == "" ? "" : " ") p[3]
      else if (n == 4 && !((e, p[3]) in s)) { s[e, p[3]] = 1; accepted[e] = accepted[e] (accepted[e] == "" ? "" : " ") p[3] } }
    END { for (e in text) print e "\t" places[e] "\t" accepted[e] "\t" text[e] }' | sort > "$tmp/texts" && cat "$tmp/texts" > "$L/texts.tsv"
}
plain_all() {  # one line per requirement of the project: requirement, interface, text without Req IDs
  groups > "$tmp/groups"
  find req -maxdepth 1 -name '*.txt' | sort | G="$tmp/groups" PATTERN="$REQ_PATTERN" awk '
    BEGIN { while ((getline l < ENVIRON["G"]) > 0) { split(l, a, "\t"); g[a[1]] = a[2] } }
    { f = $0; r = f; sub(/.*\//, "", r); sub(/\.txt$/, "", r); t = ""; while ((getline l < f) > 0) t = t " " l; close(f)
      gsub(ENVIRON["PATTERN"], "REQID", t); gsub(/[ \t\r]+/, " ", t); sub(/^ /, "", t); sub(/ $/, "", t); print r "\t" (r in g ? g[r] : "other") "\t" t }'
}
version_files() { (cd "$L/code/version_$1" 2>/dev/null && ls) | tr '\n' ' ' | sed 's/ $//'; }      # <version>: files stored with "keep"
groups() {  # requirement, interface it belongs to. Looked for in the Req ID, the other columns, the title of the section and the text
  { grep -H . req/*.extra 2>/dev/null | sed 's|^req/\(.*\)\.extra:[^:]*: *|X\t\1\t|'; sed 's/^/R\t/' req/rows.tsv; } 2>/dev/null | OWN="$INTERFACES" awk -F'\t' '
    function known(x, caps,   n, w, i, t) { gsub(/[Aa][Rr][Ii][Nn][Cc][ -]*429/, "A429", x); x = strip(x); n = split(x, w, /[^A-Za-z0-9]+/)
      for (i = 1; i <= n; i++) { t = tolower(w[i]); sub(/^(i2c|spi|uart|can|axi)[0-9]$/, "&", t); if (t in name && (!caps || w[i] ~ /[A-Z0-9]/)) return name[t]
        if (match(t, /^(i2c|spi|uart|can|apb|pwm|adc|dac)[0-9]+$/)) { sub(/[0-9]+$/, "", t); if (t == "i") t = "i2c"; if (t in name) return name[t] } } return "" }
    function strip(x,   o) { o = ""; while (match(x, /[A-Za-z]-[0-9]/)) { o = o substr(x, 1, RSTART); x = substr(x, RSTART + 2) } return o x }      # RS-422 -> RS422
    function heading(x) { return x ~ /^[0-9]+(\.[0-9]+)*[.)]?[ ]+[A-Z]/ && x !~ /[=;:]/ && split(x, tmp2, " ") <= 9 }
    function title(x) { sub(/^[0-9.)]+[ ]+/, "", x); x = tolower(x); gsub(/\([^)]*\)/, "", x); gsub(/(^| )(the|a|an|of|for|and|interfaces?|requirements?|general|module|block|functions?|unit|bus|link|specification)( |$)/, " ", x); gsub(/(^| )(the|a|an|of|for|and|interfaces?|requirements?|general|module|block|functions?|unit|bus|link)( |$)/, " ", x)
      gsub(/[^a-z0-9]+/, "_", x); gsub(/^_+|_+$/, "", x); return substr(x, 1, 30) }
    BEGIN { n = split("i2c=i2c,iic,smbus,pmbus,twi spi=spi,qspi uart=uart,rs232,rs422,rs485 can=can,canfd,canopen a429=a429,arinc429 1553=1553,mil1553 a664=a664,afdx axi=axi,axi3,axi4,axi4lite apb=apb ahb=ahb avalon=avalon ethernet=ethernet,gmii,rgmii,sgmii,mii,rmii pcie=pcie usb=usb jtag=jtag spacewire=spacewire,spw adc=adc dac=dac pwm=pwm ddr=ddr,ddr2,ddr3,ddr4,sdram sram=sram flash=flash fram=fram eeprom=eeprom " ENVIRON["OWN"], z, " ")
      for (i = 1; i <= n; i++) { split(z[i], y, "="); if (y[2] == "") y[2] = y[1]; k = split(tolower(y[2]), v, ","); for (j = 1; j <= k; j++) name[v[j]] = tolower(y[1]) } }
    $1 == "X" { if (!($2 in extra)) extra[$2] = known($3, 1); next }
    $1 != "R" { next }
    $2 != list { list = $2; head = "" }
    $4 == "-" { if (heading($5)) { head = known($5, 1); if (head == "") head = title($5) } next }
    { g = known($4, 0); if (g == "") g = extra[$4]; if (g == "") { g = head; if (g == "" || g == "other") { x = known($5, 1); if (x != "") g = x } } print $4 "\t" (g == "" ? "other" : g) }'
}
compare() {  # [<req>...]: rows of library.awk
  local only=''; [ $# -eq 0 ] || only=" $* "
  [ -s "$tmp/all" ] || plain_all > "$tmp/all"
  LIB="$L/texts.tsv" LIMIT="${LIBRARY_SIMILAR:-60}" ONLY="$only" ME="${OWN-$ME}" awk -f tools/library.awk < "$tmp/all"
}
found() {  # <req>: compares one requirement -> F_GROUP F_LEVEL F_ENTRY F_PERCENT F_PROJECTS F_ACCEPTED F_DIFF F_WORDS
  IFS=$'\t' read -r _ F_GROUP F_LEVEL F_ENTRY F_PERCENT _ F_PROJECTS F_ACCEPTED F_DIFF F_WORDS _ < <(compare "$1")
}
place_of() {  # <entry> [<req>]: the place whose accepted tests are the template: the newest one, of another requirement than this. Without any: one with old material
  local p here="$ME__${2:-}" best='' date best_date='' f
  for p in "$L/$1"/*/; do
    p=${p%/}; [ -f "$p/info.txt" ] || continue; [ "${p##*/}" != "$here" ] || continue
    f=$(ls "$p"/*.yaml 2>/dev/null | head -1); date=$(sed -n 's/^date=//p' "$p/info.txt"); [ -n "$f" ] && date="1$date" || { ls "$p"/old_* > /dev/null 2>&1 && date="0$date" || continue; }
    if [[ "$date" > "$best_date" ]]; then best=$p; best_date=$date; fi
  done
  printf '%s' "$best"
}
field_value() {  # <req>: text of the library field for the requirement found last
  case "$F_LEVEL" in
    SAME) printf '%s same text' "$F_ENTRY" ;; VALUES) printf '%s other values: %s' "$F_ENTRY" "$F_DIFF" ;; SIMILAR) printf '%s similar %s %%: %s' "$F_ENTRY" "$F_PERCENT" "$F_DIFF"; [ "$F_WORDS" = - ] || printf ' (look at: %s)' "$F_WORDS" ;;
    *) if [ "$F_ENTRY" = - ]; then printf 'NEW, not like any requirement seen before'; else printf 'NEW, not like any requirement seen before (closest: %s, %s %%)' "$F_ENTRY" "$F_PERCENT"; fi ;; esac
}
defs() { rs_related "$1" | sed -E 's/^RS row [^:(]*(\([^)]*\))?: *//' | grep -v -x -E "[0-9]+(\.[0-9]+)*[.)]? .{0,60}" | sort -u; }      # <req>: definitions of the RS that belong to it, without row numbers and titles
title_of() {  # <req>: title of the section of the RS it stands in, without the number
  R="$1" awk -F'\t' '$1 != list { list = $1; t = "" } $3 == "-" && $4 ~ /^[0-9]+(\.[0-9]+)*[.)]?[ ]+[A-Z]/ && $4 !~ /[=;:]/ && split($4, w, " ") <= 9 { t = $4; sub(/^[0-9.)]+[ ]+/, "", t) } $3 == ENVIRON["R"] { print t; exit }' req/rows.tsv 2>/dev/null
}
same_around() {  # <req> <place>: do the RS rows that belong to it say the same as there? A text alone can be the same and mean something else
  defs "$1" > "$tmp/now"; sort -u "$2/related.txt" 2>/dev/null | cmp -s - "$tmp/now" || return 1
  [ "$(grep -i '^extra=DAL' "$2/info.txt" | cut -d= -f2- | one_line)" = "$(grep -i '^DAL' "req/$1.extra" 2>/dev/null | one_line)" ] || return 1      # another level needs other tests
  local w; w=$(sed -n 's/^pointer\t//p' "$WORDS" 2>/dev/null | tr ' ' '|')
  # What it points to can be different: "Table 3", "Appendix B", "as defined in ..."
  ! grep -q -i -E "(^|[^a-z])((tables?|figures?|sections?|appendix|annex|chapters?)[ -]*[0-9(]|icd|documents?([^a-z]|$)${w:+|$w}|(specified|defined|described|given|listed|shown) (in|by|below|above)|according to|refer to|see )" "req/$1.txt" || return 1
  ! grep -q -E '(^|[^A-Za-z])([Tt]able|[Ff]igure|[Ss]ection|[Aa]ppendix|[Aa]nnex|[Cc]hapter)[ -]+[A-Z]([^a-z]|$)' "req/$1.txt" || return 1
  # "The output shall be 0 after reset": without a name in the text it depends on the title above it
  grep -q -E '[A-Z][A-Z0-9_]+|[A-Za-z0-9]_[A-Za-z0-9]' "req/$1.txt" || [ "$(sed -n 's/^title=//p' "$2/info.txt")" = "$(title_of "$1")" ]
}
norm_tc() {  # <yaml>: stimulus, expected and checker without row numbers and Req IDs, to compare two test cases
  { yaml_get "$1" stimulus; yaml_get "$1" expected; yaml_get "$1" checker; } | sed -E -e 's/RS row [0-9]+( of [A-Za-z0-9_.-]+)?/RS row/g' -e "s/$REQ_PATTERN/REQID/g" | tr -s ' \t\r\n' ' '
}

case "$cmd" in
# ---------------------------------------------------------------- Overview --
'')
  [ -s "$L/texts.tsv" ] || { say 'The library is empty: %s. accept.sh fills it; for a finished project: %s' "$L" 'tools/library.sh remember'; exit 0; }
  cut -f1 "$L/texts.tsv" | cut -d/ -f1 | sort -u | while IFS= read -r i; do
    say '%s: %s requirement text(s), %s with an accepted test' "$i" "$(grep -c "^$i/" "$L/texts.tsv")" "$(awk -F'\t' -v i="$i/" 'index($1, i) == 1 && $3 != ""' "$L/texts.tsv" | wc -l)"
    sort "$L/versions.tsv" 2>/dev/null | awk -F'\t' -v i="$i" '$2 == i { if (!($1 in n)) order[++m] = $1; n[$1] = split($5, z, " "); p[$1] = p[$1] (p[$1] == "" ? "" : ", ") $3 } END { for (k = 1; k <= m; k++) printf "  %-20s %3d   %s\n", order[k], n[order[k]], p[order[k]] }'
  done
  exit 0 ;;

show)
  [ -n "${1:-}" ] && grep -q "^$1/" "$L/texts.tsv" 2>/dev/null || die "there is no interface '%s' in the library. The names: %s" "${1:-}" "$(cut -d/ -f1 "$L/texts.tsv" 2>/dev/null | sort -u | tr '\n' ' ')"
  # Each text is compared with the ones before it; what is like an earlier one is shown below it with the difference only
  I="$1/" awk -F'\t' 'index($1, ENVIRON["I"]) == 1 { print $1 "\t" $2 "\t" $4 }' "$L/texts.tsv" > "$tmp/in"; : > "$tmp/heads"; : > "$tmp/family"
  while IFS=$'\t' read -r e places text; do
    row=$(printf '%s\t%s\t%s\n' "$e" "$1" "$text" | LIB="$tmp/heads" LIMIT="${LIBRARY_SIMILAR:-60}" ONLY='' ME='' awk -f tools/library.awk); n=$(printf '%s' "$places" | wc -w)
    v=$(awk -F'\t' -v e="$e" '{ n = split($5, z, " "); for (i = 1; i <= n; i++) if (z[i] == e) o = o " " $1 } END { print o }' "$L/versions.tsv" 2>/dev/null | tr ' ' '\n' | grep . | sort -u | paste -sd' ' -)
    if [ "$(printf '%s' "$row" | cut -f3)" = NEW ]; then printf '%s\t%s\t%s\t%s\n' "$e" "$places" "$places" "$text" >> "$tmp/heads"; h=$e; d=$text; else h=$(printf '%s' "$row" | cut -f4); d="  $(printf '%s' "$row" | cut -f9)"; fi
    printf '%s\t%s\t%s\t%s\t%s\n' "$h" "$e" "$n" "${v:--}" "$d" >> "$tmp/family"
  done < "$tmp/in"
  sort -s -k1,1 "$tmp/family" | awk -F'\t' '{ if ($5 ~ /^  /) printf "       %s (%dx, %s): %s\n", $2, $3, $4, substr($5, 3); else printf "%s (%dx, %s)\n  %s\n", $2, $3, $4, $5 }'
  exit 0 ;;

rename)
  [ $# -eq 2 ] && printf '%s' "$2" | grep -q -x -E '[A-Za-z0-9_.-]+' || die 'Usage: %s' 'tools/library.sh rename <version> <name>'
  cut -f1 "$L/versions.tsv" 2>/dev/null | grep -q -x -F -- "$1" || die "there is no version '%s'" "$1"
  lib_lock; A="$1" B="$2" awk -F'\t' 'BEGIN { OFS = "\t" } $1 == ENVIRON["A"] { $1 = ENVIRON["B"] } { print }' "$L/versions.tsv" > "$tmp/v" && cat "$tmp/v" > "$L/versions.tsv"
  [ ! -d "$L/code/version_$1" ] || [ -e "$L/code/version_$2" ] || mv "$L/code/version_$1" "$L/code/version_$2"; say '%s is now %s' "$1" "$2"; exit 0 ;;

keep)
  [ $# -ge 2 ] || die 'Usage: %s' 'tools/library.sh keep <version> <file...>'
  v=$1; shift; cut -f1 "$L/versions.tsv" 2>/dev/null | grep -q -x -F -- "$v" || die "there is no version '%s'. The names: %s" "$v" "$(cut -f1 "$L/versions.tsv" 2>/dev/null | sort -u | tr '\n' ' ')"
  for f in "$@"; do [ -f "$f" ] || die '%s does not exist' "$f"; done
  lib_lock; mkdir -p "$L/code/version_$v"; cp "$@" "$L/code/version_$v/" || die '%s cannot be written' "$L"; say 'Stored for %s: %s' "$v" "$(version_files "$v")"; exit 0 ;;

import)
  case $# in 4|7|8) ;; *) die 'Usage: %s' 'tools/library.sh import <project> <rs.csv> <ID column> <text column> [<vp.csv> <test column> <requirement column> [<folder of its tests>]]' ;; esac
  for f in "$2" ${5:+"$5"}; do [ -f "$f" ] || die '%s does not exist' "$f"; done
  [ -z "${8:-}" ] || [ -d "$8" ] || die '%s does not exist' "$8"
  mkdir -p "$L" || die '%s cannot be written' "$L"
  full() { (cd "$(dirname "$1")" && printf '%s/%s' "$PWD" "$(basename "$1")"); }; quoted() { printf "%s='%s'\n" "$1" "$(printf '%s' "$2" | sed "s/'/'\\\\''/g")"; }
  d="$tmp/old"; mkdir -p "$d/tr"; cp -r tools settings.sh "$d/"; cp tr/messages.tsv tr/words.txt tr/library_words.tsv "$d/tr/" 2>/dev/null
  { echo; quoted PROJECT "$1"; quoted LIBRARY "$(cd "$L" && pwd)"; quoted OLD_TESTS "$([ -z "${8:-}" ] || full "$8")"; quoted REQ_PATTERN "${OLD_REQ_PATTERN:-$REQ_PATTERN}"; } >> "$d/settings.sh"
  "$d/tools/split_reqs.sh" "$(full "$2")" "$3" "$4" > "$tmp/log" || { cat "$tmp/log"; exit 1; }
  [ $# -lt 7 ] || "$d/tools/split_vp.sh" "$(full "$5")" "$6" "$7" > "$tmp/log" || { cat "$tmp/log"; exit 1; }
  [ ! -s "$L/texts.tsv" ] || IMPORT=1 "$d/tools/library.sh" compare; "$d/tools/library.sh" remember; exit ;;
esac

# ----------------------------------------------- Requirements of this project ---
versions_of() {  # stdin: rows of compare. Per interface: name, requirements, same, values, similar, new, closest version, its projects, % of its texts that are the same, % that is known
  V="$L/versions.tsv" ME="$ME" awk -F'\t' '
    BEGIN { while ((getline l < ENVIRON["V"]) > 0) { split(l, a, "\t"); v = a[1]; if (a[3] == ENVIRON["ME"]) continue
        if (!(v in size)) names[++nv] = v; if (!((v, a[3]) in had)) { had[v, a[3]] = 1; proj[v] = proj[v] (proj[v] == "" ? "" : ", ") a[3] }
        size[v] = split(a[5], z, " "); for (i = 1; i <= size[v]; i++) in_v[v, z[i]] = 1 } }
    { g = $2; if (!(g in n)) order[++m] = g; n[g]++; c[g, $3]++; if ($3 != "NEW") for (k = 1; k <= nv; k++) if ((names[k], $4) in in_v) { near[g, names[k]] += ($3 == "SAME" ? 1 : $3 == "VALUES" ? 0.9 : $5 / 100 * 0.8); if ($3 == "SAME") same[g, names[k]]++ } }
    END { for (i = 1; i <= m; i++) { g = order[i]; best = ""; top = 0
        for (k = 1; k <= nv; k++) { v = names[k]; x = near[g, v] / (size[v] > n[g] ? size[v] : n[g]); if (x > top + 0.000001) { top = x; best = v } }
        if (top < 0.3) best = ""
        print g, n[g], c[g, "SAME"] + 0, c[g, "VALUES"] + 0, c[g, "SIMILAR"] + 0, c[g, "NEW"] + 0, (best == "" ? "-" : best), (best == "" ? "-" : proj[best]), (best == "" ? 0 : int(100 * same[g, best] / (size[best] > n[g] ? size[best] : n[g]) + 0.5)), int(100 * top + 0.5) } }' OFS='\t'
}
if [ "$cmd" = compare ]; then
  [ -s "$L/texts.tsv" ] || { say 'The library is empty: %s. accept.sh fills it; for a finished project: %s' "$L" 'tools/library.sh remember'; exit 0; }
  ls req/*.txt > /dev/null 2>&1 || die 'the folder req/ is empty. First run: %s' 'tools/split_reqs.sh'
  for r in "$@"; do [ -f "req/$r.txt" ] || die '%s does not exist. First run: %s' "req/$r.txt" 'tools/split_reqs.sh'; done
  compare "$@" > "$tmp/cmp"
  [ $# -gt 0 ] || awk -F'\t' 'BEGIN { OFS = "\t" } { x = ($3 == "SAME" ? "same text" : $3 == "VALUES" ? "other values" : $3 == "SIMILAR" ? "similar" : "NEW"); print $1, $2, x, $4, $5, $7, $8, ($9 == "-" ? "" : $9), ($10 == "-" ? "" : $10) }' "$tmp/cmp" |
    csv_write req/library.csv 'req;interface;result;library_entry;percent;projects;accepted_tests;differences;important_words'
  say 'Compared with the library: %s requirement(s)' "$(wc -l < "$tmp/cmp")"
  versions_of < "$tmp/cmp" | while IFS=$'\t' read -r g n same values similar new v projects common _; do
    if [ "$v" = - ]; then say '  %s: %s, this interface was not seen before (same: %s, other values: %s, similar: %s, new: %s)' "$g" "$n" "$same" "$values" "$similar" "$new"
    elif [ "$common" -ge 90 ]; then say '  %s: %s, this is version %s (seen in %s). Same: %s, other values: %s, similar: %s, new: %s' "$g" "$n" "$v" "$projects" "$same" "$values" "$similar" "$new"
    else say '  %s: %s, closest version %s (seen in %s). Same: %s, other values: %s, similar: %s, new: %s' "$g" "$n" "$v" "$projects" "$same" "$values" "$similar" "$new"; fi
    f=$(version_files "$v"); [ -z "$f" ] || say '    checkers stored for %s: %s' "$v" "$f"
  done
  new=$(awk -F'\t' '$3 == "NEW" { print $1 }' "$tmp/cmp" | tr '\n' ' ')
  [ -z "$new" ] || [ -n "${IMPORT:-}" ] || say 'NEW, not like any requirement seen before: %s' "$(printf '%s' "$new" | fold -s -w 600 | head -1)"
  [ $# -gt 0 ] || [ -n "${IMPORT:-}" ] || say 'The list: %s' 'req/library.csv'
  exit 0
fi

# -------------------------------------------------- What the model reads ----
case "$cmd" in match|code|cases|template) for_model ;; esac
if [ "$cmd" = match ]; then      # <req>
  [ -s "$L/texts.tsv" ] || exit 0
  found "$1"; echo "=== Library: known from earlier projects?"
  if [ "$F_LEVEL" = NEW ]; then
    echo "NEW. No requirement that was seen before is like this one.$([ "$F_ENTRY" = - ] || echo " The closest is $F_ENTRY ($F_PERCENT %): $(head -c 400 "$L/$F_ENTRY/text.txt" | one_line)")"
    echo "There is no template. Work out the test cases your own way, from the RS alone. Do not press this requirement into the pattern of another one."; exit 0
  fi
  echo "KNOWN: library entry $F_ENTRY, seen in $F_PROJECTS project(s), accepted tests in $F_ACCEPTED place(s)."
  case "$F_LEVEL" in SAME) echo "The text is the same." ;; VALUES) echo "The same text with other values, old -> new: $F_DIFF" ;;
    *) echo "The text is similar ($F_PERCENT %), old -> new: $F_DIFF"; [ "$F_WORDS" = - ] || echo "Look closely at these words, they can turn the meaning around: $F_WORDS" ;; esac
  p=$(place_of "$F_ENTRY" "$1"); [ -n "$p" ] || { echo "No test is stored for it yet."; exit 0; }
  echo; echo "Text at that time (${p##*/}):"; sed 's/^/  /' "$L/$F_ENTRY/text.txt"
  defs "$1" > "$tmp/now"; sort -u "$p/related.txt" > "$tmp/then" 2>/dev/null
  if [ -s "$tmp/then" ] && ! cmp -s "$tmp/now" "$tmp/then"; then
    echo "Definitions next to it in the RS that are not the same:"; comm -13 "$tmp/now" "$tmp/then" | head -8 | cut -c1-300 | sed 's/^/  then: /'; comm -23 "$tmp/now" "$tmp/then" | head -8 | cut -c1-300 | sed 's/^/  now:  /'
  fi
  if ls "$p"/*.yaml > /dev/null 2>&1; then
    echo; echo "Test cases that were accepted for it:"
    for y in "$p"/*.yaml; do echo "--- $(basename "$y" .yaml)"; for a in stimulus expected checker; do echo "$a:"; yaml_get "$y" "$a" | sed 's/^/  /'; done; done
    echo; echo "Use these test cases as the template: the same number of files, the same steps, the same checks. Change everything that follows from the differences, also values that were calculated from an old value. The expected result still comes from the RS of this project: where the template and this RS do not fit together, follow the RS and write the difference in \`open_questions\`. Row numbers of the RS (RS row N) are different here."
  else
    echo; echo "It was tested in that project before this library was used. A guide for the steps, not a source of the expected result:"; head -c 8000 "$p/old_vp.txt" 2>/dev/null
    for f in "$p"/old_*; do [ "${f##*/}" = old_vp.txt ] || echo "(There is also an old test: ${f##*/})"; done
  fi
  exit 0
fi

template_of() {  # <yaml> -> TPL (path without the ending) from its library field
  TPL=$(yaml_get "$1" library | one_line | sed -n 's/.*| template \([^ |]*\).*/\1/p'); ENTRY=$(yaml_get "$1" library | one_line | sed -n 's|^\([a-z0-9_]*/[0-9][0-9]*\) .*|\1|p')
  [ -n "$TPL" ] && TPL="$L/$ENTRY/$TPL"
}
if [ "$cmd" = mark ]; then      # <yaml...>: writes the library field
  [ -s "$L/texts.tsv" ] || exit 0
  for y in "$@"; do
    [ -f "$y" ] || continue
    text=''; worst=0
    for r in $(req_ids "$y"); do      # several requirements in one test case: the one that is least known counts
      [ -f "req/$r.txt" ] || continue; found "$r"
      case "$F_LEVEL" in SAME) k=1 ;; VALUES) k=2 ;; SIMILAR) k=3 ;; *) k=4 ;; esac
      [ "$k" -gt "$worst" ] || continue
      worst=$k; text=$(field_value | cut -c1-600)
      [ "$k" = 4 ] && continue
      p=$(place_of "$F_ENTRY" "$r"); t=''
      [ "$k" != 1 ] || [ -z "$p" ] || same_around "$r" "$p" || text="$text, other definitions around it"
      if ls "$p"/*.yaml > /dev/null 2>&1; then      # the test case of the template that is most like this one
        for f in "$p"/*.yaml; do printf 'x/%s\tp\tp\t%s\n' "$(basename "$f" .yaml)" "$(norm_tc "$f")"; done > "$tmp/tcs"
        t=$(printf 'q\tx\t%s\n' "$(norm_tc "$y")" | LIB="$tmp/tcs" LIMIT=0 ONLY='' ME='' awk -f tools/library.awk | cut -f4); t=${t#x/}; [ "$t" != - ] || t=$(basename "$(ls "$p"/*.yaml | head -1)" .yaml)
        text="$text | template ${p##*/}/$t"
      else text="$text | no accepted test yet"; fi
      text="$text | seen in $F_PROJECTS project(s)"
    done
    [ -z "$text" ] || yaml_set "$y" library "$text"
  done
  exit 0
fi

if [ "$cmd" = apply ]; then      # <req>: test cases from the library if the text is the same and was accepted often enough. Prints nothing and returns 1 if the model has to do it
  [ -s "$L/texts.tsv" ] && [ "${LIBRARY_APPLY:-0}" -gt 0 ] || exit 1
  r=$1; found "$r"; [ "$F_LEVEL" = SAME ] && [ "$F_ACCEPTED" -ge "$LIBRARY_APPLY" ] || exit 1
  p=$(place_of "$F_ENTRY" "$r"); ls "$p"/*.yaml > /dev/null 2>&1 || exit 1
  same_around "$r" "$p" || exit 1
  base="tc_$(printf '%s' "${r#[Rr][Ee][Qq]-}" | tr 'A-Z-' 'a-z_' | tr -c 'a-z0-9_' '_')"; n=0; : > "$tmp/files"
  for y in "$p"/*.yaml; do
    n=$((n + 1)); new="tc/draft/${base}_$(printf '%02d' "$n").yaml"; [ ! -e "$new" ] || exit 1
    # The rows of the RS that the test case uses must be here with the same text. Their new numbers are written
    cp "$y" "$tmp/$n.yaml"; rows=$(rs_named "$y"); : > "$tmp/map"
    if [ -n "$rows" ]; then
      ! { yaml_get "$y" stimulus; yaml_get "$y" expected; } | grep -q 'RS rows' || exit 1
      while IFS= read -r row; do
        t=$(yaml_get "$y" req_text | R="[$row] " awk 'index($0, ENVIRON["R"]) == 1 { print substr($0, length(ENVIRON["R"]) + 1); exit }')
        now=$(T="$t" SEVERAL="$(rs_lists)" awk -F'\t' 'ENVIRON["T"] != "" && $4 == ENVIRON["T"] { print "RS row " $2 (ENVIRON["SEVERAL"] + 0 > 1 ? " of " $1 : ""); exit }' req/rows.tsv)
        [ -n "$now" ] || exit 1
        printf '%s\t%s\n' "$row" "$now" >> "$tmp/map"
      done <<< "$rows"
    fi
    [ "$(yaml_get "$y" req | wc -w)" = 1 ] || exit 1
    M="$tmp/map" OLD="${p##*__}" NEW="$r" awk '
      function put(x, a, b,   p, o, c) { o = ""; while ((p = index(x, a))) { c = substr(x, p + length(a), 1); o = o substr(x, 1, p - 1) (c ~ /[0-9]/ ? a : b); x = substr(x, p + length(a)) } return o x }
      BEGIN { while ((getline l < ENVIRON["M"]) > 0) { split(l, a, "\t"); n++; from[n] = a[1]; to[n] = a[2] } }
      { for (i = 1; i <= n; i++) $0 = put($0, from[i], "\001" i "\001"); for (i = 1; i <= n; i++) { k = "\001" i "\001"; while ((q = index($0, k))) $0 = substr($0, 1, q - 1) to[i] substr($0, q + length(k)) }
        if (ENVIRON["OLD"] != "") $0 = put($0, ENVIRON["OLD"], ENVIRON["NEW"]); print }' "$y" > "$tmp/$n.yaml"
    yaml_set "$tmp/$n.yaml" req "$r"
    v=''; if vp_there; then v=$(vp_of "$r" | head -1); [ -n "$v" ] || { v=$(yaml_get "$y" vp_test | one_line); v="NEW ${v#NEW }"; [ "$v" != 'NEW ' ] || v="NEW $r"; }; fi
    yaml_set "$tmp/$n.yaml" vp_test "$v"
    e=$(yaml_get "$y" example | head -1); [ -f "tests/examples/${e%.svh}.svh" ] || yaml_set "$tmp/$n.yaml" example ''
    for a in $(tc_techniques "$tmp/$n.yaml"); do technique_file "$a" > /dev/null || { yaml_set "$tmp/$n.yaml" technique ''; break; }; done
    for a in open_questions approved_by approval_date reject_note; do yaml_set "$tmp/$n.yaml" "$a" ''; done
    printf '%s\t%s\n' "$tmp/$n.yaml" "$new" >> "$tmp/files"
  done
  while IFS=$'\t' read -r a b; do cp "$a" "$b"; printf '%s\n' "$b"; done < "$tmp/files"
  exit 0
fi

# ------------------------------------------------------ Writing the test ----
if [ "$cmd" = write ]; then      # <tc>: the test from the library if the requirement and the test case are the same as there. Returns 1 if the model has to write it
  tc=$1; d=$(tc_find "$tc") || exit 1; y="tc/$d/$tc.yaml"; r=$(req_ids "$y" | head -1)
  [ -s "$L/texts.tsv" ] && [ "${LIBRARY_APPLY:-0}" -gt 0 ] && ! yaml_filled "$y" reject_note || exit 1
  template_of "$y"; [ -n "$TPL" ] && [ -f "$TPL.svh" ] && [ -f "$TPL.yaml" ] || exit 1
  found "$r"; [ "$F_LEVEL" = SAME ] && [ "$F_ACCEPTED" -ge "$LIBRARY_APPLY" ] && [ "$(norm_tc "$y")" = "$(norm_tc "$TPL.yaml")" ] || exit 1
  place=${TPL%/*}; same_around "$r" "$place" || exit 1; v=$(yaml_get "$y" vp_test | one_line); printf '%s' "$v" | grep -q '[^ -~]' && v=''
  A="${TPL##*/}" B="$tc" OLD="${place##*__}" NEW="$r" VP="$v" awk '
    function put(x, a, b,   p, o, c, d) { o = ""; while ((p = index(x, a))) { d = (p == 1 ? "" : substr(x, p - 1, 1)); c = substr(x, p + length(a), 1); o = o substr(x, 1, p - 1) (c ~ /[A-Za-z0-9_]/ || d ~ /[A-Za-z0-9_]/ ? a : b); x = substr(x, p + length(a)) } return o x }
    { sub(/\r$/, "") } /^\/\/ (Library|OWN SOLUTION) *:/ { next } /^\/\/ VP test *:/ { if (ENVIRON["VP"] != "") print "// VP test   : " ENVIRON["VP"]; next }
    { print put(put($0, ENVIRON["A"], ENVIRON["B"]), ENVIRON["OLD"], ENVIRON["NEW"]) }' "$TPL.svh" > "tests/generated/$tc.svh"
  printf 'library %s (test of %s, written by %s)\n' "$ENTRY" "${place##*/}" "$(sed -n 's/^author=//p' "$place/info.txt")"; exit 0
fi

lessons() {  # <req>: reasons of earlier rejects for this requirement, then for this interface
  E="$F_ENTRY" G="$F_GROUP" awk -F'\t' '$1 == ENVIRON["E"] && $1 != "-" { a[++n] = $6 ": " $7; next } $2 == ENVIRON["G"] && $2 != "other" { b[++m] = $6 ": " $7 }
    END { for (i = n; i > 0 && k < 6; i--) if (!(a[i] in s)) { s[a[i]] = 1; k++; print "- " a[i] } for (i = m; i > 0 && k < 6; i--) if (!(b[i] in s)) { s[b[i]] = 1; k++; print "- " b[i] } }' "$L/lessons.tsv" 2>/dev/null
}
if [ "$cmd" = template ]; then      # <tc>: part of the request to the model. Puts the accepted test into log/<tc>/template.svh
  tc=$1; d=$(tc_find "$tc") || exit 0; y="tc/$d/$tc.yaml"; r=$(req_ids "$y" | head -1); [ -s "$L/texts.tsv" ] && [ -n "$r" ] || exit 0
  found "$r"; f=$(yaml_get "$y" library | one_line); mkdir -p "log/$tc"
  case "$f" in
    NEW*) echo; echo 'NEW REQUIREMENT: nothing like it was seen before, there is no template. Solve it your own way with the tasks you have. In front of each part where you had to choose the way yourself write a comment line that starts with "// OWN SOLUTION:" and says in one sentence what you chose and why.' ;;
    ?*) template_of "$y"
        if [ -n "$TPL" ] && [ -f "$TPL.svh" ]; then
          cp "$TPL.svh" "log/$tc/template.svh"; echo; echo "This requirement was tested before in another project (library ${f%% | *})."
          echo "The accepted test of that project is log/$tc/template.svh. Use it as the template instead of the example: the same structure and the same kind of checks. Take every value from the test case below, not from the template. Tasks, constants and names can be different in this project: only those in prompt/tasks.svh and prompt/constants.svh count."
        else
          p=$(place_of "$F_ENTRY" "$r"); [ -z "$p" ] || for o in "$p"/old_*; do case "${o##*/}" in old_vp.txt|'old_*') continue ;; esac; head -c 60000 "$o" > "log/$tc/old_test.txt"
            echo; echo "This requirement was tested before in another project. The old test is log/$tc/old_test.txt. It shows the order of the accesses, nothing else: it does not follow the rules of this project, and its values can be different."; break; done
        fi ;;
  esac
  lessons "$r" > "$tmp/lessons"; [ ! -s "$tmp/lessons" ] || { echo; echo 'Mistakes that were made before with this requirement or this interface. Do not repeat them:'; cat "$tmp/lessons"; }
  exit 0
fi

if [ "$cmd" = stamp ]; then      # <tc>: writes the "// Library" line into the generated test. A script does it, so it is never forgotten
  tc=$1; d=$(tc_find "$tc") || exit 0; t="tests/generated/$tc.svh"; x=$(lib_short "tc/$d/$tc.yaml"); [ -n "$x" ] && [ -f "$t" ] || exit 0
  X="// Library   : $x" awk '{ sub(/\r$/, "") } /^\/\/ Library *:/ { next } { l[++n] = $0; if (!at && n < 12 && /^\/\/ Req *:/) at = n }
    END { if (!at) print ENVIRON["X"]; for (i = 1; i <= n; i++) { print l[i]; if (i == at) print ENVIRON["X"] } }' "$t" > "$tmp/t" && cat "$tmp/t" > "$t"
  exit 0
fi

if [ "$cmd" = code ] || [ "$cmd" = cases ]; then      # <anything with Req IDs>: checkers that other projects locked for the same requirements; cases: the lists that tested them
  [ -s "$L/texts.tsv" ] || exit 0
  echo 'Known from earlier projects (library):'; : > "$tmp/asked"
  for r in $(printf '%s\n' "$*" | grep -oE "$REQ_PATTERN" | sort -u); do
    [ -f "req/$r.txt" ] || continue; found "$r"; printf '%s\n' "$F_GROUP" >> "$tmp/asked"
    if [ "$F_LEVEL" = NEW ]; then echo "- $r: NEW, not like any requirement seen before"; continue; fi
    echo "- $r: $(field_value)"; p=$(place_of "$F_ENTRY" "$r"); [ -n "$p" ] || continue; o=${p##*/}; o=${o%%__*}
    for c in $(cat "$p"/*.yaml 2>/dev/null | sed -n "s/^checker: *'\{0,1\}[a-z]* \([A-Za-z0-9_]*\).*/\1/p" | sort -u); do
      if [ "$cmd" = cases ]; then f="checker_tests/library/${o}_$c.cases"; [ -f "$L/code/$o/checker_tests/$c.cases" ] || continue
        mkdir -p checker_tests/library; grep -v '^approv' "$L/code/$o/checker_tests/$c.cases" > "$f"; echo "  the approved list of cases of $c in $o: $f. Use it as the template and change what is different."; continue; fi
      awk -F'\t' -v c="$c" '{ n = $1; sub(/.* /, "", n) } n == c { print $2 }' "$L/code/$o/checkers.tsv" 2>/dev/null | while IFS= read -r f; do
        mkdir -p "code_drafts/library/$o/$(dirname "$f")"; cp "$L/code/$o/$f" "code_drafts/library/$o/$f" && echo "  checker $c that was locked in $o: code_drafts/library/$o/$f. Use it as the template and change what is different."
      done
    done
  done
  [ "$cmd" = code ] && ls -d "$L"/code/version_* > /dev/null 2>&1 || exit 0
  compare > "$tmp/cmp"; versions_of < "$tmp/cmp" | while IFS=$'\t' read -r g _ _ _ _ _ v _ _ known; do      # files of the version this interface is closest to
    grep -q -x -F -- "$g" "$tmp/asked" && f=$(version_files "$v") && [ -n "$f" ] || continue
    mkdir -p "code_drafts/library/$v"; cp "$L/code/version_$v"/* "code_drafts/library/$v/"
    echo "- The interface $g is closest to version $v of the library ($known % known). Its checkers are in code_drafts/library/$v/: $f. Use them as the template and change what is different."
  done
  exit 0
fi

# -------------------------------------------------------------- Learning ----
iface_of_version() { awk -F'\t' -v v="$1" '$1 == v { print $2; exit }' "$L/versions.tsv" 2>/dev/null; }
store() {  # <interface...>: every requirement of these interfaces gets its entry and its place in the library, and the version is recorded
  local r g level entry key n iface place old v common date; date=$(now)
  OWN='' compare > "$tmp/cmp"; versions_of < "$tmp/cmp" > "$tmp/ver"; : > "$tmp/keys"; : > "$tmp/entries"
  while IFS=$'\t' read -r r g level entry _ _ _ _ _ _ key; do
    case " $* " in *" $g "*) ;; *) continue ;; esac
    if [ "$level" != SAME ]; then
      entry=$(K="$key" awk -F'\t' '$1 == ENVIRON["K"] { print $2; exit }' "$tmp/keys")      # the same text twice in this project
      if [ -z "$entry" ]; then      # if most of the interface is known under another name, that name is used
        IFS=$'\t' read -r _ _ _ _ _ _ v _ _ common < <(awk -F'\t' -v g="$g" '$1 == g' "$tmp/ver"); iface=$g; [ "${common:-0}" -lt 40 ] || iface=$(iface_of_version "$v")
        n=$(find "$L/$iface" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' 2>/dev/null | grep -x '[0-9]*' | sort -n | tail -1); entry="$iface/$(printf '%03d' $((10#${n:-0} + 1)))"
        mkdir -p "$L/$entry"; cp "req/$r.txt" "$L/$entry/text.txt"; awk -F'\t' -v r="$r" '$1 == r { print $3 }' "$tmp/all" > "$L/$entry/plain.txt"; printf '%s\t%s\n' "$key" "$entry" >> "$tmp/keys"
      fi
    fi
    place="$L/$entry/${ME}__$r"; mkdir -p "$place"
    for old in "$L"/*/*/"${ME}__$r"; do      # the text in the RS has changed: the old place goes, unless it has an accepted test
      if [ "$old" != "$place" ] && [ -d "$old" ] && ! ls "$old"/*.yaml > /dev/null 2>&1; then rm -r -- "$old"; fi; done
    [ -f "$place/info.txt" ] || { printf 'date=%s\nproject=%s\nreq=%s\ntitle=%s\n' "$date" "$ME" "$r" "$(title_of "$r")"; sed 's/^/extra=/' "req/$r.extra" 2>/dev/null | grep -v '^extra=RS row'; } > "$place/info.txt"
    defs "$r" > "$place/related.txt"; printf '%s\t%s\n' "$g" "$entry" >> "$tmp/entries"
  done < "$tmp/cmp"
  for g in "$@"; do      # a version is a set of requirements. 90 % the same: the same version
    awk -F'\t' -v g="$g" '$1 == g { print $2 }' "$tmp/entries" | sort -u | tr '\n' ' ' | sed 's/ $//' > "$tmp/set"; [ -s "$tmp/set" ] || continue
    iface=$(cut -d/ -f1 "$tmp/set" | head -1); touch "$L/versions.tsv"
    SET="$(cat "$tmp/set")" P="$ME" G="$g" I="$(tr ' ' '\n' < "$tmp/set" | cut -d/ -f1 | sort | uniq -c | sort -rn | awk 'NR == 1 { print $2 }')" D="$date" awk -F'\t' '
      BEGIN { OFS = "\t"; n = split(ENVIRON["SET"], s, " "); for (i = 1; i <= n; i++) mine[s[i]] = 1 }
      $3 == ENVIRON["P"] && $6 == ENVIRON["G"] { was = $1; next }
      { print; if ($2 == ENVIRON["I"]) { used[$1] = 1; if (match($1, /_[0-9]+$/) && substr($1, RSTART + 1) + 0 > top) top = substr($1, RSTART + 1) + 0 }
        k = split($5, z, " "); c = 0; for (i = 1; i <= k; i++) if (z[i] in mine) c++; x = c / (k > n ? k : n); if (x > best) { best = x; name = $1 } }
      END { if (best < 0.9) { if (was != "" && !(was in used)) name = was; else name = ENVIRON["I"] "_" (top + 1) } print name, ENVIRON["I"], ENVIRON["P"], ENVIRON["D"], ENVIRON["SET"], ENVIRON["G"] }' "$L/versions.tsv" > "$tmp/v" && cat "$tmp/v" > "$L/versions.tsv"
  done
  [ -f "$L/README.txt" ] || printf 'Library of tools/library.sh (DV automation package): requirement texts and accepted tests of several projects.\nOne folder for each text: <interface>/<number>, below it one folder for each place it was seen: <project>__<Req ID>.\nCompany information, keep it inside. Written by scripts; nothing here has to be edited.\n' > "$L/README.txt"
  lib_index
}
keep_code() {  # the locked checkers of this project, for the next project that needs the same ones
  local name file _; [ -f checker_locks.csv ] || return 0
  mkdir -p "$L/code/$ME"; : > "$tmp/ck"
  while IFS=$'\t' read -r name file _; do [ "$name" != common ] && [ -f "$file" ] || continue
    mkdir -p "$L/code/$ME/$(dirname "$file")" "$L/code/$ME/checker_tests"; cp "$file" "$L/code/$ME/$file"; cp "checker_tests/${name#* }.cases" "$L/code/$ME/checker_tests/" 2>/dev/null; printf '%s\t%s\n' "$name" "$file" >> "$tmp/ck"; done < <(csv_read checker_locks.csv)
  cat "$tmp/ck" > "$L/code/$ME/checkers.tsv"
}
put_test() {  # <tc>: the accepted test case and its test go to the place of each of its requirements
  local tc=$1 d y r p; d=$(tc_find "$tc") || return 1; y="tc/$d/$tc.yaml"; [ -f "tests/generated/$tc.svh" ] || return 1
  for r in $(req_ids "$y"); do
    p=$(find "$L" -mindepth 3 -maxdepth 3 -type d -name "${ME}__$r" 2>/dev/null | while IFS= read -r p; do cmp -s "$(dirname "$p")/plain.txt" <(awk -F'\t' -v r="$r" '$1 == r { print $3 }' "$tmp/all") && echo "$p"; done | head -1)
    [ -n "$p" ] || p=$(awk -F'\t' -v r="$r" '$1 == r && $3 == "SAME" { print $4 }' <(OWN='' compare "$r")); case "$p" in "$L"/*|'') ;; *) p="$L/$p/${ME}__$r" ;; esac
    [ -d "$p" ] || continue
    cp "$y" "$p/$tc.yaml"; yaml_set "$p/$tc.yaml" library ''; cp "tests/generated/$tc.svh" "$p/$tc.svh"
    { grep -v -E '^(date|author|accepted_by)=' "$p/info.txt"; echo "date=$(now)"; echo "author=$(sed -n 's/^author=//p' "log/$tc/info.txt" 2>/dev/null)"; echo "accepted_by=$(csv_read log/accepted.csv | awk -F'\t' -v t="$tc" '$2 == t { x = $4 } END { print x }')"; } > "$tmp/info" && cat "$tmp/info" > "$p/info.txt"
    P_ENTRY=${p#"$L"/}; P_ENTRY=${P_ENTRY%/*}
  done
}

case "$cmd" in
add)      # <tc>: called by accept.sh
  tc=$1; d=$(tc_find "$tc") || exit 1; lib_lock; lib_index; plain_all > "$tmp/all"
  g=$(for r in $(req_ids "tc/$d/$tc.yaml"); do awk -F'\t' -v r="$r" '$1 == r { print $2 }' "$tmp/all"; done | sort -u | tr '\n' ' ')
  # shellcheck disable=SC2086
  store $g; P_ENTRY=''; put_test "$tc"; keep_code; lib_index
  [ -z "$P_ENTRY" ] || say 'Stored in the library: %s as %s (seen in %s project(s), accepted tests in %s place(s))' "$tc" "$P_ENTRY" "$(awk -F'\t' -v e="$P_ENTRY" '$1 == e { print $2 }' "$L/texts.tsv" | tr ' ' '\n' | sed 's/__.*//' | sort -u | wc -l)" "$(awk -F'\t' -v e="$P_ENTRY" '$1 == e { print $3 }' "$L/texts.tsv" | wc -w)"
  exit 0 ;;
forget)   # <tc>: called by reject.sh, a test that is no longer accepted is not a template
  hit=0; for f in "$L"/*/*/"${ME}__"*/"$1.yaml"; do [ -f "$f" ] || continue; [ "$hit" = 1 ] || lib_lock; hit=1; rm -f -- "$f" "${f%.yaml}.svh"; done
  [ "$hit" = 0 ] || { lib_index; say 'Taken out of the library: %s' "$1"; }; exit 0 ;;
lesson)   # <tc> <code> <text>: called by reject.sh
  case "$3" in 'requirement changed'*) exit 0 ;; esac
  d=$(tc_find "$1") || exit 0; r=$(req_ids "tc/$d/$1.yaml" | head -1); [ -f "req/$r.txt" ] || exit 0; mkdir -p "$L"; touch "$L/texts.tsv"; found "$r"; [ "$F_LEVEL" = SAME ] || F_ENTRY=-
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$F_ENTRY" "$F_GROUP" "$ME" "$r" "$(now)" "$2" "$(printf '%s' "$3" | tr '\t\r\n' '   ')" >> "$L/lessons.tsv"; exit 0 ;;
remember)
  ls req/*.txt > /dev/null 2>&1 || die 'the folder req/ is empty. First run: %s' 'tools/split_reqs.sh'
  lib_lock; lib_index; plain_all > "$tmp/all"; cut -f2 "$tmp/all" | sort -u > "$tmp/have"
  for g in "$@"; do grep -q -x -F -- "$g" "$tmp/have" || die "there is no interface '%s' in this project. The names: %s" "$g" "$(tr '\n' ' ' < "$tmp/have")"; done
  # shellcheck disable=SC2046
  [ $# -gt 0 ] || set -- $(cat "$tmp/have")
  store "$@"; n=0
  for y in tc/independent_review/*.yaml tc/done/*.yaml; do [ -f "$y" ] || continue
    g=$(awk -F'\t' -v r="$(req_ids "$y" | head -1)" '$1 == r { print $2 }' "$tmp/all"); case " $* " in *" $g "*) put_test "$(tc_name "$y")" && n=$((n + 1)) ;; esac; done
  keep_code; lib_index; old=0
  while IFS=$'\t' read -r r g _; do      # a requirement without an accepted test: what the VP says, and the old test
    case " $* " in *" $g "*) ;; *) continue ;; esac
    p=$(find "$L" -mindepth 3 -maxdepth 3 -type d -name "${ME}__$r" | head -1); [ -n "$p" ] && ! ls "$p"/*.yaml > /dev/null 2>&1 || continue
    vp_there && [ -n "$(vp_of "$r")" ] && { vp_of "$r" | head -2 | while IFS= read -r t; do show_vp "$t" "$r"; done > "$p/old_vp.txt"; old=$((old + 1)); }
    # shellcheck disable=SC2086
    [ -z "$OLD_TESTS" ] || { { echo "$r"; vp_of "$r" | while IFS= read -r t; do printf '%s\n%s\n' "$t" "$(printf '%s' "$t" | tr ' ' '_')"; done; } | grep . > "$tmp/names"
      grep -rlF -f "$tmp/names" $OLD_TESTS 2>/dev/null | head -2 | while IFS= read -r f; do [ "$(wc -c < "$f")" -gt 200000 ] || cp "$f" "$p/old_$(basename "$f")"; done; }
  done < "$tmp/all"
  say 'Remembered: %s requirement(s), %s accepted test(s), VP text or old test for %s more' "$(wc -l < "$tmp/entries")" "$n" "$old"
  rmdir "$L/.lock"; LOCKED=''; tools/library.sh; exit 0 ;;
*) sed -n '2,11p' "$0" | sed 's/^# //'; exit 1 ;;
esac
