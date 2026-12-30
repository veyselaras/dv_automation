#!/usr/bin/env bash
# approve.sh <tc>: shows the requirement and the expected result side by side, a person approves.
#   Does not approve while there is an open question. If the checker is locked -> approved, otherwise -> waiting_checker
. "$(dirname "$0")/tools/common.sh"
by_person
[ $# -eq 1 ] || die 'Usage: %s' './approve.sh <tc>'
tc=$(tc_name "$1"); d=$(tc_find "$tc") || exit 1
[ "$d" = draft ] || die "%s is not in draft, it is in '%s'" "$tc" "$d"
y=tc/draft/$tc.yaml
[ -z "$LIBRARY" ] || tools/library.sh mark "$y"
tools/yaml_check.sh "$y" || die 'correct these first: %s' "$y"
if yaml_filled "$y" open_questions; then
  say 'OPEN QUESTION:'; yaml_get "$y" open_questions | sed 's/^/  /'
  die 'not approved while a question is open. Ask the owner of the requirement, then empty the open_questions field'
fi
start=$(date +%s)
show() { printf '\n'; say "$1"; yaml_get "$y" "$2" | sed 's/^/  | /'; }
echo "===== $tc ($(yaml_get "$y" req))"
show 'REQUIREMENT' req_text; show 'EXPECTED RESULT' expected; show 'STIMULUS' stimulus; show 'CHECKER' checker
if yaml_filled "$y" technique; then
  show 'TECHNIQUE' technique; for t in $(tc_techniques "$y"); do printf '  |   (%s)\n' "$(tools/technique.sh when "$t")"; done
fi
if yaml_filled "$y" vp_test; then show 'TEST IN THE VP' vp_test; fi
if yaml_filled "$y" library; then show 'KNOWN FROM EARLIER PROJECTS' library; fi
if yaml_filled "$y" reject_note; then show 'EARLIER REJECT NOTE' reject_note; fi
printf '\n'; say 'Does the expected result come from this requirement, and is it complete? [y/n]'
read -r answer
case " $(local_text 'y yes') " in *" $(printf '%s' "${answer:-none}" | tr 'A-Z' 'a-z') "*) ;; *) echo; say 'Not approved, it stays in draft. To correct it: %s' "$y"; exit 1 ;; esac
yaml_set "$y" approved_by "$(person)"
yaml_set "$y" approval_date "$(now)"
csv_add log/time.csv 'date;tc;step;seconds' "$(now)" "$tc" approval "$(( $(date +%s) - start ))"

checker=$(yaml_get "$y" checker | one_line); reqs=$(req_ids "$y" | tr '\n' ' ')
if [ "$checker" = in_test ]; then target=approved
elif csv_read checker_locks.csv | cut -f1 | grep -q -x -F -- "$checker"; then target=approved
else target=waiting_checker; fi
tc_move "$tc" "$target" && echo "$tc -> $target"
if [ "$target" = waiting_checker ]; then
  case "$checker" in
    subscriber*|scoreboard*) say "  '%s' is not locked yet. When it is written, test it on its own: %s, then %s" "$checker" "/test-checker ${checker#* } ${reqs% }" "tools/checker_test.sh \"$checker\"" ;;
    *) say "  '%s' is not locked yet. Write it, verify it, then: %s" "$checker" "tools/lock.sh \"$checker\" \"<evidence note>\" <file>" ;;
  esac
fi
