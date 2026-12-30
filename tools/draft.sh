#!/usr/bin/env bash
# draft.sh [--not-in-vp] [--limit N] [REQ...]   drafts test cases from the requirements with the AI.
#          Without REQ: every requirement of the RS that has no test case (NO_TEST in settings.sh leaves out analysis and inspection).
#          --not-in-vp: only those that the VP does not list
# draft.sh --show <REQ...>        information used by the commands: text of the requirement, extra columns, related rows of the RS
# draft.sh --show-tc <REQ>        also: what the VP says about it, file names to use, locked checkers, example tests (used by /tc)
# draft.sh --show-vp <VP test>    text of a test of the VP and of the requirements under it (used by /vp-review)
# draft.sh --tc <tc>              information used by /tc-audit: content of the test case, and the VP test it belongs to
# draft.sh --text <tc...>         writes the req_text field from the RS, word for word, with the RS rows that the test case names
# draft.sh --review-reqs [REQ...] checks the requirements for testability -> log/req_review.csv
# draft.sh --review-vp [test...]  checks the tests of the VP against the RS -> vp/review.csv
. "$(dirname "$0")/common.sh"
prefix() { printf 'tc_%s' "$(printf '%s' "${1#[Rr][Ee][Qq]-}" | tr 'A-Z-' 'a-z_' | tr -c 'a-z0-9_' '_')"; }
set_text() {  # <yaml>
  local r t; t=$(mktemp)
  for r in $(req_ids "$1"); do [ -f "req/$r.txt" ] && cat "req/$r.txt"; done > "$t"
  if [ -s "$t" ]; then rs_quoted "$1" new >> "$t"; yaml_set_block "$1" req_text "$t"; fi
  rm -f "$t"
}
model_there() { tools/technique.sh sync > /dev/null; oc_ready analyst || { [ "$SCREEN_ERR" = 1 ] && L_REASON=$L_REASON_UI; die '%s' "$L_REASON"; }; ready=1; }
valid() { printf '%s' "$1" | grep -q -x -E "$REQ_PATTERN" || die "invalid Req ID: '%s'" "$1"; [ -f "req/$1.txt" ] || die '%s does not exist. First run: %s' "req/$1.txt" 'tools/split_reqs.sh'; }
show_req() {  # <req id>
  local related
  echo "Req ID: $1"; echo "Text:"; sed 's/^/  /' "req/$1.txt"
  if [ -s "req/$1.extra" ]; then echo "Extra information:"; sed 's/^/  /' "req/$1.extra"; fi
  related=$(rs_related "$1"); [ -z "$related" ] || { echo "Other rows of the RS that may belong to it (interface and register definitions, neighbors):"; printf '%s\n' "$related" | sed 's/^/  /'; }
}
vp_page() {  # <file of a VP test>: its text, the text of its requirements in the RS, and the files of the existing tests with this name
  local t r code; t=$(sed -n '1s/^VP test: //p' "$1"); show_vp "$t"
  echo; echo "=== Text of these requirements in the RS"
  for r in $(vp_reqs "$t"); do echo "$r"; sed 's/^/  /' "req/$r.txt" 2>/dev/null; done
  [ -n "$OLD_TESTS" ] || return 0
  # shellcheck disable=SC2086
  code=$(grep -rlF -e "$t" -e "$(printf '%s' "$t" | tr ' ' '_')" $OLD_TESTS 2>/dev/null | head -5)
  echo; echo "=== Files of the existing tests with this name: ${code:-none found}"
  # shellcheck disable=SC2086
  [ -z "$code" ] || echo "Req IDs that occur in them: $(grep -hoE "$REQ_PATTERN" $code | sort -u | tr '\n' ' ')"
}
case "${1:-}" in --show*|--tc) for_model ;; esac
case "${1:-}" in
  --show) shift; for r in "$@"; do valid "$r"; done; for r in "$@"; do show_req "$r"; echo; done; exit 0 ;;
  --show-tc)
    r=${2:-}; valid "$r"; show_req "$r"; echo
    if ! vp_there; then echo "Verification procedure (VP): none was read. Write vp_test: ''"
    elif [ -n "$(vp_of "$r")" ]; then
      echo "Verification procedure (VP). This requirement is listed under: $(vp_of "$r" | paste -sd'|' - | sed 's/|/ | /g')"
      vp_of "$r" | head -3 | while IFS= read -r t; do echo; show_vp "$t" "$r"; done
      csv_read vp/gaps.csv | R="$r" awk -F'\t' '$2 == ENVIRON["R"] && $1 == "TEXT DIFFERS" { print "A script found that the copy of the requirement in the VP is not the same as in the RS (" $4 "): " $5 }'
    else
      echo "Verification procedure (VP): THIS REQUIREMENT IS NOT IN THE VP. The tests in the VP and the requirements under them:"
      vp_tests | head -80 | while IFS= read -r t; do echo "  $t ($(vp_file "$t")): $(vp_reqs "$t" | tr '\n' ' ')"; done
    fi
    echo
    echo "File names: tc/draft/$(prefix "$r")_01.yaml, tc/draft/$(prefix "$r")_02.yaml, ..."
    old=$(ls tc/*/"$(prefix "$r")"_*.yaml 2>/dev/null); [ -n "$old" ] && printf 'These exist already (do not overwrite them, continue with the next number):\n%s\n' "$old"
    echo "Locked checkers: $(csv_read checker_locks.csv 2>/dev/null | cut -f1 | sort -u | grep -v -x common | sed 's/.*/`&`/' | tr '\n' ' ')"
    echo "Example tests: $(cd tests/examples 2>/dev/null && ls ./*.svh 2>/dev/null | sed 's|^\./||; s|\.svh$||' | tr '\n' ' ')"
    [ -z "$LIBRARY" ] || { echo; tools/library.sh match "$r"; }
    exit 0 ;;
  --show-vp)
    vp_there || die 'no VP was read yet: %s' 'tools/split_vp.sh <vp.csv>'
    f=$(vp_file "${2:-}"); [ -n "$f" ] || die "there is no test '%s' in the VP, see %s" "${2:-}" 'vp/tests.tsv'
    vp_page "$f"; exit 0 ;;
  --tc) d=$(tc_find "${2:-}") || exit 1; y="tc/$d/$2.yaml"; grep -v -E '^(#|approved_by:|approval_date:)' "$y" | tr -d '\r'
    t=$(yaml_get "$y" vp_test | one_line)
    if [ -n "$(vp_file "$t")" ]; then echo; echo "=== The VP test it belongs to (a guide for the steps, the RS is the source)"; show_vp "$t" "$(req_ids "$y" | head -1)"; fi
    exit 0 ;;
  --text) shift; for tc in "$@"; do d=$(tc_find "$tc") && set_text "tc/$d/$tc.yaml" && say '%s: req_text written from the list' "$tc"; done; exit 0 ;;
