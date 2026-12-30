#!/usr/bin/env bash
# accept.sh <tc> [minutes]: accepts the review packet -> independent_review
#   Refuses if the checklist is not complete, if the test or the test case changed after the packet, if sections 1-7 were
#   edited, or if the packet has text that is not in English. minutes: time spent on the review (optional, for the weekly figures).
. "$(dirname "$0")/tools/common.sh"
by_person
[ $# -ge 1 ] || die 'Usage: %s' './accept.sh <tc> [minutes]'
tc=$(tc_name "$1"); state=$(tc_find "$tc") || exit 1
[ "$state" = review ] || die '%s is not in review (%s)' "$tc" "$state"
y="tc/review/$tc.yaml"; t="tests/generated/$tc.svh"; p="reviews/$tc.md"
[ -f "$p" ] || die 'there is no packet, first run: %s' "./packet.sh $tc"
[ -f "$t" ] || die '%s does not exist' "$t"

list=$(sed -e 's/\r$//' "$p" | awk '/^## 8\. Checklist/ { on = 1 } on')
complete=1
for item in "The expected result comes from the requirement" "The stimulus really creates the condition in the requirement" \
            "The check looks at the right signal or value at the right time" "Boundary and error cases are covered"; do
  printf '%s\n' "$list" | grep -q -x -E -- "- \[[xX]\] $item *" || { say 'Not marked: %s' "$item"; complete=0; }
done
[ "$complete" = 1 ] || die 'the checklist is not complete: %s' "$p"

packet_sha() { sed -n "s/^| $1 sha256 | \`\([0-9a-f]*\)\` |.*/\1/p" "$p" | head -1; }
[ "$(packet_sha Test)" = "$(sha "$t")" ] || die 'the test has changed since the packet. A new packet is needed: %s' "./nightly.sh --rerun $tc"
[ "$(packet_sha 'Test case')" = "$(sha "$y")" ] || die 'the test case has changed since the packet. A new packet is needed: %s' "./nightly.sh --rerun $tc"
seal=$(sed -e 's/\r$//' "$p" | awk '/^## 8\. Checklist/ { exit } { print }' | sed 's/[ \t\r]*$//' | sha256sum | cut -d' ' -f1)
grep -q -F "<!-- seal: $seal -->" "$p" || die 'sections 1-7 of the packet were edited. New packet: %s' "./packet.sh $tc"
# The requirement text is copied from the requirement list and cannot be changed here
yaml_get "$y" req_text | sed -e 's/\r$//' -e 's/^/> /' > "$p.req"
text=$(sed -e 's/\r$//' "$p" | grep -v -x -F -f "$p.req" | turkish | head -5); rm -f "$p.req"
[ -z "$text" ] || { printf '%s\n' "$text"; die 'the packet has text that is not in English. Correct your notes, or build a new packet: %s' "./packet.sh $tc"; }

r=$(sed -n 's/^rtl=//p' "log/$tc/info.txt" 2>/dev/null); cur=$(svn_rev "$RTL_DIRS")
[ "$r" = "$cur" ] || say 'Note: the RTL revision has changed since the run (%s -> %s). The official run will run it again.' "$r" "$cur"
printf '\n## Decision\n\nACCEPTED: %s, %s\n' "$(person)" "$(now)" >> "$p"
csv_add log/accepted.csv 'date;tc;req;person;test_sha;yaml_sha;packet_sha' "$(now)" "$tc" "$(req_ids "$y" | tr '\n' ' ')" "$(person)" "$(sha "$t")" "$(sha "$y")" "$(sha "$p")"
[ -n "${2:-}" ] && csv_add log/time.csv 'date;tc;step;seconds' "$(now)" "$tc" review "$(( $2 * 60 ))"
tc_move "$tc" independent_review && echo "$tc -> independent_review"
tools/technique.sh used "$tc" accepted
case "$(sed -n 's/^author=//p' "log/$tc/info.txt" 2>/dev/null)" in *'by hand'*) say 'You wrote or corrected this test by hand. If there is a technique in it that the AI should know: %s' "/learn <what it is> $t" ;; esac
[ -z "$LIBRARY" ] || tools/library.sh add "$tc" || say 'WARNING: %s was not stored in the library. Try it again: %s' "$tc" "tools/library.sh add $tc"
