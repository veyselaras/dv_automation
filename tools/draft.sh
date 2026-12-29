#!/usr/bin/env bash
# draft.sh [--limit N] [REQ...]   drafts test cases from the requirements with the AI. Without REQ: those that have no test case.
# draft.sh --show <REQ>           information used by the commands: text of the requirement and the extra columns
# draft.sh --show-tc <REQ>        also: file names to use, locked checkers, example tests (used by /tc)
# draft.sh --text <tc...>         replaces the req_text field with the text of the list, word for word
# draft.sh --review-reqs [REQ...] checks the requirements for testability -> log/req_review.csv
# draft.sh --tc <tc>              information used by /tc-audit: content of the test case
. "$(dirname "$0")/common.sh"
prefix() { printf 'tc_%s' "$(printf '%s' "${1#[Rr][Ee][Qq]-}" | tr 'A-Z-' 'a-z_' | tr -c 'a-z0-9_' '_')"; }
set_text() {  # <yaml>
  local r t; t=$(mktemp)
  for r in $(req_ids "$1"); do [ -f "req/$r.txt" ] && cat "req/$r.txt"; done > "$t"
  [ -s "$t" ] && yaml_set_block "$1" req_text "$t"
  rm -f "$t"
}

case "${1:-}" in
  --show|--show-tc)
    r=${2:-}; printf '%s' "$r" | grep -q -x -E "$REQ_PATTERN" || die "invalid Req ID: '%s'" "$r"
    [ -f "req/$r.txt" ] || die '%s does not exist. First run: %s' "req/$r.txt" 'tools/split_reqs.sh'
    echo "Req ID: $r"; echo "Text:"; sed 's/^/  /' "req/$r.txt"
    [ -s "req/$r.extra" ] && { echo "Extra information:"; sed 's/^/  /' "req/$r.extra"; }
    [ "$1" = --show-tc ] || exit 0
    echo "File names: tc/draft/$(prefix "$r")_01.yaml, tc/draft/$(prefix "$r")_02.yaml, ..."
    old=$(ls tc/*/"$(prefix "$r")"_*.yaml 2>/dev/null); [ -n "$old" ] && printf 'These exist already (do not overwrite them, continue with the next number):\n%s\n' "$old"
    echo "Locked checkers: $(csv_read checker_locks.csv 2>/dev/null | cut -f1 | sort -u | grep -v -x common | sed 's/.*/`&`/' | tr '\n' ' ')"
    echo "Example tests: $(cd tests/examples 2>/dev/null && ls ./*.svh 2>/dev/null | sed 's|^\./||; s|\.svh$||' | tr '\n' ' ')"
    exit 0 ;;
  --tc) d=$(tc_find "${2:-}") || exit 1; grep -v -E '^(#|approved_by:|approval_date:)' "tc/$d/$2.yaml" | tr -d '\r'; exit 0 ;;
  --text) shift; for tc in "$@"; do d=$(tc_find "$tc") && set_text "tc/$d/$tc.yaml" && say '%s: req_text written from the list' "$tc"; done; exit 0 ;;
esac

REVIEW=0; limit=20
[ "${1:-}" = --review-reqs ] && { REVIEW=1; limit=100000; shift; }
[ "${1:-}" = --limit ] && { limit=$2; shift 2; }
selected=''
if [ $# -gt 0 ]; then selected="$*"; else
  for f in req/*.txt; do
    [ -f "$f" ] || die 'the folder req/ is empty. First run: %s' 'tools/split_reqs.sh'
    r=$(basename "$f" .txt)
    if [ "$REVIEW" = 1 ]; then csv_read log/req_review.csv 2>/dev/null | cut -f2 | grep -q -x -F -- "$r" || selected="$selected $r"; continue; fi
    ls tc/*/"$(prefix "$r")"_*.yaml > /dev/null 2>&1 || selected="$selected $r"
  done
fi
mkdir -p log/draft
oc_ready analyst || { [ "$SCREEN_ERR" = 1 ] && L_REASON=$L_REASON_UI; die '%s' "$L_REASON"; }
i=0
for r in $selected; do
  i=$((i + 1)); [ "$i" -le "$limit" ] || { say 'limit reached (%s), run it again for the rest' "$limit"; break; }
  if [ "$REVIEW" = 1 ]; then
    oc_ask analyst "$AI_TIMEOUT" "$(expand_command .opencode/commands/req-review.md "$r")" "log/draft/$r.review.txt" "log/draft/$r.err"
    awk -F'|' -v r="$r" '{ sub(/\r$/, "") } ($1 == "PROBLEM" || $1 == "CLEAN") && $2 == r' "log/draft/$r.review.txt" > "log/draft/$r.lines"
    # Record nothing if there is no valid line: it must not look like "no problem", it is tried again next time
    [ -s "log/draft/$r.lines" ] || { say '%s: no valid answer, it will be tried again next time (%s)' "$r" "log/draft/$r.review.txt"; continue; }
    while IFS='|' read -r kind _ no where question; do
      csv_add log/req_review.csv 'date;req;result;question_no;place_in_text;question' "$(now)" "$r" "$kind" "$no" "$where" "$question"
    done < "log/draft/$r.lines"
    say '%s: %s problem(s)' "$r" "$(grep -c '^PROBLEM' "log/draft/$r.lines")"; continue
  fi
  o=$(prefix "$r"); manifest 'none' > log/.before_draft
  ask=$(expand_command .opencode/commands/tc.md "$r") || die '%s: the request could not be built' "$r"
  oc_ask analyst "$AI_TIMEOUT" "$ask" "log/draft/$r.txt" "log/draft/$r.err"; rc=$?
  bad=$(changed_outside log/.before_draft 'none'); rm -f log/.before_draft
  [ -z "$bad" ] || die '%s: a protected file changed during the AI call, stopped: %s' "$r" "$bad"
  new=$(ls tc/draft/"$o"_*.yaml 2>/dev/null)
  if [ -z "$new" ]; then say '%s: no draft (rc=%s), see %s' "$r" "$rc" "log/draft/$r.txt"; continue; fi
  for y in $new; do set_text "$y"; yaml_set "$y" approved_by ''; yaml_set "$y" approval_date ''; done
  # shellcheck disable=SC2086
  tools/yaml_check.sh $new
done
