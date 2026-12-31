# common.sh: functions used by all scripts. Not run on its own.
# shellcheck shell=bash disable=SC2034,SC2059
# Needs bash 4.2+, awk, grep, sed, coreutils. No Python.
export LC_ALL=C
umask 002

# The terminal can have variables with the same names as ours (PROJECT, ROOT...). The commands of the project get all of them as they were when the
# first of our scripts started, see vm_run: /proc keeps them. DV_TOP is the number of that process and the time it started
started() { local s; IFS= read -r s 2>/dev/null < "/proc/$1/stat" || return 1; s=${s##*) }; set -- $s; printf '%s' "${20}"; }
[ -n "${DV_TOP:-}" ] && [ "$(started "${DV_TOP% *}")" = "${DV_TOP#* }" ] || DV_TOP="$$ $(started $$)"
export DV_TOP

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd) || exit 2
cd "$ROOT" || exit 2
# shellcheck source=/dev/null
. ./settings.sh; settings_read=$?; UI_LANG=${UI_LANG:-tr}; LICENSE_QUEUE=${LICENSE_QUEUE:-licenses are currently in use|request has been queued}

STATES='draft waiting_checker approved review fail not_compiled missing forbidden independent_review done'
LIST='tests/generated_list.svh'

# ----------------------------------------------------------- Screen text ----
# Everything written to a file is English. Screen messages are English here; if UI_LANG is tr, their translation comes
# from tr/messages.tsv. Output that does not go to a terminal (a file, a pipe, the model) is always English.
declare -A TR
if [ "$UI_LANG" = tr ] && [ -f tr/messages.tsv ]; then
  while IFS=$'\t' read -r en_text tr_text; do [ -n "$tr_text" ] && TR["$en_text"]=$tr_text; done < tr/messages.tsv
fi
SCREEN_OUT=${FORCE_UI:-0}; [ -t 1 ] && SCREEN_OUT=1       # FORCE_UI=1: treat the output as a screen
SCREEN_ERR=${FORCE_UI:-0}; [ -t 2 ] && SCREEN_ERR=1

local_text() { printf '%s' "${TR["$1"]:-$1}"; }                                    # <format>: translation, if there is one
say() { local f=$1; shift; [ "$SCREEN_OUT" = 1 ] && f=$(local_text "$f"); printf -- "$f\n" "$@"; }
die() {
  local f=$1 p='ERROR'; shift
  [ "$SCREEN_ERR" = 1 ] && { f=$(local_text "$f"); p=$(local_text "$p"); }
  printf -- "$p: $f\n" "$@" >&2; exit 1
}
[ "$settings_read" = 0 ] || { die 'settings.sh cannot be read, a quote is missing in it (the line is above). To answer the questions again: %s' "bash ~/dv_automation/tools/setup.sh $ROOT"; }
now()    { date '+%Y-%m-%d %H:%M:%S'; }
by_person() {  # in front of everything that is recorded as the decision of a person. OpenCode sets this variable in the shell of a model
  [ -z "${OPENCODE_SESSION_ID:-}" ] || die 'a person decides this, not a model. Run it in your own terminal'
}
person() { printf '%s' "${PERSON:-${USER:-$(id -un)}}"; }
project_name() { printf '%s' "${PROJECT:-$(basename "$ROOT")}" | tr -c 'A-Za-z0-9_.-' '_' | tr -s '_'; }      # name of this project in the library

# ---------------------------------------------------------------- YAML -------
# Reads only the flat format of our test cases: top-level field, value / block (|, >) / list.
yaml_get() {  # <file> <field>
  FIELD="$2" awk '
    { sub(/\r$/, "") }
    /^#/ { next }
    /^[A-Za-z_][A-Za-z0-9_]*:/ {
      if (inside) exit
      k = $0; sub(/:.*/, "", k)
      if (k == ENVIRON["FIELD"]) {
        inside = 1
        v = $0; sub(/^[^:]*:[ \t]*/, "", v); sub(/[ \t]+$/, "", v)
        if (v ~ /^[|>][-+0-9]*$/) block = 1
        else if (v !~ /^#/ && v != "") s = v
      }
      next
    }
    inside {
      if (ind == "" && $0 ~ /[^ \t]/) { match($0, /^[ \t]*/); ind = RLENGTH }
      l = $0
      if (ind > 0) { match(l, /^[ \t]*/); l = substr(l, (RLENGTH < ind ? RLENGTH : ind) + 1) }
      s = (s == "" ? l : s "\n" l)
    }
    END {
      sub(/[ \t\n]+$/, "", s)
      n = length(s); a = substr(s, 1, 1); z = substr(s, n, 1)
      if (!block && n > 1 && a == z && a == "\047") { s = substr(s, 2, n - 2); gsub(/\047\047/, "\047", s) }
      else if (!block && n > 1 && a == z && a == "\"") { s = substr(s, 2, n - 2); gsub(/\\"/, "\"", s) }
      if (s != "") print s
    }' "$1"
}

# Values that count as empty: "", none, no, null, ~, [], -
yaml_filled() {  # <file> <field>
  local v
  v=$(yaml_get "$1" "$2" | tr -d ' \t\n."'"'" | tr 'A-Z' 'a-z')
  case "$v" in ''|none|no|null|'~'|'[]'|-|-none) return 1 ;; esac
  return 0
}

yaml_set() {  # <file> <field> <value>: replaces the whole value of the field with one line
  local tmp value
  value=$(printf '%s' "$3" | tr '\r\n\t' '   ' | sed "s/'/''/g")
  tmp=$(mktemp "$1.XXXXXX") || return 1
  FIELD="$2" VALUE="'$value'" awk '
    /^[A-Za-z_][A-Za-z0-9_]*:/ {
      k = $0; sub(/:.*/, "", k); skip = 0
      if (k == ENVIRON["FIELD"]) { print k ": " ENVIRON["VALUE"]; skip = 1; done = 1; next }
    }
    !skip { print }
    END { if (!done) print ENVIRON["FIELD"] ": " ENVIRON["VALUE"] }' "$1" > "$tmp" &&
  cat "$tmp" > "$1"
  rm -f "$tmp"
}

yaml_set_block() {  # <file> <field> <text file>: writes the text word for word as a block
  local tmp; tmp=$(mktemp "$1.XXXXXX") || return 1
  FIELD="$2" TEXT="$3" awk '
    function put(   s) { print ENVIRON["FIELD"] ": |"; while ((getline s < ENVIRON["TEXT"]) > 0) { sub(/\r$/, "", s); print "  " s } }
    /^[A-Za-z_][A-Za-z0-9_]*:/ { k = $0; sub(/:.*/, "", k); skip = 0; if (k == ENVIRON["FIELD"]) { put(); skip = 1; done = 1; next } }
    !skip { print }
    END { if (!done) put() }' "$1" > "$tmp" && cat "$tmp" > "$1"
  rm -f "$tmp"
}
FIELDS='req req_text vp_test stimulus expected checker example technique library open_questions approved_by approval_date reject_note'
one_line() { tr -s ' \t\r\n' ' ' | sed -e 's/^ //' -e 's/ $//'; }

# ---------------------------------------------------------- Test case --------
tc_name() { local a=${1##*/}; printf '%s' "${a%.yaml}"; }

tc_find() {  # <tc> -> the state folder it is in
  local d at='' n=0 f
  for d in $STATES; do
    if [ -f "tc/$d/$1.yaml" ]; then at=$d; n=$((n + 1)); fi
  done
  [ "$n" -eq 1 ] && { printf '%s' "$at"; return 0; }
  f='%s is not in any tc folder'; [ "$n" -gt 1 ] && f='%s is in more than one tc folder, delete the extra one'
  [ "$SCREEN_ERR" = 1 ] && f=$(local_text "$f")
  printf "$f\n" "$1" >&2
  return 1
}

tc_move() {  # <tc> <target state>
  local d; d=$(tc_find "$1") || return 1
  [ "$d" = "$2" ] || mv "tc/$d/$1.yaml" "tc/$2/$1.yaml"
}

# A technique is a way of doing things that comes back, see tools/technique.sh
TECHNIQUES="${LIBRARY:+$LIBRARY/}techniques"
technique_names() { tr -d '\r' | tr ',;\n\t' '    ' | tr -s ' ' '\n' | grep . | grep -v -x -i -E 'none|-' | sed -e 's|.*/||' -e 's/\.md$//' -e 's/^technique-//' | sort -u; }      # one per line
tc_techniques() { yaml_get "$1" technique | technique_names; }      # <yaml>: the techniques it names
technique_file() {  # <name> -> the file it is in: where it is stored, or the copy of this project if the library cannot be reached
  local f; for f in "$TECHNIQUES/$1.md" ".opencode/skills/technique-$1/SKILL.md"; do [ -n "$1" ] && [ -f "$f" ] && { printf '%s' "$f"; return 0; }; done; return 1
}

req_ids() { yaml_get "$1" req | grep -oE "$REQ_PATTERN" | sort -u; }

# ---------------------------------------------------------------- CSV --------
csv_add() {  # <file> <header> <field...>
  local file=$1 header=$2 line='' a; shift 2
  if [ ! -s "$file" ]; then printf '\357\273\277%s\n' "${header//;/$CSV_SEP}" > "$file"; fi
  for a in "$@"; do
    a=$(printf '%s' "$a" | tr '\r\n\t"' "   '")
    case "$a" in [=@+-]?*) case "${a#?}" in *[!0-9.,]*) a=" $a" ;; esac ;; esac      # Excel would take it for a formula
    line="$line$CSV_SEP\"$a\""
  done
  printf '%s\n' "${line#"$CSV_SEP"}" >> "$file"
}
# Windows-1254 (files of a Turkish Windows) differs from Windows-1252 in 6 letters. Rocky and RHEL have the table for 1254 in an extra package
# (glibc-gconv-extra), the one for 1252 is always there
from_1254() {  # <file> [-c: leave out what is not a character]
  ( set -o pipefail; iconv ${2:+"$2"} -f CP1252 -t UTF-8 "$1" | sed -e 's/\xc3\x90/\xc4\x9e/g; s/\xc3\x9d/\xc4\xb0/g; s/\xc3\x9e/\xc5\x9e/g' -e 's/\xc3\xb0/\xc4\x9f/g; s/\xc3\xbd/\xc4\xb1/g; s/\xc3\xbe/\xc5\x9f/g' )
}
# A list exported from Excel or DOORS: encoding, separator (; , or tab), quotes and line breaks inside cells are handled here.
csv_table() {  # <file.csv> <target>: one line per row, cells separated by tabs, a line break inside a cell becomes \036
  local enc=UTF-8 sep
  case "$(head -c 2 "$1" | od -An -tx1 | tr -d ' \n')" in
    504b) die '%s is an Excel file. Save the sheet as "CSV UTF-8" first' "$1" ;;
    fffe|feff) enc=UTF-16 ;;                                                     # "Unicode text" of Excel
    *) iconv -f UTF-8 -t UTF-8 "$1" > /dev/null 2>&1 || { enc=CP1254             # the plain "CSV" of Excel on a Turkish Windows
         say 'Note: %s is not UTF-8, it was read as Windows-1254. Check the special characters.' "$1"; } ;;
  esac
  if [ "$enc" = CP1254 ]; then from_1254 "$1"; else iconv -f "$enc" -t UTF-8 "$1"; fi > "$2.raw" || die "the character encoding is not clear, save it as 'CSV UTF-8' in Excel"
  sed '1s/^\xef\xbb\xbf//' "$2.raw" > "$2.utf8"; rm -f "$2.raw"
  # The separator is the character that is there equally often in most rows
  sep=$(awk 'BEGIN { split("; , \t", c, " "); c[3] = "\t" }
    { n = length($0); for (i = 1; i <= n; i++) { x = substr($0, i, 1); if (x == "\"") q = !q; else if (!q) for (k = 1; k <= 3; k++) if (x == c[k]) m[k]++ } }
    !q { for (k = 1; k <= 3; k++) { if (m[k] > 0 && ++f[k, m[k]] > top[k]) top[k] = f[k, m[k]]; m[k] = 0 } if (++rows == 60) exit }
    END { best = 1; for (k = 2; k <= 3; k++) if (top[k] > top[best]) best = k; print best }' "$2.utf8")
  SEP="$sep" awk 'BEGIN { split("; ,", c, " "); sep = (ENVIRON["SEP"] == 3 ? "\t" : c[ENVIRON["SEP"]]) }
    # Characters that Word and Excel put in and nobody sees: no-break space and hyphen, zero-width space, soft hyphen
    function cell() { gsub(/\302\240|\t/, " ", s); gsub(/\342\200\221/, "-", s); gsub(/\342\200\213|\357\273\277|\302\255/, "", s); gsub(/^[ \036]+|[ \036]+$/, "", s); row = row (nc++ ? "\t" : "") s; s = "" }
    { gsub(/\r/, ""); n = length($0)
      for (i = 1; i <= n; i++) {
        x = substr($0, i, 1)
        if (q) { if (x != "\"") s = s x; else if (substr($0, i + 1, 1) == "\"") { s = s x; i++ } else q = 0 }
        else if (x == "\"") q = 1
        else if (x == sep) cell()
        else s = s x
      }
      if (q) s = s "\036"; else { cell(); print row; row = ""; nc = 0 } }
    END { if (q) { cell(); print row } }' "$2.utf8" > "$2"
  rm -f "$2.utf8"
}
AWK_TEXT='  function flat(x) { gsub(/[ \035\036]+/, " ", x); return x }
  function cut(x, n) { if (length(x) <= n) return x; x = substr(x, 1, n); sub(/[\300-\377][\200-\277]*$/, "", x); return x "..." }
  function rows(kind, list, row) { return kind " row " row (ENVIRON["SEVERAL"] + 0 > 1 ? " of " list : "") }      # "RS row 14", "RS row 14 of uart.csv"
