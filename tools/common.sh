# common.sh: functions used by all scripts. Not run on its own.
# shellcheck shell=bash disable=SC2034,SC2059
# Needs bash 4.2+, awk, grep, sed, coreutils. No Python.
export LC_ALL=C
umask 002

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd) || exit 2
cd "$ROOT" || exit 2
# shellcheck source=/dev/null
. ./settings.sh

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
now()    { date '+%Y-%m-%d %H:%M:%S'; }
person() { printf '%s' "${PERSON:-${USER:-$(id -un)}}"; }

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
FIELDS='req req_text stimulus expected checker example open_questions approved_by approval_date reject_note'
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

req_ids() { yaml_get "$1" req | grep -oE "$REQ_PATTERN" | sort -u; }

# ---------------------------------------------------------------- CSV --------
csv_add() {  # <file> <header> <field...>
  local file=$1 header=$2 line='' a; shift 2
  if [ ! -s "$file" ]; then printf '\357\273\277%s\n' "${header//;/$CSV_SEP}" > "$file"; fi
  for a in "$@"; do
    a=$(printf '%s' "$a" | tr '\r\n\t"' "   '")
    line="$line$CSV_SEP\"$a\""
  done
  printf '%s\n' "${line#"$CSV_SEP"}" >> "$file"
}
csv_read() { [ -f "$1" ] && sed -e 1d -e 's/\r$//' -e 's/^"//' -e 's/"$//' -e "s/\"$CSV_SEP\"/"$'\t'"/g" "$1"; }  # tab-separated fields

