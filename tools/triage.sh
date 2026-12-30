#!/usr/bin/env bash
# triage.sh                      groups the failing tests (tc/fail, tc/not_compiled) by their first error -> log/groups.csv
# triage.sh <log or folder...>   the same for the logs of other simulations, for example of your existing regression
# triage.sh decide <G1 or test> <rtl|test|checker|requirement|infrastructure> "<note in English>"
#                                stores your decision in fail_decisions.csv. If the same error comes again, it is shown next to it
# Only UVM_ERROR, UVM_FATAL and errors of the simulator count, no info and no warning. The messages need no label, see triage.awk.
# No model is involved. A decision is only a note: a test that fails stays failed, the same message can have another cause.
# Used by the scripts: --about <tc> (what a model has to know about the group of a test)
. "$(dirname "$0")/common.sh"
LIST_OF_GROUPS=log/groups.csv; HEADER='group;tests;runs;requirements;component;file;message;example;log;places;earlier;text;text with places;scope'
DECISIONS=fail_decisions.csv; HEADER_D='date;class;note;person;file;component;text;text with places;project;scope;example'
CLASSES='rtl test checker requirement infrastructure'
ME=$(project_name)
tmp=$(mktemp -d) || exit 1; trap 'rm -rf "$tmp"' EXIT
mkdir -p log

around_error() {  # <log>: the lines around the first error. Nothing if there is none
  local n; n=$(grep -a -n -m3 -E '^#?[[:space:]]*(UVM_(ERROR|FATAL)[^A-Za-z0-9_]|\*\* (Error|Fatal)|(\[[0-9]+\] )?%Error)' "$1" | grep -a -v -m1 -E '^[0-9]+:#?[[:space:]]*UVM_(ERROR|FATAL)[[:space:]]*:[[:space:]]*[0-9]+[[:space:]]*$' | cut -d: -f1)
  [ -n "$n" ] && sed -n "$((n > 8 ? n - 8 : 1)),$((n + 8))p" "$1" | cut -c1-600
}
run_line() { printf '\001%s\t%s\t%s\t%s\t%s\n' "$1" "$2" "${3:--}" "$4" "$5"; }      # <test> <run> <requirements> <log> <reason if the log has no error>
our_runs() {  # the failing runs of this flow
  local y tc d req seed result reason
  for y in tc/fail/*.yaml; do
    [ -f "$y" ] || continue; tc=$(tc_name "$y"); d="log/$tc"; req=$(req_ids "$y" | tr '\n' ' ')
    while IFS=$'\t' read -r seed result _ _ _ _ reason; do
      [ "$result" != PASS ] || continue
      run_line "$tc" "seed $seed" "$req" "$d/seed_$seed.log" "$reason"; around_error "$d/seed_$seed.log" 2>/dev/null
    done < "$d/result.tsv" 2>/dev/null
  done
  for y in tc/not_compiled/*.yaml; do
    [ -f "$y" ] || continue; tc=$(tc_name "$y")
    run_line "$tc" compile "$(req_ids "$y" | tr '\n' ' ')" "log/$tc/compile.txt" 'does not compile'; around_error "log/$tc/compile.txt" 2>/dev/null
  done
}
other_runs() {  # <log or folder...>. Counts on file descriptor 3: a line for each log, "good" or "bad"
  local f test text
  for f in "$@"; do if [ -d "$f" ]; then find "$f" -type f \( -name '*.log' -o -name '*.txt' -o -name '*.out' -o -name 'transcript*' \) | sort; else printf '%s\n' "$f"; fi; done |
  while IFS= read -r f; do
    test=$(grep -a -m1 -o -E '\[RNTST\] Running test [A-Za-z0-9_]+' "$f" | sed 's/.* //'); text=$(around_error "$f")
    if [ -z "$text" ]; then      # no error line: a UVM run without a summary did not end
      if [ -z "$test" ] || tail -c 100000 "$f" | grep -a -q -e '--- UVM Report Summary ---'; then echo good >&3; continue; fi
    fi
    echo bad >&3; run_line "${test:-$(basename "$f")}" '' - "$f" 'no UVM summary: it crashed or timed out'; [ -z "$text" ] || printf '%s\n' "$text"
  done
}
group() {  # stdin: runs and their lines -> $tmp/groups
  local f; { csv_read "$DECISIONS"; for f in "${LIBRARY:-/none}"/decisions/*.csv; do [ "$(basename "$f" .csv)" = "$ME" ] || csv_read "$f"; done; } > "$tmp/decisions" 2>/dev/null
  PATTERN="$REQ_PATTERN" DECISIONS="$tmp/decisions" ME="$ME" awk -f tools/triage.awk > "$tmp/groups"
}
earlier() {  # <field "earlier" of triage.awk>: one line, with say
  local how date class note project; IFS=$'\036' read -r how date class note project <<< "$1"
  case "$how" in
    3) say '    earlier decision on this error, %s: %s, %s' "${date%% *}" "$class" "$note" ;;
    2) say '    earlier decision on the same message at another address, %s: %s, %s' "${date%% *}" "$class" "$note" ;;
    1) say '    earlier decision on the same message in another component or project (%s), %s: %s, %s' "$project" "${date%% *}" "$class" "$note" ;;
  esac
}
show() {  # the groups on the screen, and as a list
  local g tests runs comp file text example log places was n
  while IFS=$'\t' read -r g tests runs _ comp file text example log places was _; do
    n=$(printf '%s' "$tests" | wc -w); [ "$comp" != - ] || comp=''; [ "$file" != - ] || file=''; printf '\n'
    say '%s: %s test(s), %s run(s)%s' "$g" "$n" "$runs" "${comp:+ | $comp}${file:+ ($file)}"; printf '    %s\n' "${text:0:160}"
    [ "$places" = - ] || say '    different places in the message: %s' "$places"
    [ "$n" = 1 ] || say '    tests: %s' "$(printf '%s' "$tests" | cut -d' ' -f1-8)$([ "$n" -le 8 ] || echo " (+$((n - 8)))")"
    say '    look at this one: %s, %s' "${example% }" "$log"; [ "$was" = - ] || earlier "$was"
  done < "$tmp/groups"
  local line; while IFS= read -r line; do was=$(printf '%s' "$line" | cut -f11); [ "$was" = - ] || was=$(SCREEN_OUT=0; earlier "$was" | sed 's/^ *//')
    printf '%s\n' "$line" | W="$was" awk 'BEGIN { FS = OFS = "\t" } { $11 = ENVIRON["W"]; print }'; done < "$tmp/groups" | csv_write "$LIST_OF_GROUPS" "$HEADER"
}