'
csv_preview() {  # <table>: the first rows and at most 3 rows of each kind (the same cells filled), with the numbers of the columns
  awk -F'\t' "$AWK_TEXT"'
    { kind = ""; for (i = 1; i <= NF; i++) if ($i != "") { filled[i]++; kind = kind " " i; if (i > last) last = i } else kind = kind " -"
      if (kind ~ /[0-9]/) used++
      if (shown < 16 && kind ~ /[0-9]/ && (NR <= 4 || seen[kind]++ < 3)) { shown++; printf "row %d:", NR; for (i = 1; i <= NF; i++) if ($i != "") printf "  [%d] %s", i, cut(flat($i), 90); print "" } }
    END { printf "rows: %d, filled cells per column:", used; for (i = 1; i <= last; i++) printf " [%d] %d", i, filled[i]; print "" }' "$1"
}
csv_header() {  # <table> <column> <column>: "<header row> <number> <number>". A column is given by its name or its number
  A="$2" B="$3" PATTERN="$REQ_PATTERN" awk -F'\t' "$AWK_TEXT"'
    function find(x,   i) { if (x ~ /^[0-9]+$/) return x + 0; for (i = 1; i <= NF; i++) if (tolower(flat($i)) == tolower(flat(x))) return i; return 0 }
    function data(x) { return !named && x ~ ENVIRON["PATTERN"] && x ~ /[0-9]/ }
    BEGIN { named = (ENVIRON["A"] ENVIRON["B"] !~ /^[0-9]+$/) }
    NR > 30 { exit }
    { a = find(ENVIRON["A"]); b = find(ENVIRON["B"])
      if (a && b && $a != "" && $b != "") { print (data($a) || data($b) ? NR - 1 : NR), a, b; exit } }' "$1"
}
list_name() { basename "$1" | tr -c 'A-Za-z0-9_.\n-' '_'; }      # <file>: name of a list in the tables below req/ and vp/
csv_replaced() {  # <table> <new rows> <list>: lists in the table that the new one replaces: the same name, or more than half of its names in column 3
  awk -F'\t' -v l="$3" 'FNR == 1 { part++ } part == 1 { new[$3] = 1; next }
    $3 != "-" && !(($1, $3) in s) { s[$1, $3] = 1; n[$1]++; if ($3 in new) k[$1]++ } END { for (a in n) if (a == l || 2 * k[a] > n[a]) print a }' "$2" "$1"
}
csv_write() {  # <file> <header>: rows with tabs from stdin, the same format as csv_add. \036 becomes a line break inside the cell
  { printf '\357\273\277%s\n' "${2//;/$CSV_SEP}"
    tr '\r"' " '" | S="$CSV_SEP" awk -F'\t' '{ l = ""
      for (i = 1; i <= NF; i++) { if ($i ~ /^[=@+-]./ && $i !~ /^.[0-9.,]+$/) $i = " " $i; gsub(/\036/, "\n", $i); l = l (i > 1 ? ENVIRON["S"] : "") "\"" $i "\"" }
      print l }'; } > "$1"
}