esac

if [ "${1:-}" = --review-vp ]; then      # without a name: every test that was not reviewed yet, or whose text (VP or RS) has changed since
  shift; vp_there || die 'no VP was read yet: %s' 'tools/split_vp.sh <vp.csv>'
  mkdir -p log/draft; oc_ready auditor || { [ "$SCREEN_ERR" = 1 ] && L_REASON=$L_REASON_UI; die '%s' "$L_REASON"; }
  if [ $# -gt 0 ]; then printf '%s\n' "$@"; else vp_tests; fi > log/.vp_todo; named=$#
  while IFS= read -r t <&8; do
    f=$(vp_file "$t"); [ -n "$f" ] || { say "there is no test '%s' in the VP, see %s" "$t" 'vp/tests.tsv'; continue; }
    t=$(sed -n '1s/^VP test: //p' "$f"); state=$(vp_page "$f" | sha256sum | cut -c1-8); a="log/draft/$(basename "$f" .txt).vp"
    todo=''; for r in $(vp_reqs "$t"); do [ "$named" = 0 ] && csv_read vp/review.csv | cut -f2,3,8 | grep -q -x -F -- "$(printf '%s\t%s\t%s' "$t" "$r" "$state")" || todo="$todo $r"; done
    [ -n "$todo" ] || continue
    oc_ask auditor "$AI_TIMEOUT" "$(expand_command .opencode/commands/vp-review.md "$(basename "$f" .txt)")" "$a.txt" "$a.err"
    n=0; open=''; read_n=0
    for r in $todo; do      # exactly the requirements under this test. One without a valid answer is not recorded and is asked again next time
      line=$(R="$r" awk -F'|' '{ sub(/\r$/, "") } $1 ~ /^(COVERED|PARTIAL|NOT COVERED|DIFFERENT|NO STEPS)$/ && $2 == ENVIRON["R"] && NF >= 3 { print; exit }' "$a.txt")
      [ -n "$line" ] || { open="$open $r"; continue; }
      IFS='|' read -r kind _ words gap add <<< "$line"; read_n=$((read_n + 1)); [ "$kind" = COVERED ] || n=$((n + 1))
      csv_add vp/review.csv 'date;vp_test;req;result;words_in_the_vp;what_is_missing;what_to_add;text_version' "$(now)" "$t" "$r" "$kind" "$words" "${gap:-}" "${add:-}" "$state"
    done
    [ "$read_n" = 0 ] || say '%s: %s problem(s)' "$t" "$n"
    [ -z "$open" ] || say '%s: no valid answer for%s, it will be asked again next time (%s)' "$t" "$open" "$a.txt"
  done 8< log/.vp_todo
  rm -f log/.vp_todo; say 'The list: %s' 'vp/review.csv'; exit 0
fi

REVIEW=0; limit=20
[ "${1:-}" = --review-reqs ] && { REVIEW=1; limit=100000; shift; }
only=0; [ "${1:-}" = --not-in-vp ] && { only=1; shift; vp_there || die 'no VP was read yet: %s' 'tools/split_vp.sh <vp.csv>'; }
[ "${1:-}" = --limit ] && { limit=$2; shift 2; }
selected=''
if [ $# -gt 0 ]; then selected="$*"; else
  for f in req/*.txt; do
    [ -f "$f" ] || die 'the folder req/ is empty. First run: %s' 'tools/split_reqs.sh'
    r=$(basename "$f" .txt)
    if [ "$REVIEW" = 1 ]; then csv_read log/req_review.csv 2>/dev/null | cut -f2 | grep -q -x -F -- "$r" || selected="$selected $r"; continue; fi
    no_test "$r" && continue
    [ "$only" = 1 ] && [ -n "$(vp_of "$r")" ] && continue
    ls tc/*/"$(prefix "$r")"_*.yaml > /dev/null 2>&1 || selected="$selected $r"
  done
fi
mkdir -p log/draft; i=0; ready=0
for r in $selected; do
  i=$((i + 1)); [ "$i" -le "$limit" ] || { say 'limit reached (%s), run it again for the rest' "$limit"; break; }
  if [ "$REVIEW" = 1 ]; then
    [ "$ready" = 1 ] || model_there
    oc_ask analyst "$AI_TIMEOUT" "$(expand_command .opencode/commands/req-review.md "$r")" "log/draft/$r.review.txt" "log/draft/$r.err"
    awk -F'|' -v r="$r" '{ sub(/\r$/, "") } ($1 == "PROBLEM" || $1 == "CLEAN") && $2 == r' "log/draft/$r.review.txt" > "log/draft/$r.lines"
    # Record nothing if there is no valid line: it must not look like "no problem", it is tried again next time
    [ -s "log/draft/$r.lines" ] || { say '%s: no valid answer, it will be tried again next time (%s)' "$r" "log/draft/$r.review.txt"; continue; }
    while IFS='|' read -r kind _ no where question; do
      csv_add log/req_review.csv 'date;req;result;question_no;place_in_text;question' "$(now)" "$r" "$kind" "$no" "$where" "$question"
    done < "log/draft/$r.lines"
    say '%s: %s problem(s)' "$r" "$(grep -c '^PROBLEM' "log/draft/$r.lines")"; continue
  fi
  o=$(prefix "$r")
  if [ -n "$LIBRARY" ] && new=$(tools/library.sh apply "$r"); then      # the same requirement was accepted before: no model is needed
    # shellcheck disable=SC2086
    { for y in $new; do set_text "$y"; done; tools/library.sh mark $new; say '%s: the test cases come from the library (%s), without the model' "$r" "$(lib_short "$(printf '%s' "$new" | head -1)")"; tools/yaml_check.sh $new; }
    continue
  fi
  [ "$ready" = 1 ] || model_there; manifest 'none' > log/.before_draft
  ask=$(expand_command .opencode/commands/tc.md "$r") || die '%s: the request could not be built' "$r"
  oc_ask analyst "$AI_TIMEOUT" "$ask" "log/draft/$r.txt" "log/draft/$r.err"; rc=$?
  bad=$(changed_outside log/.before_draft 'none'); rm -f log/.before_draft
  [ -z "$bad" ] || die '%s: a protected file changed during the AI call, stopped: %s' "$r" "$bad"
  new=$(ls tc/draft/"$o"_*.yaml 2>/dev/null)
  if [ -z "$new" ]; then say '%s: no draft (rc=%s), see %s' "$r" "$rc" "log/draft/$r.txt"; continue; fi
  for y in $new; do
    set_text "$y"; yaml_set "$y" approved_by ''; yaml_set "$y" approval_date ''
    x=''; t=''; for n in $(tc_techniques "$y"); do if technique_file "$n" > /dev/null; then x="${x:+$x, }$n"; else t="${t:+$t, }$n"; fi; done
    [ -z "$t" ] || { yaml_set "$y" technique "$x"; say 'Note: there is no technique with this name, taken out of %s: %s' "$(tc_name "$y")" "$t"; }
  done
  # shellcheck disable=SC2086
  if [ -n "$LIBRARY" ]; then tools/library.sh mark $new; known=$(lib_short "$(printf '%s' "$new" | head -1)"); [ -z "$known" ] || say '%s: %s' "$r" "$known"; fi
  # shellcheck disable=SC2086
  tools/yaml_check.sh $new
done