# ----------------------------------------------------------- Commands --------
vm_run() {  # <seconds> <command>: runs make commands here, or in the VM over SSH
  if [ -n "$VM_SSH" ]; then
    ssh -o BatchMode=yes "$VM_SSH" "cd $(printf %q "$VM_DIR") && timeout -k 30 $1 bash -c $(printf %q "$2")" < /dev/null
  else
    timeout -k 30 "$1" bash -c "$2" < /dev/null 9>&-      # 9>&-: the lock of nightly.sh must not stay open in a child process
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
  if [ ! -s "$1" ]; then why 'the log is empty'; return; fi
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
  if   grep -a -q -E "$LICENSE_PATTERN" "$1"; then L_RESULT=INFRA; why 'no license'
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
req_count() {  # <log> <req> <source>: checks this checker made for this requirement, from the log
  A="$2 $3" awk '{ sub(/\r$/, "") }
    index($0, "[DV_COUNT] CHECKS_REQ " ENVIRON["A"] "=") { x = $0; sub(/.*CHECKS_REQ [^=]*=/, "", x); n = x + 0 }
    END { print n + 0 }' "$1"
}

checker_source() { yaml_get "$1" checker | one_line | awk '{ print ($1 == "in_test" ? "test" : $2) }'; }

run_seed() {  # <tc> <seed> <target log> <req ids> <source>: runs, keeps the log, fills L_*
  local cmd=${RUN_CMD//@TEST@/$1} log=${SIM_LOG//@TEST@/$1} wave=${WAVE_FILE//@TEST@/$1}
  cmd=${cmd//@SEED@/$2}; log=${log//@SEED@/$2}; wave=${wave//@SEED@/$2}
  if [ -n "$log" ]; then rm -f "$log"; fi
  vm_run "$SIM_TIMEOUT" "$cmd" > "$3" 2>&1
  L_RC=$?
  if [ -n "$log" ] && [ -f "$log" ]; then cat "$log" >> "$3"; fi
  read_log "$3" "$1" "$4" "$5"
  if [ "$L_RC" = 124 ] && [ "$L_RESULT" != INFRA ]; then L_RESULT=FAIL; why 'did not end within %s seconds' "$SIM_TIMEOUT"; fi
  if [ -n "$wave" ] && [ -f "$wave" ]; then
    if [ "$L_RESULT" = PASS ]; then rm -f "$wave"; else mv "$wave" "${3%.log}.${wave##*.}"; fi
  fi
  [ "$L_RESULT" = PASS ]
}

# ------------------------------------------------------------ Language -------
# Evidence is English only. Finds Turkish letters, and Turkish words written without them (tr/words.txt).
# Names of people and the words in LANG_ALLOW are accepted.
people() {  # names that appear in the records
  { person; echo
    csv_read log/accepted.csv | cut -f4; csv_read log/independent_review.csv | cut -f3; csv_read checker_locks.csv | cut -f5
    cat tc/*/*.yaml 2>/dev/null | sed -n "s/^approved_by:[ \t]*//p" | tr -d "\"'\r"; } 2>/dev/null | sort -u | grep '...'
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
as_utf8() { if iconv -f UTF-8 -t UTF-8 "$1" > /dev/null 2>&1; then cat "$1"; else iconv -c -f CP1254 -t UTF-8 "$1"; fi; }  # <file>
turkish_lines() {  # stdin, <max>: like turkish, but shows the text only on the screen. A file gets just the line numbers.
  if [ "$SCREEN_OUT" = 1 ]; then turkish; else turkish | sed 's/:.*//'; fi | head -"$1"
}
need_english() {  # <text>: free text that goes into a record
  local hit; hit=$(printf '%s\n' "$1" | turkish | head -1) || true
  [ -z "$hit" ] || die 'this text goes into the records, write it in English (found: %s). If it is a name in the design, add it to LANG_ALLOW in settings.sh' "$(printf '%s' "$hit" | cut -d: -f2 | one_line)"
}

# ------------------------------------------------- Write guard for the AI ----
# Taken before and after an AI call. A difference means the model wrote outside its own file.
# tc/ and tests/rejected are left out: you may be approving or rejecting at the same time, and the model cannot write there.
manifest() {  # <path pattern to leave out>
  # shellcheck disable=SC2086
  { find $RTL_DIRS $TB_DIRS -type f \( -name '*.sv' -o -name '*.svh' -o -name '*.v' -o -name '*.vh' -o -name '*.vhd' \
         -o -name '*.vhdl' -o -name '*.sva' \) -printf '%p %s %T@\n'
    find tests prompt req .opencode tools ./*.sh AGENTS.md opencode.json opencode.jsonc Makefile checker_locks.csv -type f -printf '%p %s %T@\n'
  } 2>/dev/null | grep -v -E "^(tests/rejected/[^ ]*|$1${GUARD_EXCLUDE:+|$GUARD_EXCLUDE}) " | sort -u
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

oc_ready() {  # <agent>: is it OpenCode V2, is the agent file there, does the model answer. Sets L_REASON on failure
  local s; s=$(oc_version)
  [ -n "$s" ] || { why "opencode does not work: '%s --version' gave no answer (settings.sh: OPENCODE)" "$OPENCODE"; return 1; }
  # V1 does not know the "permissions" list and would run the agent without any restriction. So never start with V1.
  [ "${s%%.*}" -ge 2 ] || { why 'opencode %s found. The permission files are in V2 format and V1 ignores them. Install V2 first' "$s"; return 1; }
  [ -f ".opencode/agents/$1.md" ] || { why '%s is missing' ".opencode/agents/$1.md"; return 1; }
  oc_ask "$1" 300 'Write only this word: READY' "log/.ready" "log/.ready.err" ||
    { why 'the model did not answer: %s' "$(tail -1 log/.ready.err 2>/dev/null | cut -c1-200)"; return 1; }
}

oc_ask() {  # <agent> <seconds> <request> <answer file> <error file>: one call without interaction
  # --standalone: runs its own server instead of the background service, so an open daytime session has no effect.
  # --auto is left out ON PURPOSE: a permission that would need a question is refused automatically.
  if [ -n "$MODEL" ]; then
    timeout -k 30 "$2" "$OPENCODE" run --standalone --agent "$1" --model "$MODEL" --title "dv-$1" "$3" < /dev/null > "$4" 2> "$5" 9>&-
  else
    timeout -k 30 "$2" "$OPENCODE" run --standalone --agent "$1" --title "dv-$1" "$3" < /dev/null > "$4" 2> "$5" 9>&-
  fi
}

expand_command() {  # <command.md> <argument>: "opencode run" does not expand slash commands, so it is done here
  local l
  A="$2" awk 'NR == 1 && /^---/ { on = 1; next } on && /^---/ { on = 0; next }
    !on { gsub(/\$ARGUMENTS|\$1/, ENVIRON["A"]); print }' "$1" |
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
