#!/usr/bin/env bash
# checker_test.sh "<checker>" [--class <class>]   tests a checker on its own before it is locked: made-up packets or bus accesses go into it,
#                              the DUT and the VIP take no part. <checker>: as in the test cases, e.g. "subscriber status_sub"
#   1. shows the list of cases next to the requirement; a person approves it: checker_tests/draft/<name>.cases -> checker_tests/<name>.cases
#   2. writes a test from the list, compiles and runs it. No model is involved from here on
#   3. compares: did the checker stay quiet or report an error where the list says so -> checker_tests/<name>.result.md and <name>.log
#   tools/lock.sh wants a passed result for the file it locks.
# checker_test.sh --form <name> <REQ...>          requirement texts and the format of the list, for the command /test-checker
. "$(dirname "$0")/common.sh"
T=checker_tests
tmp=$(mktemp -d) || exit 1; trap 'rm -rf "$tmp"' EXIT

# ---------------------------------------------- Class and files of a checker ----
class_of() {  # <name>: class of the instance, from the create("<name>") line
  # shellcheck disable=SC2086
  grep -rhE "::type_id::create[[:space:]]*\([[:space:]]*\"$1\"" $TB_DIRS --include='*.sv' --include='*.svh' 2>/dev/null | grep -v '^[[:space:]]*//' |
    sed -E 's/::type_id::create.*//; s/.*[^A-Za-z0-9_:#(),]([A-Za-z_][A-Za-z0-9_:]*([[:space:]]*#\([^()]*\))?)$/\1/; s/^[[:space:]]+//' | sort -u
}
# shellcheck disable=SC2086
file_of() { grep -rlE "^[[:space:]]*(virtual[[:space:]]+)?class[[:space:]]+$1([^A-Za-z0-9_]|$)" $TB_DIRS --include='*.sv' --include='*.svh' 2>/dev/null | head -1; }      # <class>
parent_of() { sed -n -E "s/^[[:space:]]*(virtual[[:space:]]+)?class[[:space:]]+$1([^A-Za-z0-9_].*)?[[:space:]]extends[[:space:]]+([A-Za-z0-9_]+).*/\3/p" "$2" | head -1; }      # <class> <file>
files_of() {  # <class>: its file and those of its parent classes in the project. The common layer has its own lock
  local c=${1%%[ #]*} f n=0
  while [ -n "$c" ] && f=$(file_of "$c") && [ -n "$f" ] && [ "$n" -lt 9 ]; do case "$f" in *dv_common/*) return ;; esac; printf '%s\n' "$f"; c=$(parent_of "$c" "$f"); n=$((n + 1)); done
}

if [ "${1:-}" = --form ]; then      # for the model
  [ $# -ge 3 ] || { echo 'Usage: tools/checker_test.sh --form <name> <REQ...>'; exit 1; }
  for_model; name=$2; shift 2
  for r in "$@"; do [ -f "req/$r.txt" ] || { echo "req/$r.txt does not exist"; continue; }; echo "Requirement $r:"; sed 's/^/  /' "req/$r.txt"; l=$(rs_related "$r"); [ -z "$l" ] || { echo '  Rows of the RS around it:'; printf '%s\n' "$l" | sed 's/^/    /'; }; done
  c=$(class_of "$name" | head -1); f=$(file_of "${c:-none}"); b=$([ -z "$f" ] || parent_of "$c" "$f")
  echo; echo 'Format of the file, one line for each field:'
  printf '  checker: %s\n  requirements: %s\n\n' "$(case "$b" in base_scoreboard) echo "scoreboard $name" ;; *) echo "subscriber $name" ;; esac)" "$*"
  if [ "$b" != base_scoreboard ]; then cat <<'END'
  case: period just above the upper limit
  req: REQ-X-001
  expect: error
  why: 10 ms +5 % is 10.5 ms, 10.6 ms is outside
  packet: 5A 02 | after 10 ms | lasts 0.3 ms
  packet: 5A 02 | after 10.6 ms | lasts 0.3 ms

Steps for packets:
  packet: <items in hexadecimal> | after <time> | lasts <time>       after: from the start of the packet before it to the start of this one; for the first packet
                                                                     from the end of reset. lasts: from its start to its end. Units: ns, us, ms, s
  ... | times 3          the same packet three times                 ... | bad      the VIP reports it as bad (parity, CRC)
  wait: <time>           nothing comes during this time              close: / open:  the interface is closed or opened                 reset:
END
  fi
  [ "$b" = base_packet_subscriber ] || cat <<'END'
  case: a value that was not written is read back
  req: REQ-X-002
  expect: error
  why: the register has to give back what was written
  write: ADDR_X = 0x12
  read: ADDR_X = 0x13

Steps for bus accesses, as the monitor would report them: address = data
  write: 0x10 = 0x12          read: 0x10 = 0x12          read: 0x99 = 0x0 | error          the access got an error response          reset:
  Data path (input and output are different interfaces): in: write 0x0 = 0x55          out: write 0x0 = 0x55
  Names of prompt/constants.svh can be used for addresses and data.
END
  exit 0
fi

name=$(printf '%s' "${1:-}" | one_line); class=''; [ "${2:-}" != --class ] || class=${3:-}
printf '%s' "$name" | grep -q -x -E '(scoreboard|subscriber) [A-Za-z0-9_]+' || die 'Usage: %s' 'tools/checker_test.sh "subscriber <name>" | "scoreboard <name>"'
n=${name#* }; draft="$T/draft/$n.cases"; list="$T/$n.cases"; mkdir -p "$T/draft" log

# ---------------------------------------------- 1. The list, approved by a person ----
content() { grep -v -E '^(approved_by|approval_date|approved_sha):' "$1" | tr -d '\r' | sed 's/[[:space:]]*$//'; }
field() { sed -n "s/^$1:[[:space:]]*//p" "$list" 2>/dev/null | head -1 | tr -d '\r'; }
src=$list; [ ! -f "$draft" ] || src=$draft
[ -f "$src" ] || die 'there is no list of cases for this checker. In OpenCode: %s' "/test-checker $n <Req IDs>"
text=$(as_utf8 "$src" | turkish | head -5); [ -z "$text" ] || { printf '%s\n' "$text"; die 'the list goes into the records, write it in English: %s' "$src"; }
content "$src" > "$tmp/list"
reqs=$( { sed -n 's/^requirements:[[:space:]]*//p' "$tmp/list" | tr ', ' '\n\n'; sed -n 's/^req:[[:space:]]*//p' "$tmp/list"; } | grep -v '^$' | sort -u | tr '\n' ' ')
for r in $reqs; do [ -f "req/$r.txt" ] || die '%s does not exist' "req/$r.txt"; printf '%s\t%s\n' "$r" "$(one_line < "req/$r.txt")"; done > "$tmp/texts" || exit 1
cases() { REQS="$reqs" TEXTS="$tmp/texts" MODE="$1" awk -f tools/checker_test.awk "$tmp/list"; }

errors=0
E() { errors=$((errors + 1)); printf '  '; say "$@"; }
W() { printf '  '; say "$@"; }
check_list() {
  local code a b c y r
  while IFS=$'\t' read -r _ code a b c; do
    case "$code" in
      empty)    E 'ERROR: the list has no case' ;;
      line)     E 'ERROR: line %s cannot be read: %s' "$a" "$b" ;;
      packet)   E 'ERROR: line %s: a packet is written as "A5 01 | after 2 us | lasts 0.1 us": %s' "$a" "$b" ;;
      time)     E 'ERROR: line %s: no time with a unit (ns, us, ms, s): %s' "$a" "$b" ;;
      access)   E 'ERROR: line %s: an access is written as "read: 0x10 = 0x12", with "| error" for an error response: %s' "$a" "$b" ;;
      overlap)  E 'ERROR: line %s (%s): the packet starts before the one before it has ended' "$a" "$b" ;;
      req)      E 'ERROR: case "%s": %s is not one of the requirements of the list' "$a" "${b:-req}" ;;
      expect)   E 'ERROR: case "%s": expect has to be quiet or error' "$a" ;;
      steps)    E 'ERROR: case "%s" has no step' "$a" ;;
      contrary) E 'ERROR: the cases "%s" and "%s" send the same, but one expects an error and the other does not' "$a" "$b" ;;
      no_quiet) E 'ERROR: %s has no quiet case: a checker that always reports an error would pass' "$a" ;;
      no_error) E 'ERROR: %s has no error case: a checker that never reports an error would pass' "$a" ;;
      twice)    W 'WARNING: the cases "%s" and "%s" are the same' "$a" "$b" ;;
      inside_*) W 'WARNING: limit %s us (%s, "%s"): no quiet case just inside it' "$a" "$b" "$c" ;;
      outside_*) W 'WARNING: limit %s us (%s, "%s"): no error case just outside it' "$a" "$b" "$c" ;;
      several)  W 'WARNING: case "%s": more than one thing is different from the nearest quiet case (%s). An error does not show which check found it' "$a" "$b" ;;
      never)    W 'WARNING: no case in which a packet stops coming (wait)' ;;
    esac
  done < <(cases check)
  for y in tc/*/*.yaml; do      # requirements that rely on this checker
    [ -f "$y" ] && [ "$(yaml_get "$y" checker | one_line)" = "$name" ] || continue
    for r in $(req_ids "$y"); do case " $reqs " in *" $r "*) ;; *) printf '%s %s\n' "$r" "$(tc_name "$y")" ;; esac; done
  done | sort -u > "$tmp/untested"
  while read -r r y; do W 'WARNING: %s relies on this checker for %s, but the list has no case for it' "$y" "$r"; done < "$tmp/untested"
}
show_list() {
  local r c expect req title near diff why
  while IFS=$'\t' read -r r text; do printf '\n%s\n  | %s\n' "$r" "$text"; done < "$tmp/texts"; printf '\n'
  while IFS= read -r l; do case "$l" in $'\t'*) printf '        %s\n' "${l#?}"; continue ;; esac
    IFS=$'\t' read -r c expect req title near diff why <<< "$l"
    printf '%3s. ' "$c"; if [ "$expect" = quiet ]; then say 'no error   %s  %s' "$req" "$title"; else say 'ERROR      %s  %s' "$req" "$title"; fi
    [ "$near" = 0 ] || { printf '        '; say 'like %s, but: %s' "$near" "$diff"; }
    [ "$why" = - ] || printf '        (%s)\n' "$why"
  done < <(cases show)
}
sum=$(content "$src" | sha256sum | cut -d' ' -f1)
if [ "$src" = "$list" ] && [ "$(field approved_sha)" = "$sum" ]; then
  check_list > "$tmp/remarks"; [ "$errors" = 0 ] || { cat "$tmp/remarks"; exit 1; }
  say 'The list was approved by %s on %s' "$(field approved_by)" "$(field approval_date)"
else
  echo "===== $name"; show_list; printf '\n'; check_list
  [ "$errors" = 0 ] || die 'correct these first: %s' "$src"
  by_person; printf '\n'; say 'Does the requirement say so for every line: no error there, an error there? [y/n]'; read -r answer
  case " $(local_text 'y yes') " in *" $(printf '%s' "${answer:-none}" | tr 'A-Z' 'a-z') "*) ;; *) echo; say 'Not approved. To correct it: %s' "$src"; exit 1 ;; esac
  { cat "$tmp/list"; printf '\napproved_by: %s\napproval_date: %s\napproved_sha: %s\n' "$(person)" "$(now)" "$sum"; } > "$tmp/approved"
  sum=$(content "$tmp/approved" | sha256sum | cut -d' ' -f1); sed -i "s/^approved_sha:.*/approved_sha: $sum/" "$tmp/approved"
  cat "$tmp/approved" > "$list"; rm -f "$draft"; errors=0; SCREEN_OUT=0 check_list > "$tmp/remarks"