csv_read() { [ -f "$1" ] && sed -e 1d -e 's/\r$//' -e 's/^"//' -e 's/"$//' -e "s/\"$CSV_SEP\"/"$'\t'"/g" "$1"; }  # tab-separated fields

# --------------------------------------------------------- RS and VP ---------
# RS: requirement specification, the source. VP: verification procedure, says which test covers which requirement; it can be wrong.
# req/rows.tsv: list, row, requirement ID or "-", text. Every row of the RS, also headings and interface definitions
# vp/rows.tsv:  list, row, test, requirement IDs or "-", text. vp/map.tsv: test, requirement ID. vp/tests.tsv: test, its file below vp/
no_test() { [ -n "$NO_TEST" ] && grep -q -E -- "$NO_TEST" "req/$1.extra" 2>/dev/null; }      # <req id>: verified by analysis or inspection, not by a test
rs_lists() { cut -f1 req/rows.tsv 2>/dev/null | sort -u | wc -l; }
rs_related() {  # <req id>: rows of the RS that belong to it: headings and definitions next to it, and rows that use the same names
  [ -s req/rows.tsv ] || return 0
  R="$1" SEVERAL="$(rs_lists)" PATTERN="$REQ_PATTERN" awk -F'\t' "$AWK_TEXT"'
    function heading(x) { return x ~ /^[0-9]+(\.[0-9]+)*[.)]?[ ]+[A-Z]/ && x !~ /[=;:]/ && split(x, tmp2, " ") <= 9 }
    function has(x, w,   p, a, b) { while ((p = index(x, w))) { a = (p == 1 ? "" : substr(x, p - 1, 1)); b = substr(x, p + length(w), 1)
        if (a !~ /[A-Za-z0-9_]/ && b !~ /[A-Za-z0-9_]/) return 1; x = substr(x, p + length(w)) } return 0 }
    { n++; list[n] = $1; row[n] = $2; id[n] = $3; text[n] = $4; at[$3] = n; if ($3 == ENVIRON["R"]) me = n }
    END { if (!me) exit
      for (i = me - 1; i > 0 && i >= me - 3 && id[i] == "-" && list[i] == list[me]; i--) { take[i] = 9; if (heading(text[i])) break }
      for (i = me + 1; i <= n && i <= me + 3 && id[i] == "-" && list[i] == list[me] && !heading(text[i]); i++) take[i] = 9
      for (i = me - 1; i > 0 && list[i] == list[me]; i--) if (id[i] == "-" && heading(text[i])) { take[i] = 9; break }                # title of the section
      for (i = 1; i <= n; i++) if (id[i] == "-" && match(text[i], /^[A-Za-z_][A-Za-z0-9_]+/)) {       # a row that defines a name of the text: "irq: output ..."
        w = substr(text[i], 1, RLENGTH); if (length(w) > 2 && tolower(w) !~ /^(the|this|that|these|all|and|for|when|where|with|each|any|note|notes|see|shall|not|general|table|figure|section)$/ &&
            (w ~ /[a-z]/ ? has(tolower(text[me]), tolower(w)) : has(text[me], w))) take[i] += 5 }
      s = text[me]                                                       # other requirements that the text names
      while (match(s, ENVIRON["PATTERN"])) { w = substr(s, RSTART, RLENGTH); s = substr(s, 1, RSTART - 1) " " substr(s, RSTART + RLENGTH); if (w in at && at[w] != me) take[at[w]] = 8 }
      # Names: STATUS, UART_TX, msgLen, Table 5. The fewer rows have the name, the more it says
      while (match(s, /(Table|Figure|Section|Message|Tablo)[ ]+[0-9][0-9.]*|[A-Za-z0-9_]+/)) {
        w = substr(s, RSTART, RLENGTH); s = substr(s, RSTART + RLENGTH); sub(/\.$/, "", w)
        if (w in seen || length(w) < 3 || w ~ /^[0-9]+$/ || w ~ /^(SHALL|MUST|NOT|AND|WHEN|THE)$/) continue
        if (!(w ~ /^[A-Z][A-Z0-9_]+$/ || w ~ /_/ || w ~ /[a-z][A-Z]/ || w ~ / / || w ~ /^0x[0-9A-Fa-f]+$/)) continue
        seen[w] = 1; hits = 0
        for (i = 1; i <= n; i++) if (i != me && has(text[i], w)) tmp[++hits] = i
        if (hits <= 12) for (k = 1; k <= hits; k++) take[tmp[k]] += 1 / hits
      }
      for (left = 10; left > 0; left--) {
        best = 0; for (i in take) if (!(i in out) && (!best || take[i] > take[best] || (take[i] == take[best] && i + 0 < best + 0))) best = i
        if (!best) break
        out[best] = 1
      }
      for (i = 1; i <= n; i++) if (i in out) print rows("RS", list[i], row[i]) (id[i] == "-" ? "" : " (" id[i] ")") ": " cut(text[i], 500)
    }' req/rows.tsv
}
# A test case may use a value from another row of the RS (register table, message format). It names the row, "RS row 14", and a script
# copies the text of the row into req_text as "[RS row 14] text". The text is what counts: if rows are added to the RS later, it is still found
rs_named() {  # <yaml>: one line per row, "RS rows 9 and 11" becomes two
  { yaml_get "$1" stimulus; yaml_get "$1" expected; } | grep -oE 'RS (row [0-9]+|rows [0-9]+((, | and |, and | & )[0-9]+)*)( of [A-Za-z0-9_.-]*[A-Za-z0-9_-])?' |
  awk '{ of = ""; if (match($0, / of .*/)) { of = substr($0, RSTART); $0 = substr($0, 1, RSTART - 1) }
    while (match($0, /[0-9]+/)) { print "RS row " substr($0, RSTART, RLENGTH) of; $0 = substr($0, RSTART + RLENGTH) } }' | sort -u -t' ' -k3,3n -k5,5
}
rs_quoted() {  # <yaml> <new|stale|missing>: lines for req_text, quoted lines whose text is no longer in the RS, named rows without a quote
  { yaml_get "$1" req_text | sed -n 's/^\[\(RS row [^]]*\)\] /Q\t\1\t/p'; rs_named "$1" | sed 's/^/N\t/'; } |
  MODE="$2" T=req/rows.tsv awk -F'\t' '
    BEGIN { while ((getline l < ENVIRON["T"]) > 0) { split(l, a, "\t"); there[a[4]] = 1; at["RS row " a[2] " of " a[1]] = a[4]; if (!(("RS row " a[2]) in at)) at["RS row " a[2]] = a[4] } }
    $1 == "Q" { if (!($3 in there)) { if (ENVIRON["MODE"] == "stale") print $2 } else quote[$2] = $3; have[$2] = 1; next }
    ENVIRON["MODE"] == "missing" { if (!($2 in have)) print $2 }
    ENVIRON["MODE"] == "new" { if ($2 in quote) print "[" $2 "] " quote[$2]; else if ($2 in at) print "[" $2 "] " at[$2] }'
}
rs_row() { T="$1" awk -F'\t' '("RS row " $2) == ENVIRON["T"] || ("RS row " $2 " of " $1) == ENVIRON["T"] { f = 1; exit } END { exit !f }' req/rows.tsv 2>/dev/null; }      # <RS row N>: is it there
for_model() {  # call it before texts of the RS, the VP or a test case are printed: if they go to a model and not to a terminal, the model must be inside
  if [ -t 1 ] || [ "${FORCE_UI:-0}" = 1 ] || model_closed; then return; fi
  printf 'STOP: %s\nDo nothing else, only tell the user this reason.\n' "$L_REASON"; exit 1
}
lib_short() {  # <yaml>: the library field without words of the requirement, for code and records
  local f; f=$(yaml_get "$1" library | one_line)
  case "$f" in ''|NEW*) printf '%s' "$f" ;; *' same text, other definitions'*) printf '%s, same text, other definitions around it' "${f%% *}" ;; *' same text'*) printf '%s, same text' "${f%% *}" ;; *' other values:'*) printf '%s, same text with other values' "${f%% *}" ;;
    *) printf '%s, similar (%s %%)' "${f%% *}" "$(printf '%s' "$f" | sed -n 's/^[^ ]* similar \([0-9]*\) .*/\1/p')" ;; esac
}
lib_leftover() {  # <yaml> [<file>]: values of the library template that are not in this requirement, but still in the test case or the file
  local f; f=$(yaml_get "$1" library | one_line); case "$f" in *' other values: '*|*' similar '*) ;; *) return 0 ;; esac
  { yaml_get "$1" req_text; [ -z "${2:-}" ] || { yaml_get "$1" stimulus; yaml_get "$1" expected; }; } > "${TMPDIR:-/tmp}/lib_have.$$"
  { if [ -n "${2:-}" ]; then strip_comments "$2" all; else yaml_get "$1" stimulus; yaml_get "$1" expected; fi; } | F="$f" HAVE="${TMPDIR:-/tmp}/lib_have.$$" awk '
    function numbers(x, A) { while (match(x, /0[xX][0-9A-Fa-f_]+|[0-9]+([.,][0-9]+)?/)) { A[tolower(substr(x, RSTART, RLENGTH))] = 1; x = substr(x, RSTART + RLENGTH) } }
    BEGIN { f = ENVIRON["F"]; sub(/ \| .*/, "", f); sub(/^[^:]*: /, "", f); n = split(f, d, "; "); for (i = 1; i <= n; i++) if (split(d[i], p, " -> ") == 2) { numbers(p[1], old); numbers(p[2], now) }
      while ((getline l < ENVIRON["HAVE"]) > 0) numbers(l, now); for (x in old) if (x in now || x + 0 <= 1) delete old[x] }
    { split("", h); numbers($0, h); for (x in h) if (x in old) hit[x] = 1 } END { for (x in hit) print x }' | sort -n | tr '\n' ' ' | sed 's/ $//'
  rm -f "${TMPDIR:-/tmp}/lib_have.$$"
}
vp_there() { [ -s vp/tests.tsv ]; }
vp_tests() { cut -f1 vp/tests.tsv 2>/dev/null; }
vp_file()  { N="$1" awk -F'\t' '$1 == ENVIRON["N"] || $2 == ENVIRON["N"] || $2 == ENVIRON["N"] ".txt" { print "vp/" $2; exit }' vp/tests.tsv 2>/dev/null; }   # <VP test>
vp_of()    { R="$1" awk -F'\t' '$2 == ENVIRON["R"] { print $1 }' vp/map.tsv 2>/dev/null; }      # <req id>: VP tests it is under
vp_reqs()  { T="$1" awk -F'\t' '$1 == ENVIRON["T"] { print $2 }' vp/map.tsv 2>/dev/null; }      # <VP test>: its requirements
show_vp() {  # <VP test> [<req id>]: text of the test. If it is long, only the rows of the requirement and the 2 rows after each
  local f; f=$(vp_file "$1")
  if [ -z "${2:-}" ] || [ "$(wc -c < "$f")" -le 12000 ]; then head -c 30000 "$f"; return; fi
  R="$2" F="$f" awk 'function put() { if (block != "" && (n < 3 || left > 0)) printf "%s", block; left--; block = "" }
    /^--- VP row / { put(); n++ } { block = block $0 "\n"; if (n && index($0, ENVIRON["R"])) left = 3 }
    END { put(); print "(shortened, the whole text is in " ENVIRON["F"] ")" }' "$f" | head -c 20000
}
vp_state() {  # <yaml>: how the test case and the VP fit together: NONE (no VP or no field), NEW, UNKNOWN, OK, or MISSING <requirements the VP does not list there>
  local t r gap=''; t=$(yaml_get "$1" vp_test | one_line)
  if ! vp_there || [ -z "$t" ]; then echo NONE; return; fi
  case "$t" in 'NEW '*) echo NEW; return ;; esac
  vp_tests | grep -q -x -F -- "$t" || { echo UNKNOWN; return; }
  for r in $(req_ids "$1"); do vp_reqs "$t" | grep -q -x -F -- "$r" || gap="$gap $r"; done
  if [ -n "$gap" ]; then echo "MISSING$gap"; else echo OK; fi
}

