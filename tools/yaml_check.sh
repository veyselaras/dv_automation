#!/usr/bin/env bash
# yaml_check.sh [file...]: checks the test cases: format, text of the requirement, language.
#   Without files: tc/draft. "--all": all folders (run it when the requirement list changes).
. "$(dirname "$0")/common.sh"
if [ "${1:-}" = --all ]; then set -- tc/*/*.yaml; elif [ $# -eq 0 ]; then set -- tc/draft/*.yaml; fi
VAGUE='works? (correctly|properly|as)|as expected|as intended|properly|appropriate(ly)?|normal(ly)? (works|behaves)|without problems?'
nerr=0; nwarn=0; n=0
E() { local f=$1; shift; f="ERROR %s: $f"; say_raw "$f" "$tc" "$@"; nerr=$((nerr + 1)); }
W() { local f=$1; shift; f="WARNING %s: $f"; say_raw "$f" "$tc" "$@"; nwarn=$((nwarn + 1)); }
say_raw() {  # translates the sentence and the word in front of it separately
  local f=$1 word rest; shift; word=${f%% *}; rest=${f#* %s: }
  [ "$SCREEN_OUT" = 1 ] && { word=$(local_text "$word"); rest=$(local_text "$rest"); }
  # shellcheck disable=SC2059
  printf "$word %s: $rest\n" "$@"
}

for y in "$@"; do
  [ -f "$y" ] || continue
  n=$((n + 1)); tc=$(tc_name "$y"); d=$(basename "$(dirname "$y")")
  printf '%s' "$tc" | grep -q -E '^tc_[a-z0-9_]+$' || E 'the file name must start with tc_ and have only small letters, digits and _'
  tc_find "$tc" > /dev/null 2>&1 || E 'the same name is in more than one tc folder'
  grep -q "$(printf '\t')" "$y" && E 'there is a tab in the file, YAML uses spaces'
  for a in $FIELDS; do
    s=$(grep -c -E "^$a:" "$y"); case "$a$s" in vp_test0|library0|technique0) continue ;; esac      # no VP, no library, no technique
    [ "$s" = 1 ] || E "field '%s' is there %s times, it must be there once" "$a" "$s"
  done
  for a in $(grep -oE '^[A-Za-z_][A-Za-z0-9_]*:' "$y" | tr -d ':' | sort -u); do
    case " $FIELDS " in *" $a "*) ;; *) E 'unknown field: %s' "$a" ;; esac
  done
  for a in req_text stimulus expected checker; do yaml_filled "$y" "$a" || E "field '%s' is empty" "$a"; done

  ids=$(req_ids "$y")
  [ -n "$ids" ] || E 'there is no valid Req ID in the req field (REQ_PATTERN: %s)' "$REQ_PATTERN"
  text=$(yaml_get "$y" req_text | one_line)
  for r in $ids; do
    if [ ! -f "req/$r.txt" ]; then E '%s is not in the requirement list' "$r"; continue; fi
    case "$text" in
      *"$(one_line < "req/$r.txt")"*) ;;
      *) E 'req_text is not the same as the text of %s in the list. To write the text of the list: %s' "$r" "tools/draft.sh --text $tc" ;;
    esac
  done

  for q in missing stale; do      # rows of the RS that the test case names, e.g. a register address
    while IFS= read -r r; do
      [ -n "$r" ] || continue
      if [ "$q" = stale ]; then E "the text of '%s' in req_text is no longer in the RS" "$r"
      elif rs_row "$r"; then E "'%s' is named but its text is not in req_text. To write it: %s" "$r" "tools/draft.sh --text $tc"
      else E "there is no '%s'" "$r"; fi
    done <<< "$(rs_quoted "$y" "$q")"
  done
  t=$(yaml_get "$y" vp_test | one_line)
  if vp_there; then
    set_state=$(vp_state "$y")
    case "$set_state" in
      NONE)     W "field 'vp_test' is empty: under which test of the VP does it belong" ;;
      UNKNOWN)  E "the VP has no test '%s'. Use a name from vp/tests.tsv, or 'NEW <name>'" "$t" ;;
      NEW)      W 'the test is new in the VP, it goes into vp/update.csv (tools/trace.sh)' ;;
      MISSING*) W "the VP does not list%s under '%s', it goes into vp/update.csv (tools/trace.sh)" "${set_state#MISSING}" "$t" ;;
    esac
  fi

  case "$(yaml_get "$y" library)" in NEW*) W 'NEW: nothing like this requirement was seen before (library). Read the test case more closely than the others' ;; esac
  left=$(lib_leftover "$y"); [ -z "$left" ] || W 'value(s) of the library template that are not in this requirement: %s. Do they belong here?' "$left"
  read -r kind name < <(yaml_get "$y" checker | head -1)
  case "$kind" in
    in_test) ;;
    scoreboard|sva|subscriber) [ -n "$name" ] || E "checker '%s' has no name, e.g. 'scoreboard timer_sb'" "$kind" ;;
    *) E "invalid checker '%s'. Use: in_test, scoreboard <name>, sva <name>, subscriber <name>" "$kind" ;;
  esac
  if yaml_filled "$y" example; then
    o=$(yaml_get "$y" example | head -1); [ -f "tests/examples/${o%.svh}.svh" ] || E 'there is no example test %s' "tests/examples/${o%.svh}.svh"
  else W "field 'example' is empty, the model will write without an example"; fi
  for a in $(tc_techniques "$y"); do technique_file "$a" > /dev/null || E "there is no technique '%s'. The names: %s" "$a" 'tools/technique.sh'; done
  yaml_get "$y" expected | grep -q -i -E "$VAGUE" && W 'the expected result is vague: write a value, signal or time that can be measured'
  # The test case is evidence: everything except the copied requirement text must be in English
  for a in stimulus expected example technique open_questions reject_note; do
    hit=$(yaml_get "$y" "$a" | turkish_lines 1); [ -z "$hit" ] || E "field '%s' is not in English, line %s" "$a" "$hit"
  done
  case "$t" in 'NEW '*) hit=$(printf '%s' "$t" | turkish_lines 1); [ -z "$hit" ] || E "field '%s' is not in English, line %s" vp_test "$hit" ;; esac
  hit=$(grep -a '^#' "$y" | turkish_lines 1); [ -z "$hit" ] || E 'a comment is not in English, line %s' "$hit"
  if [ "$d" = draft ]; then
    { yaml_filled "$y" approved_by || yaml_filled "$y" approval_date; } && E 'the approval fields are filled in a draft. A person approves (./approve.sh)'
  fi
done
say '%s file(s): %s error(s), %s warning(s)' "$n" "$nerr" "$nwarn"
[ "$nerr" = 0 ]