fi

# ---------------------------------------------- 2. The test ----
[ -n "$class" ] || { class=$(class_of "$n"); case "$class" in *$'\n'*) die 'more than one class is created with the name %s: %s. Give one: --class <class>' "$n" "$(printf '%s' "$class" | tr '\n' ' ')" ;; esac; }
[ -n "$class" ] || die 'there is no create("%s") in %s. Is the checker connected in the environment? If its name is put together there, give the class: --class <class>' "$n" "$TB_DIRS"
files=$(files_of "$class"); [ -n "$files" ] || die 'the class %s was not found below %s' "$class" "$TB_DIRS"
exec 9> log/.nightly.lock; flock -n 9 || die 'another nightly.sh is running'
t="ct_$n"; d="log/$t"; mkdir -p "$d" tests/generated
{ cat <<END
// Written by tools/checker_test.sh from $list, do not edit.
class $t extends ${CHECKER_BASE:-dv_checker_test};
  \`uvm_component_utils($t)
  function new(string name = "$t", uvm_component parent = null);
    super.new(name, parent);
    source = "$n";
  endfunction
  virtual function uvm_component create_checker(string name);
    return $class::type_id::create(name, this);
  endfunction
  virtual function void cases();
END
  cases sv; printf '  endfunction\nendclass\n'; } > "tests/generated/$t.svh"
# shellcheck disable=SC2046
restore() { rm -f "tests/generated/$t.svh"; write_list $(good_tests); }
trap 'restore; rm -rf "$tmp"' EXIT
write_list "$t"; say 'Compiling and running %s cases with %s' "$(cases show | grep -c '^[0-9]')" "$class"
./compile.sh > "$d/compile.txt" || { cat "$d/compile.txt"; cp "tests/generated/$t.svh" "$d/"; exit 1; }
cp "tests/generated/$t.svh" "$d/"; RUN_CMD=${CHECKER_RUN_CMD:-$RUN_CMD}; run_seed "$t" 1 "$d/seed_1.log" '' test "$reqs"
[ "$L_RESULT" != INFRA ] || die '%s' "$L_REASON"

# ---------------------------------------------- 3. The result ----
tr -d '\r' < "$d/seed_1.log" | sed -n 's/.*\[DV_CTEST\] CASE //p' > "$tmp/seen"
[ -s "$tmp/seen" ] || { say 'The test did not get to its end: %s' "$L_REASON"; [ -z "$L_FIRST" ] || printf '  %s\n' "$L_FIRST"; say 'Log: %s' "$d/seed_1.log"; exit 1; }
{ cases show | grep '^[0-9]'; echo ---; cat "$tmp/seen"; } | PATTERN="$REQ_PATTERN" N="$n" awk '
  /^---$/ { second = 1; next }
  !second { split($0, a, "\t"); n++; for (i = 1; i <= 7; i++) c[n, i] = a[i]; next }
  { i = index($0, "|"); k = substr($0, 1, i - 1) + 0; s = substr($0, i + 1); for (i = 1; i <= 2; i++) s = substr(s, index(s, "|") + 1); i = index(s, "|"); count = substr(s, 1, i - 1) + 0; m = substr(s, i + 1)
    gsub("c[0-9]+_" ENVIRON["N"], ENVIRON["N"], m); got = (count ? "error" : "quiet"); ok = (got == c[k, 2] ? "ok" : (count ? "false_alarm" : "missed"))
    # An error for another requirement does not show that this one is checked
    x = m; ids = ""; while (match(x, ENVIRON["PATTERN"])) { ids = ids " " substr(x, RSTART, RLENGTH) " "; x = substr(x, RSTART + RLENGTH) }
    if (ok == "ok" && count && ids != "" && !index(ids, " " c[k, 3] " ")) ok = "other_requirement"
    done[k] = 1; sub(/ \/\/ .*/, "", m); print k "\t" ok "\t" c[k, 2] "\t" got "\t" c[k, 3] "\t" c[k, 4] "\t" c[k, 5] "\t" c[k, 6] "\t" (m == "" ? "-" : m) }
  END { for (k = 1; k <= n; k++) if (!(k in done)) print k "\tno_result\t" c[k, 2] "\t-\t" c[k, 3] "\t" c[k, 4] "\t" c[k, 5] "\t" c[k, 6] "\t-" }' > "$tmp/result"
total=$(wc -l < "$tmp/result"); good=$(awk -F'\t' '$2 == "ok"' "$tmp/result" | wc -l); verdict=FAIL; [ "$good" != "$total" ] || [ "$L_RESULT" != PASS ] || verdict=PASS
printf '\n'
while IFS=$'\t' read -r k ok expect _ req title _ _ message; do
  printf '%3s. ' "$k"
  case "$ok" in
    ok) say 'ok         %s' "$title" ;;
    missed) say 'MISSED     %s: the checker reported no error' "$title" ;;
    false_alarm) say 'FALSE ALARM %s: the checker reported an error for a sequence that is right' "$title" ;;
    other_requirement) say 'NOT PROVEN %s: the error is for another requirement than %s' "$title" "$req" ;;
    *) say 'NO RESULT  %s' "$title" ;;
  esac
  [ "$message" = - ] || printf '        %s\n' "${message:0:200}"
done < "$tmp/result"

cp "$d/seed_1.log" "$T/$n.log"
cell() { printf '%s' "$1" | tr '|' '/'; }
# shellcheck disable=SC2086
common_layer() { find $TB_DIRS -path '*dv_common/*' -type f -name '*.sv*' ! -name '*template*' 2>/dev/null | sort | xargs cat | sha256sum | cut -c1-16; }
{ printf '# Test of a checker: %s\n\n' "$name"
  printf 'Made-up packets or accesses were given to the checker, the DUT took no part. "quiet": the sequence follows the requirement, the checker must report no error. "error": exactly this must be reported.\n\n'
  printf '| | |\n| --- | --- |\n| Result | %s, %s of %s cases as expected |\n| Date | %s |\n| Run by | %s |\n| Cases approved by | %s, %s |\n' "$verdict" "$good" "$total" "$(now)" "$(person)" "$(field approved_by)" "$(field approval_date)"
  printf '| Class | `%s` |\n| Common layer | sha256 %s |\n| Simulator | %s |\n| Command | `%s` |\n| Log | %s |\n\n' "$class" "$(common_layer)" \
    "$(vsim_version)" "$(k=${RUN_CMD//@TEST@/$t}; printf '%s' "${k//@SEED@/1}")" "$T/$n.log"
  printf '| # | Requirement | Case | What is sent | Expected | Observed | | Message of the checker |\n| --- | --- | --- | --- | --- | --- | --- | --- |\n'
  while IFS=$'\t' read -r k ok expect got req title near diff message; do
    sent="as case $near, but: $diff"; [ "$near" != 0 ] || sent=$(cases show | K="$k" awk -F'\t' '/^[0-9]/ { on = ($1 == ENVIRON["K"]); next } on { print $2 }' | paste -sd';' - | sed 's/;/; /g')
    printf '| %s | %s | %s | %s | %s | %s | %s | %s |\n' "$k" "$req" "$(cell "$title")" "$(cell "$sent")" "$expect" "$got" "$ok" "$(cell "$message")"
  done < "$tmp/result"
  printf '\n## Requirements\n\n'; while IFS=$'\t' read -r r text; do printf -- '- %s: %s\n' "$r" "$text"; done < "$tmp/texts"
  if [ -s "$tmp/remarks" ]; then printf '\n## Remarks of the script on the list\n\n'; sed 's/^ */- /' "$tmp/remarks"; fi
  printf '\n## Checksums (sha256)\n\n```\n'; for f in "$list" $files; do printf '%s  %s\n' "$(sha "$f")" "$f"; done; printf '```\n'
} > "$T/$n.result.md"

printf '\n'; say 'Result: %s of %s cases as expected, %s' "$good" "$total" "$T/$n.result.md"
if [ "$verdict" = PASS ]; then say 'The checker can be locked: %s' "tools/lock.sh \"$name\" \"<review number>\" $(printf '%s' "$files" | tr '\n' ' ')"; exit 0; fi
say 'Look at the requirement: either the checker is wrong or the line of the list. A wrong line is corrected in %s, then this script asks for your approval again' "$list"
exit 1