# ----------------------------------------------------------- Commands --------
# A project often gets its variables from the command that fetches it, so another terminal or the server of OpenChamber does not have them. After a trial
# that compiled they are kept in .dv_env, and what is missing later comes from there. Passwords and what belongs to the session are not kept
team_env() {  # fills E with the variables of the terminal, and EXTRA with the names of those that came from .dv_env
  local x n p i; local -A at=(); E=(); EXTRA=''
  while IFS= read -r -d '' x; do n=${x%%=*}; at["$n"]=${#E[@]}; E+=("$x"); done 2>/dev/null < "/proc/${DV_TOP% *}/environ"
  [ -r .dv_env ] && [ "${#E[@]}" -gt 0 ] || return 0
  while IFS= read -r -d '' x; do n=${x%%=*}; i=${at["$n"]:-}
    if [ -z "$i" ]; then E+=("$x"); EXTRA="$EXTRA $n"
    else case "$n" in PATH|LD_LIBRARY_PATH) while IFS= read -r -d : p; do case ":${E[i]#*=}:" in *":$p:"*) ;; *) E[i]="${E[i]}:$p" ;; esac; done <<< "${x#*=}:" ;; esac; fi
  done < .dv_env
}
keep_env() {
  local x; team_env
  (umask 077; for x in "${E[@]}"; do case "${x%%=*}" in *PASSWORD*|*PASSWD*|*SECRET*|*TOKEN*|*API_KEY*|*APIKEY*) ;;
    _|PWD|OLDPWD|SHLVL|DISPLAY|XAUTHORITY|TERM*|TMUX*|STY|WINDOWID|COLUMNS|LINES|SSH_*|DBUS_*|XDG_*|GNOME_*|KDE_*|VTE_*|SESSION_*|OPENCODE*|OPENCHAMBER*|AGENT|LC_*|LANG*|DV_TOP) ;; *) printf '%s\0' "$x" ;; esac; done > .dv_env); chmod 600 .dv_env
}
NO_WINDOW="(couldn.t|could not|can.?t|cannot|unable to|failed to) (connect to|open) (the )?(x )?(display|server)|no display name|DISPLAY (variable|environment)"
dry_make() {  # what make says about the compile without starting anything: variables nobody sets, files that are not there, the commands
  vm_run 120 "$(printf '%s' "$COMPILE_CMD" | sed -E 's/(^|[ ;&])make /\1make -n --warn-undefined-variables /')" 2>&1
}
nobody_sets() { sed -n "s/.*undefined variable .\([A-Za-z_][A-Za-z_0-9]*\)'.*/\1/p" | R=" $RUN_CMD" awk '!seen[$0]++ && !index(ENVIRON["R"], " " $0 "=")'; }      # stdin: dry_make. Without the variables of a test
missing_here() {  # after a compile that failed before the first file: prints what the terminal lacks, "commands <names>" and "variables <names>"
  local c v
  ! grep -a -q -i -E "$NO_WINDOW" log/last_compile.log 2>/dev/null || { echo "window -"; return; }
  c=$(sed -n -E -e 's/.*[: ]([A-Za-z_0-9.+-]+): [Cc]ommand not found.*/\1/p' -e 's/^([A-Za-z_0-9.+-]+): [Cc]ommand not found.*/\1/p' -e 's/^make(\[[0-9]+\])?: ([A-Za-z_0-9.+-]+): No such file or directory$/\2/p' log/last_compile.log 2>/dev/null | sort -u | paste -sd' ' -)
  [ -z "$c" ] || echo "commands $c"
  grep -a -q -E '^#?[[:space:]]*\*\* Error' log/last_compile.log 2>/dev/null && return      # the compiler was reached
  v=$(dry_make | nobody_sets | head -8 | paste -sd' ' -); [ -z "$v" ] || echo "variables $v"
}
vm_stop() {  # <process> <traps of the script> <signal>: stops the running command, then the script does what it does for this signal
  kill -TERM "$1" 2>/dev/null; wait "$1" 2>/dev/null; trap - INT TERM HUP
  [ "$BASHPID" = "$$" ] || exit 130
  eval "$2"; kill -s "$3" "$$"
}
vm_run() {  # <seconds> <command>: runs make commands here, or in the VM over SSH
  if [ -n "$VM_SSH" ]; then
    ssh -o BatchMode=yes "$VM_SSH" "cd $(printf %q "$VM_DIR") && timeout -k 30 $1 bash -c $(printf %q "$2")" < /dev/null
  else
    local E EXTRA e=() pid rc old; team_env; [ "${#E[@]}" = 0 ] || e=(env -i "${E[@]}" LC_ALL=C)
    # Without DISPLAY: a command that wants to open the window of the simulator fails, it would wait for somebody to close it.
    # 9>&-: the lock of nightly.sh must not stay open in a child process. In the background: Ctrl+C has to stop the command and not only this script
    timeout -k 10 "$1" ${e[@]+"${e[@]}"} env -u DISPLAY -u WAYLAND_DISPLAY bash -c "$2" < /dev/null 9>&- & pid=$!
    old=$(trap -p INT TERM HUP)
    trap 'vm_stop "$pid" "$old" INT' INT; trap 'vm_stop "$pid" "$old" TERM' TERM; trap 'vm_stop "$pid" "$old" HUP' HUP
    wait "$pid"; rc=$?; trap - INT TERM HUP; [ "$BASHPID" != "$$" ] || eval "$old"; return "$rc"
  fi
}