case "${1:-}" in
decide)
  by_person; [ $# -eq 4 ] || die 'Usage: %s' "tools/triage.sh decide <G1 or test> <${CLASSES// /|}> \"<note in English>\""
  case " $CLASSES " in *" $3 "*) ;; *) die "unknown class '%s'. One of: %s" "$3" "$CLASSES" ;; esac
  [ -n "${4// /}" ] || die 'the evidence note cannot be empty'
  need_english "$4"; [ -s "$LIST_OF_GROUPS" ] || die '%s does not exist' "$LIST_OF_GROUPS"
  row=$(csv_read "$LIST_OF_GROUPS" | N="$(tc_name "$2")" awk -F'\t' '$1 == ENVIRON["N"] || index(" " $2 " ", " " ENVIRON["N"] " ") { print; exit }')
  [ -n "$row" ] || die "there is no group or test '%s' in %s" "$2" "$LIST_OF_GROUPS"
  cell() { printf '%s' "$row" | cut -f"$1" | sed 's/^ //'; }
  add() { csv_add "$1" "$HEADER_D" "$(now)" "$dec_class" "$dec_note" "$(person)" "$(cell 6)" "$(cell 5)" "$(cell 12)" "$(cell 13)" "$ME" "$(cell 14)" "$(cell 8)"; }
  dec_class=$3 dec_note=$4; add "$DECISIONS"
  [ -z "$LIBRARY" ] || { mkdir -p "$LIBRARY/decisions" && add "$LIBRARY/decisions/$ME.csv"; }
  say 'Stored for %s (%s test(s)): %s, %s' "$(cell 1)" "$(cell 2 | wc -w)" "$3" "$4"
  exit 0 ;;
--about)
  our_runs | group; tc=$(tc_name "$2")
  N="$tc" awk -F'\t' 'index(" " $2 " ", " " ENVIRON["N"] " ")' "$tmp/groups" | while IFS=$'\t' read -r _ tests _ reqs comp file text _ _ places was _; do
    others=$(printf '%s\n' "$tests" | tr ' ' '\n' | grep -v -x -F -- "$tc" | tr '\n' ' ')
    echo "First error: $text (component $comp, file $file)"
    if [ -n "$others" ]; then echo "The same first error in other tests: $others(requirements: $reqs)"; else echo 'No other failing test has the same first error.'; fi
    [ "$places" = - ] || echo "Different places in the message: $places"
    # shellcheck disable=SC2034
    [ "$was" = - ] || { SCREEN_OUT=0; earlier "$was" | sed 's/^ *//; s/^e/E/'; echo 'This is a decision of a person on an earlier failure. The same message can have another cause: check whether the evidence of this run fits it.'; }
  done
  exit 0 ;;
-*) sed -n '2,8p' "$0" | sed 's/^# //'; exit 1 ;;
'')
  our_runs > "$tmp/runs"; group < "$tmp/runs"
  [ -s "$tmp/groups" ] || { say 'No test in tc/fail or tc/not_compiled'; exit 0; }
  say '%s failing test(s) in %s group(s)' "$(grep -a "$(printf '\001')" "$tmp/runs" | cut -f1 | sort -u | wc -l)" "$(wc -l < "$tmp/groups")" ;;
*)
  for f in "$@"; do [ -e "$f" ] || die '%s does not exist' "$f"; done
  other_runs "$@" 3> "$tmp/count" > "$tmp/runs"; group < "$tmp/runs"
  say '%s log(s): %s without an error, %s with an error in %s group(s)' "$(wc -l < "$tmp/count")" "$(grep -c good "$tmp/count")" "$(grep -c bad "$tmp/count")" "$(wc -l < "$tmp/groups")"
  [ -s "$tmp/groups" ] || exit 0 ;;
esac
show; printf '\n'; say 'The list: %s' "$LIST_OF_GROUPS"
say 'When you know the cause: %s' 'tools/triage.sh decide G1 rtl "<note in English>"'
