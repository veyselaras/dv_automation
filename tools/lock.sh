#!/usr/bin/env bash
# lock.sh "<checker>" "<evidence note in English>" <file...>
#   Locks a checker: writes its sha256 to checker_locks.csv and moves the test cases that wait for it to approved.
#   <checker>: exactly as in the checker field of the test case, e.g. "sva a_irq" or "scoreboard timer_sb".
#   For the common layer and the wrapper: common
#   Evidence note: how you know that the checker works (review number, cases tried by hand...).
#   A scoreboard or subscriber needs a passed test of its own first (tools/checker_test.sh), of exactly this file.
# lock.sh --untested "<checker>" "<why it cannot be tested on its own, and what was done instead>" <file...>
# lock.sh --check
#   Has a locked file changed? nightly.sh calls this at the start of every run.
. "$(dirname "$0")/common.sh"
LOCKS=checker_locks.csv
HEADER='checker;file;sha256;date;person;evidence'

if [ "${1:-}" = --check ]; then
  bad=0
  while IFS=$'\t' read -r name file digest _; do
    if [ ! -f "$file" ]; then say 'LOCK BROKEN: %s does not exist (%s)' "$file" "$name"; bad=1
    elif [ "$(sha "$file")" != "$digest" ]; then say 'LOCK BROKEN: %s has changed since it was locked (%s)' "$file" "$name"; bad=1; fi
  done < <(csv_read "$LOCKS")
  exit "$bad"
fi

untested=0; [ "${1:-}" != --untested ] || { untested=1; shift; }
by_person
[ $# -ge 3 ] || die 'Usage: %s' 'tools/lock.sh [--untested] "<checker>" "<evidence note in English>" <file...>'
name=$(printf '%s' "$1" | one_line); evidence=$2; shift 2
printf '%s' "$name" | grep -q -x -E 'common|(scoreboard|sva|subscriber) [A-Za-z0-9_]+' || die "invalid checker '%s'. Use: common, scoreboard <name>, sva <name>, subscriber <name>" "$name"
[ -n "${evidence// /}" ] || die 'the evidence note cannot be empty'
need_english "$evidence"
for f in "$@"; do
  [ -f "$f" ] || die '%s does not exist' "$f"
  text=$(as_utf8 "$f" | turkish | head -5)
  [ -z "$text" ] || { printf '%s\n' "$text"; die 'a locked file is evidence and must be in English: %s. If a word is a name in the design, add it to LANG_ALLOW in settings.sh' "$f"; }
done
case "$name" in
  scoreboard*|subscriber*)
    if [ "$untested" = 1 ]; then evidence="NOT TESTED ON ITS OWN: $evidence"; else
      result="checker_tests/${name#* }.result.md"; tested=0
      grep -q '^| Result | PASS' "$result" 2>/dev/null || die 'there is no passed test of this checker. First: %s. If it cannot be tested on its own: %s' "tools/checker_test.sh \"$name\"" "tools/lock.sh --untested \"$name\" \"<reason>\" $*"
      while read -r digest f; do
        [ "$(sha "$f" 2>/dev/null)" = "$digest" ] || die '%s has changed since the checker was tested. Test it again: %s' "$f" "tools/checker_test.sh \"$name\""
        case " $* " in *" $f "*) tested=1 ;; esac
      done < <(sed -n '/^## Checksums/,$p' "$result" | grep -E '^[0-9a-f]{64}  ')
      [ "$tested" = 1 ] || die 'the class that was tested is not in %s, see the end of %s' "$*" "$result"
      evidence="$evidence; tested on its own: $(sed -n 's/^| Result | PASS, \(.*\) as expected |/\1/p' "$result"), $result"
    fi ;;
  *) [ "$untested" = 0 ] || die 'only for a scoreboard or a subscriber: %s' '--untested' ;;
esac
for f in "$@"; do
  if [ -f "$LOCKS" ]; then      # another checker in the same file keeps its lock if the file has not changed since then
    N="$name" F="$f" D="$(sha "$f")" S="\"$CSV_SEP\"" awk '{ n = split($0, a, ENVIRON["S"]); sub(/^[^"]*"/, "", a[1]) }
      n < 3 || a[2] != ENVIRON["F"] || (a[1] != ENVIRON["N"] && a[3] == ENVIRON["D"]) { print; next } a[1] != ENVIRON["N"] { print a[1] > "/dev/stderr" }' "$LOCKS" > "$LOCKS.new" 2> "$LOCKS.gone"
    while IFS= read -r o; do say 'NOTE: %s has changed, so the lock of %s in it is gone. Lock it again, too' "$f" "$o"; done < "$LOCKS.gone"
    mv "$LOCKS.new" "$LOCKS"; rm -f "$LOCKS.gone"
  fi
  csv_add "$LOCKS" "$HEADER" "$name" "$f" "$(sha "$f")" "$(now)" "$(person)" "$evidence"
  say 'locked: %s (%s)' "$f" "$name"
done
for y in tc/waiting_checker/*.yaml; do
  [ -f "$y" ] || continue
  if [ "$(yaml_get "$y" checker | one_line)" = "$name" ]; then
    tc=$(tc_name "$y"); tc_move "$tc" approved && echo "$tc -> approved"
  fi
done