svn_rev() {  # <folders>: e.g. "1234", or "1234M" (M: there are uncommitted changes)
  local d s out=''
  for d in $1; do
    s=$(svnversion -n "$d" 2>/dev/null) || s='unknown'
    case "$s" in Unversioned*|'') s='not-in-svn' ;; esac
    out="$out $d:$s"
  done
  printf '%s' "${out# }"
}

vsim_version() { vm_run 60 'vsim -version' 2>/dev/null | head -1 | tr -d '\r' || true; }
skill_version() {  # version number and a short digest of the content
  local f=.opencode/skills/uvm-test/SKILL.md
  [ -f "$f" ] || { printf 'none'; return; }
  printf '%s-%s' "$(sed -n 's/^[ \t]*version:[ \t]*"\{0,1\}\([^" ]*\).*/\1/p' "$f" | head -1)" "$(sha256sum "$f" | cut -c1-8)"
}
sha() { sha256sum "$1" | cut -d' ' -f1; }

# Tests to compile. Rewritten every time, so that one broken test cannot break the others.
write_list() {  # <tc...>
  local t
  { printf '// Written by a script, do not edit.\n'
    for t in "$@"; do printf '`include "generated/%s.svh"\n' "$t"; done; } > "$LIST"
}
good_tests() {  # tests that have passed
  local d f
  for d in review independent_review 'done'; do
    for f in "tc/$d"/*.yaml; do
      [ -f "$f" ] || continue
      f=$(tc_name "$f"); [ -f "tests/generated/$f.svh" ] && printf '%s\n' "$f"
    done
  done
}

# ----------------------------------------------------------- Reading logs ----
# Rule: no evidence means FAIL. The result is written to the L_* variables.
# L_REASON is English (for files), L_REASON_UI is the same sentence for the screen.
why() { local f=$1; shift; printf -v L_REASON -- "$f" "$@"; printf -v L_REASON_UI -- "$(local_text "$f")" "$@"; }

read_log() {  # <log> <tc> <req ids> <source>: source is the name of the approved checker in the log ("test" or the checker)
  local r gap
  L_RESULT=FAIL; L_REASON=''; L_REASON_UI=''; L_FIRST=''; L_CHECKS=-1; L_ERR=-1; L_FATAL=-1; L_WARN=-1
  if ! grep -a -q -v '^## ' "$1"; then why 'the log is empty'; return; fi
  read -r L_SUMMARY L_ERR L_FATAL L_WARN L_CHECKS L_TOOL L_TEST < <(awk '
    function last_number(s) { sub(/[ \t]+$/, "", s); sub(/.*[^0-9]/, "", s); return s + 0 }
    BEGIN { e = f = w = k = -1; t = "none" }
    { sub(/\r$/, ""); s = $0; sub(/^#[ \t]*/, "", s) }                 # Questa puts "# " at the start of a line
    s ~ /^--- UVM Report Summary ---/            { summary = 1; next }
    s ~ /^UVM_ERROR[ \t]*:[ \t]*[0-9]+[ \t]*$/   { e = last_number(s); next }
    s ~ /^UVM_FATAL[ \t]*:[ \t]*[0-9]+[ \t]*$/   { f = last_number(s); next }
    s ~ /^UVM_WARNING[ \t]*:[ \t]*[0-9]+[ \t]*$/ { w = last_number(s); next }
    s ~ /\[DV_COUNT\] CHECKS_TOTAL=[0-9]+/       { x = s; sub(/.*CHECKS_TOTAL=/, "", x); k = x + 0; next }
    s ~ /\[RNTST\] Running test /                { x = s; sub(/.*Running test /, "", x); sub(/[^A-Za-z0-9_].*/, "", x); t = x; next }
    s ~ /^\*\* (Error|Fatal)/ || s ~ /^%Error/   { tool++; next }
    s ~ /^Errors: [0-9]+/                        { x = s; sub(/^Errors: /, "", x); if (x + 0 > 0) tool++ }
    END { print summary + 0, e, f, w, k, tool + 0, t }' "$1")
  L_FIRST=$(grep -a -m1 -E '^#?[[:space:]]*(UVM_(ERROR|FATAL)[^:]*[@(]|\*\* (Error|Fatal)|%Error)' "$1" | tr -d '\r' | sed 's/^#[[:space:]]*//' | cut -c1-200)
  if   grep -a -E "$LICENSE_PATTERN" "$1" | grep -q -a -v '^## '; then L_RESULT=INFRA; why 'no license'
  elif [ "$L_SUMMARY" != 1 ];   then why 'no UVM summary: it crashed, timed out or the test did not start'
  elif [ "$L_TEST" != "$2" ];   then why "the test in the log is '%s', expected '%s'" "$L_TEST" "$2"
  elif [ "$L_FATAL" != 0 ];     then why 'UVM_FATAL=%s' "$L_FATAL"
  elif [ "$L_CHECKS" = 0 ];     then why '0 checks'
  elif [ "$L_ERR" != 0 ];       then why 'UVM_ERROR=%s' "$L_ERR"
  elif [ "$L_TOOL" != 0 ];      then why 'simulator error: %s line(s)' "$L_TOOL"
  elif [ "$L_CHECKS" = -1 ];    then why 'the number of checks is not in the log'
  else
    for r in $3; do
      [ "$(req_count "$1" "$r" "$4")" -gt 0 ] || { why "the approved checker ('%s') made no check for %s" "$4" "$r"; return; }
      gap=$(tr -d '\r' < "$1" | sed -n "s/.*\[DV_COUNT\] NOT_MEASURED $r $4 //p" | sort -u | paste -sd, -)
      [ -z "$gap" ] || { why "the approved checker ('%s') never measured this for %s: %s" "$4" "$r" "$gap"; return; }
    done
    L_RESULT=PASS
  fi
}
req_count() {  # <log> <req> <source>: checks this checker made for this requirement, from the log. The source can be the full path of the checker (req_macros.svh)
  A="[DV_COUNT] CHECKS_REQ $2 " S="$3" awk '(i = index($0, ENVIRON["A"])) {
      x = substr($0, i + length(ENVIRON["A"])); i = index(x, "="); s = substr(x, 1, i - 1); t = "." ENVIRON["S"]
      if (s == ENVIRON["S"] || (length(s) > length(t) && substr(s, length(s) - length(t) + 1) == t)) n[s] = substr(x, i + 1) + 0 }
    END { for (s in n) sum += n[s]; print sum + 0 }' "$1"
}

checker_source() { yaml_get "$1" checker | one_line | awk '{ print ($1 == "in_test" ? "test" : $2) }'; }

# A kept log says at its beginning which requirements it is about, and at its end which ones were checked. "## " marks these lines, all others are the output of the command
log_head() {  # <tc> <seed> <req ids> <source>
  local r t s=$4; [ "$s" != test ] || s='the test itself'
  printf '## Lines that start with ## were written by tools/common.sh, all others by the simulation\n'
  case "$1" in      # tools/checker_test.sh
    ct_*) s=''; printf '## Test of the checker %s on its own, the design takes no part. The errors it reports are results, shown as UVM_INFO: checker_tests/%s.result.md\n' "${1#ct_}" "${1#ct_}" ;;
    *) printf '## Test case   : %s\n' "$1" ;;
  esac
  printf '## Requirements: %s\n' "${3% }"
  for r in $3; do      # the text of the requirement, if it is in English
    [ -f "req/$r.txt" ] || continue
    t=$(one_line < "req/$r.txt" | awk "$AWK_TEXT"'{ print cut($0, 300) }'); printf '%s\n' "$t" | turkish > /dev/null || printf '##   %s: %s\n' "$r" "$t"
  done
  [ -z "$s" ] || printf '## Checked by  : %s\n' "$s"
  printf '## Seed        : %s\n## Started     : %s\n' "$2" "$(now)"
}
log_tail() {  # <log> <req ids of the test case>. The numbers are those of the lines CHECKS_REQ
  { printf '## Result      : %s%s\n' "$L_RESULT" "${L_REASON:+ ($L_REASON)}"
    R=" $2 " awk '(i = index($0, "[DV_COUNT] CHECKS_REQ ")) { sub(/\r$/, ""); x = substr($0, i + 22); split(x, a, " "); i = index(a[2], "="); sub(/FAILED=/, "", a[3])
        k = a[1] " by " substr(a[2], 1, i - 1); if (!(k in n)) o[++m] = k; n[k] = substr(a[2], i + 1); f[k] = a[3]; own[k] = index(ENVIRON["R"], " " a[1] " ") }
      END { for (pass = 1; pass <= 2; pass++) for (i = 1; i <= m; i++) { k = o[i]; if ((pass == 1) != (own[k] > 0)) continue
        printf "##   checked: %s, %d check(s), %d failed%s\n", k, n[k], f[k], (own[k] ? "" : " (not the subject of this test case)") } }' "$1"; } >> "$1.tail"
  cat "$1.tail" >> "$1"; rm -f "$1.tail"
}
run_seed() {  # <tc> <seed> <target log> <req ids> <source> [<requirements for the head of the log>]: runs, keeps the log, fills L_*
  local cmd=${RUN_CMD//@TEST@/$1} log=${SIM_LOG//@TEST@/$1} wave=${WAVE_FILE//@TEST@/$1}
  cmd=${cmd//@SEED@/$2}; log=${log//@SEED@/$2}; wave=${wave//@SEED@/$2}
  if [ -n "$log" ]; then rm -f "$log"; fi
  log_head "$1" "$2" "${6:-$4}" "$5" > "$3"
  vm_run "$SIM_TIMEOUT" "$cmd" >> "$3" 2>&1
  L_RC=$?
  if [ -n "$log" ] && [ -f "$log" ]; then cat "$log" >> "$3"; fi
  read_log "$3" "$1" "$4" "$5"
  if [ "$L_RC" != 0 ] && [ "$L_RESULT" != PASS ] && [ "$L_TEST" = none ] && grep -a -q -E "$LICENSE_QUEUE" "$3"; then L_RESULT=INFRA; why 'no license'; fi
  if [ "$L_RC" = 124 ] && [ "$L_RESULT" != INFRA ]; then L_RESULT=FAIL; why 'did not end within %s seconds' "$SIM_TIMEOUT"; fi
  log_tail "$3" "${6:-$4}"
  if [ -n "$wave" ] && [ -f "$wave" ]; then
    if [ "$L_RESULT" = PASS ]; then rm -f "$wave"; else mv "$wave" "${3%.log}.${wave##*.}"; fi
  fi
  [ "$L_RESULT" = PASS ]
}

# ------------------------------------------------------------ Language -------
# Evidence is English only. Finds Turkish letters, and Turkish words written without them (tr/words.txt).
# Names of people and the words in LANG_ALLOW are accepted.
people() {  # names that appear in the records: persons, and tests of the VP
  { person; echo
    csv_read log/accepted.csv | cut -f4; csv_read log/independent_review.csv | cut -f3; csv_read checker_locks.csv | cut -f5
    cat tc/*/*.yaml 2>/dev/null | sed -n -e "s/^approved_by:[ \t]*//p" -e "/^vp_test:[ \t]*.\{0,1\}NEW /!s/^vp_test:[ \t]*//p" | tr -d "\"'\r"; } 2>/dev/null | sort -u | grep '...'
}
turkish() {  # stdin: prints "<line>: <word>: <text>" for each line with Turkish text; exit code 0 if there is any
  PEOPLE="$(people)" ALLOW="$LANG_ALLOW" WORDS="$ROOT/tr/words.txt" awk '
    BEGIN {
      while ((getline w < ENVIRON["WORDS"]) > 0) { if (w ~ /^~/) ending = substr(w, 2); else if (w !~ /^#/) word[w] = 1 }
      n = split(tolower(ENVIRON["ALLOW"]), a, " "); for (i = 1; i <= n; i++) { delete word[a[i]]; ok[a[i]] = 1 }
      np = split(ENVIRON["PEOPLE"], person, "\n")
      letters = "\303[\247\207\266\226\274\234]|\304[\237\236\261\260]|\305[\237\236]"
    }
    { l = $0; sub(/\r$/, "", l)
      for (i = 1; i <= np; i++) while (person[i] != "" && (p = index(l, person[i]))) l = substr(l, 1, p - 1) " " substr(l, p + length(person[i]))
      hit = ""
      if (l ~ letters) {
        n = split(l, a, /[ \t.,;:!?()"=<>\/|`]+|\[|\]/)
        for (i = 1; i <= n && hit == ""; i++) if (a[i] ~ letters && !(tolower(a[i]) in ok)) hit = a[i]
      }
      if (hit == "" && l ~ /[A-Za-z] ve [A-Za-z]/) hit = "ve"
      if (hit == "") {
        s = ""; n = split(l, a, /[ \t]+/)                  # encoded data (long runs of letters and digits) is not text
        for (i = 1; i <= n; i++) if (length(a[i]) <= 40 || a[i] !~ /^[A-Za-z0-9+\/=]+$/) s = s " " a[i]
        gsub(/[^A-Za-z]+/, " ", s)
        while (match(s, /[a-z][A-Z]/)) s = substr(s, 1, RSTART) " " substr(s, RSTART + 1)
        n = split(tolower(s), a, " ")
        for (i = 1; i <= n && hit == ""; i++) if (a[i] in word || (ending != "" && length(a[i]) >= 7 && a[i] ~ ending && !(a[i] in ok))) hit = a[i]
      }
      if (hit != "") { found = 1; print NR ": " hit ": " substr(l, 1, 200) }
    }
    END { exit !found }'
}
as_utf8() { if iconv -f UTF-8 -t UTF-8 "$1" > /dev/null 2>&1; then cat "$1"; else from_1254 "$1" -c; fi; }  # <file>
turkish_lines() {  # stdin, <max>: like turkish, but shows the text only on the screen. A file gets just the line numbers.
  if [ "$SCREEN_OUT" = 1 ]; then turkish; else turkish | sed 's/:.*//'; fi | head -"$1"
}
need_english() {  # <text>: free text that goes into a record
  local hit; hit=$(printf '%s\n' "$1" | turkish | head -1) || true
  [ -z "$hit" ] || die 'this text goes into the records, write it in English (found: %s). If it is a name in the design, add it to LANG_ALLOW in settings.sh' "$(printf '%s' "$hit" | cut -d: -f2 | one_line)"
}

# ------------------------------------------------- Write guard for the AI ----
# Taken before and after an AI call. A difference means the model wrote outside its own file.
# tc/, tests/rejected and the techniques are left out: you may be approving or rejecting at the same time, and the model cannot write there.
manifest() {  # <path pattern to leave out>
  # shellcheck disable=SC2086
  { find -H $RTL_DIRS $TB_DIRS -type f \( -name '*.sv' -o -name '*.svh' -o -name '*.v' -o -name '*.vh' -o -name '*.vhd' \
         -o -name '*.vhdl' -o -name '*.sva' \) -printf '%p %s %T@\n'
    find tests prompt req vp .opencode tools checker_tests ./*.sh AGENTS.md opencode.json opencode.jsonc Makefile checker_locks.csv fail_decisions.csv -type f -printf '%p %s %T@\n'
  } 2>/dev/null | grep -v -E "^(tests/rejected/[^ ]*|\.opencode/skills/technique-[^ ]*|$1${GUARD_EXCLUDE:+|$GUARD_EXCLUDE}) " | sort -u
}
changed_outside() {  # <earlier manifest> <allowed path pattern>: files that changed without permission
  local new; new=$(mktemp) || return 1
  manifest "$2" > "$new"
  # A file that disappears from tests/generated is the work of reject.sh and does not count; a new or changed one does
  { comm -13 "$1" "$new"; comm -23 "$1" "$new" | grep -v '^tests/generated/'; } | cut -d' ' -f1 | sort -u
  rm -f "$new"
}

# --------------------------------------------------------- OpenCode ---------
oc_version() { "$OPENCODE" --version 2>/dev/null < /dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1; }

json_flat() {  # <file>: one line per value, "policies.0.effect<TAB>deny". Comments (jsonc) are allowed
  awk 'BEGIN { RS = "\001" }
    function put(v,   i, p) { for (i = 1; i <= d; i++) p = p (i > 1 ? "." : "") key[i]; print p "\t" v }
    { n = length($0)
      for (i = 1; i <= n; i++) {
        c = substr($0, i, 1)
        if (c == "/" && substr($0, i + 1, 1) == "/") { while (i <= n && substr($0, i, 1) != "\n") i++ }
        else if (c == "/" && substr($0, i + 1, 1) == "*") i += index(substr($0, i + 2), "*/") + 2
        else if (c == "\"") {
          s = ""; for (i++; i <= n && (c = substr($0, i, 1)) != "\""; i++) { if (c == "\\") { i++; c = substr($0, i, 1) } s = s c }
          if (type[d] == "{" && !value) key[d] = s; else put(s)
        }
        else if (c == "{" || c == "[") { d++; type[d] = c; key[d] = (c == "[" ? 0 : ""); value = 0 }
        else if (c == "}" || c == "]") { d--; value = 0 }
        else if (c == ":") value = 1
        else if (c == ",") { value = 0; if (type[d] == "[") key[d]++ }
        else if (c ~ /[A-Za-z0-9.+-]/) { s = ""; for (; i <= n && (c = substr($0, i, 1)) ~ /[A-Za-z0-9.+-]/; i++) s = s c; i--; put(s) }
      } }' "$1"
}
holds_rtl() {  # <folder or file of the VIP>: is it in an RTL folder, or above one? The RTL must not become readable through the VIP
  local a b r
  a=$({ cd "$1" || cd "$(dirname "$1")"; } 2>/dev/null && pwd -P) || return 1
  for r in $RTL_DIRS; do
    b=$(cd "$r" 2>/dev/null && pwd -P) || continue
    case "$a/" in "$b"/*) return 0 ;; esac
    case "$b/" in "$a"/*) return 0 ;; esac
  done
  return 1
}
model_closed() {  # RS, VP and test cases must not leave the company: may OpenCode use only the model server inside? Sets L_REASON if not
  local f=$OPENCODE_JSON flat name url host ip
  [ -f "$f" ] || { why '%s is missing. Copy opencode.example.json to it and write the address of the model server inside the company' "$f"; return 1; }
  flat=$(json_flat "$f")
  # The last rule that matches counts. A provider that is allowed must have an address in this file, otherwise it is one on the internet.
  # Files in the old format (enabled_providers, provider.<name>.options) are read by OpenCode V2, so they are accepted here, too
  name=$(printf '%s\n' "$flat" | awk -F'\t' '
    $1 ~ /^policies\.[0-9]+\.[a-z]+$/ { split($1, p, "."); if (p[2] + 0 > n) n = p[2] + 0; v[p[2] + 0, p[3]] = $2 }
    $1 ~ /^enabled_providers\.[0-9]+$/ { closed = 1; ok[$2] = 1 }
    $1 ~ /^disabled_providers\.[0-9]+$/ { off[$2] = 1 }
    $1 == "share" { share = $2 }
    END { for (r in off) delete ok[r]
          for (i = 0; i <= n; i++) if (v[i, "action"] == "provider.use") { r = v[i, "resource"]
            if (r == "*") { closed = (v[i, "effect"] == "deny"); split("", ok) } else if (v[i, "effect"] == "deny") delete ok[r]; else ok[r] = 1 }
          if (!closed) print "?open"; else if (share != "disabled") print "?share"; else for (r in ok) print r }')
  case "$name" in
    '?open')  why 'models on the internet are not closed in %s. Add the "policies" lines of opencode.example.json' "$f"; return 1 ;;
    '?share') why 'sharing of sessions is not closed in %s. Add this line: "share": "disabled"' "$f"; return 1 ;;
    '')       why 'no model is allowed in %s, see the "policies" lines of opencode.example.json' "$f"; return 1 ;;
  esac
  while IFS= read -r name; do
    url=$(printf '%s\n' "$flat" | N="$name" awk -F'\t' '$1 == "providers." ENVIRON["N"] ".settings.baseURL" || $1 == "provider." ENVIRON["N"] ".options.baseURL" { print $2; exit }')
    host=${url#*://}; host=${host%%[/?]*}; host=${host##*@}; case "$host" in '['*) host=${host#[}; host=${host%%]*} ;; *) host=${host%:*} ;; esac
    [ -n "$host" ] || { why "the provider '%s' is allowed in %s but has no baseURL there, so it is a model on the internet" "$name" "$f"; return 1; }
    case " $MODEL_HOST localhost " in *" $host "*) continue ;; esac
    ip=$(getent ahosts "$host" 2>/dev/null | awk '{ print $1; exit }')
    case "${ip:-$host}" in
      10.*|127.*|192.168.*|172.1[6-9].*|172.2[0-9].*|172.3[01].*|::1|f[cd][0-9a-f][0-9a-f]:*) ;;
      *) why "the address of the model, '%s', is not a private one. If it is the server inside the company write it into MODEL_HOST in settings.sh" "$host"; return 1 ;;
    esac
  done <<< "$name"
}

oc_ready() {  # <agent>: is it OpenCode V2, is the agent file there, does the model answer. Sets L_REASON on failure
  local s; s=$(oc_version)
  [ -n "$s" ] || { why "opencode does not work: '%s --version' gave no answer (settings.sh: OPENCODE)" "$OPENCODE"; return 1; }
  # V1 does not know the "permissions" list and would run the agent without any restriction. So never start with V1.
  [ "${s%%.*}" -ge 2 ] || { why 'opencode %s found. The permission files are in V2 format and V1 ignores them. Install V2 first' "$s"; return 1; }
  [ -f ".opencode/agents/$1.md" ] || { why '%s is missing' ".opencode/agents/$1.md"; return 1; }
  model_closed || return 1
  # RTL_DIRS was changed by hand, or there is a new link to the RTL: the permissions of the agents follow
  s=$(cat .opencode/agents/*.md | sha256sum); tools/install.sh --permissions > /dev/null 2>&1
  [ "$s" = "$(cat .opencode/agents/*.md | sha256sum)" ] || say 'The permissions of the agents were out of date (RTL_DIRS, VIP_DIRS or a link to the RTL). They are corrected'
  oc_ask "$1" 300 'Write only this word: READY' "log/.ready" "log/.ready.err" ||
    { why 'the model did not answer: %s' "$(tail -1 log/.ready.err 2>/dev/null | cut -c1-200)"; return 1; }
}

oc_ask() {  # <agent> <seconds> <request> <answer file> <error file>: one call without interaction
  # --standalone: runs its own server instead of the background service, so an open daytime session has no effect.
  # --auto is left out ON PURPOSE: a permission that would need a question is refused automatically.
  model_closed || { printf '%s\n' "$L_REASON" > "$5"; : > "$4"; return 1; }
  if [ -n "$MODEL" ]; then
    timeout -k 30 "$2" "$OPENCODE" run --standalone --agent "$1" --model "$MODEL" --title "dv-$1" "$3" < /dev/null > "$4" 2> "$5" 9>&-
  else
    timeout -k 30 "$2" "$OPENCODE" run --standalone --agent "$1" --title "dv-$1" "$3" < /dev/null > "$4" 2> "$5" 9>&-
  fi
}

expand_command() {  # <command.md> <argument>: "opencode run" does not expand slash commands, so it is done here
  local l
  A="$2" awk 'function put(x, name,   p, out) { while ((p = index(x, name))) { out = out substr(x, 1, p - 1) ENVIRON["A"]; x = substr(x, p + length(name)) } return out x }
    NR == 1 && /^---/ { on = 1; next } on && /^---/ { on = 0; next }
    !on { print put(put($0, "$ARGUMENTS"), "$1") }' "$1" |
  sed 's/^Answer in Turkish\.$/Answer in English./' |     # here the answer goes to a file, not to the user
  while IFS= read -r l; do
    case "$l" in '!`'*'`') l=${l#'!`'}; bash -c "${l%'`'}" < /dev/null ;; *) printf '%s\n' "$l" ;; esac
  done
}

# ----------------------------------------------------------- SV code --------
strip_comments() {  # <file> <code|all>: removes comments, keeps line numbers. code: also empties the strings
  MODE="$2" awk '
    { sub(/\r$/, "") }
    { n = length($0); out = ""; i = 1
      while (i <= n) {
        c = substr($0, i, 1); d = substr($0, i, 2)
        if (block)     { if (d == "*/") { block = 0; out = out " "; i += 2 } else i++; continue }
        if (str) {
          if (c == "\\") { if (ENVIRON["MODE"] != "code") out = out d; i += 2; continue }
          if (c == "\"") { str = 0; out = out c; i++; continue }
          if (ENVIRON["MODE"] != "code") out = out c
          i++; continue
        }
        if (d == "//") break
        if (d == "/*") { block = 1; i += 2; continue }
        if (c == "\"") str = 1
        out = out c; i++
      }
      if (str && substr($0, n, 1) != "\\") str = 0      # an unterminated string must not hide code
      print out }' "$1"
}

task_names() { awk '/^[ \t]*(task|function)[ \t]/ { s = $0; sub(/[ \t]*\(.*/, "", s); n = split(s, p, /[ \t]+/); print p[n] }' prompt/tasks.svh; }

calls() {  # <file>: "line<TAB>conditional<TAB>call" (calls to the test tasks, on one line even if they span several)
  strip_comments "$1" all | NAMES=" $(task_names | tr '\n' ' ') " awk '
    { t = t $0 "\n" }
    END {
      n = length(t); line = 1; prev = ""; cur = ""; i = 1
      while (i <= n) {
        c = substr(t, i, 1)
        if (c == "\n") { if (cur ~ /[^ \t]/) prev = cur; cur = ""; line++; i++; continue }
        if (c == "\"") { j = i + 1; while (j <= n && substr(t, j, 1) != "\"") { if (substr(t, j, 1) == "\\") j++; j++ }
                         cur = cur substr(t, i, j - i + 1); i = j + 1; continue }
        if (c ~ /[A-Za-z_`]/) {
          j = i; while (j <= n && substr(t, j, 1) ~ /[A-Za-z0-9_`$]/) j++
          id = substr(t, i, j - i); k = j; while (substr(t, k, 1) ~ /[ \t]/) k++
          if (substr(t, k, 1) == "(" && (index(ENVIRON["NAMES"], " " id " ") || id == "`uvm_error" || id == "assert")) {
            depth = 0; m = k; str = 0
            while (m <= n) { x = substr(t, m, 1)
              if (str) { if (x == "\\") m++; else if (x == "\"") str = 0 }
              else if (x == "\"") str = 1; else if (x == "(") depth++; else if (x == ")") { depth--; if (!depth) break }
              m++ }
            y = substr(t, i, m - i + 1); g = y; gsub(/[ \t\n]+/, " ", y)
            cond = (cur ~ /(^|[^A-Za-z0-9_])(if|else)([^A-Za-z0-9_]|$)/ || (cur !~ /[^ \t]/ && prev ~ /^[ \t]*(end[ \t]+)?(if|else)([^A-Za-z0-9_]|$)/ && prev !~ /;[ \t]*$/))
            printf "%d\t%d\t%s\n", line, cond, y
            line += gsub(/\n/, "", g); cur = cur y; i = m + 1; continue
          }
          cur = cur id; i = j; continue
        }
        cur = cur c; i++
      }
    }'
}
