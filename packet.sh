#!/usr/bin/env bash
# packet.sh [--no-auditor] <tc>: builds reviews/<tc>.md from the test case, the code and the logs.
#   Sections 1-6 are not written by a model. Section 7 lists the doubts of a model, it is not evidence.
. "$(dirname "$0")/tools/common.sh"
AUD=1; [ "${1:-}" = --no-auditor ] && { AUD=0; shift; }
[ $# -eq 1 ] || die 'Usage: %s' './packet.sh [--no-auditor] <tc>'
tc=$(tc_name "$1"); state=$(tc_find "$tc") || exit 1
[ "$state" = review ] || die '%s is not in review (%s)' "$tc" "$state"
y="tc/$state/$tc.yaml"; t="tests/generated/$tc.svh"; d="log/$tc"; p="reviews/$tc.md"
for f in "$t" "$d/info.txt" "$d/result.tsv"; do [ -f "$f" ] || die '%s does not exist, first run: %s' "$f" "./nightly.sh --rerun $tc"; done
info() { sed -n "s/^$1=//p" "$d/info.txt" | head -1; }
if [ "$(info test_sha)" != "$(sha "$t")" ] || [ "$(info yaml_sha)" != "$(sha "$y")" ]; then
  die 'the test or the test case has changed since the last run, first run: %s' "./nightly.sh --rerun $tc"
fi

ids=$(req_ids "$y"); tmp=$(mktemp -d) || exit 1; trap 'rm -rf "$tmp"' EXIT
calls "$t" > "$tmp/calls"
quote() { sed -e 's/\r$//' -e 's/^/> /'; }
figures() {  # <log> <1: this requirement and the approved checker, 0: names of the others>
  grep -a -o -E '(CHECKS_REQ|SCOREBOARD|SUBSCRIBER|NOT_MEASURED) .*' "$1" | tr -d '\r' |
    R=" $(printf '%s' "$ids" | tr '\n' ' ') " S="$source" awk -v mine="$2" '
      $1 == "CHECKS_REQ" || $1 == "NOT_MEASURED" { v = index(ENVIRON["R"], " " $2 " ") }
      $1 == "SCOREBOARD" || $1 == "SUBSCRIBER"   { v = ($2 == ENVIRON["S"]) }
      mine && v { print }
      !mine && !v && $1 == "CHECKS_REQ" { sub(/=.*/, "", $3); print $2 " " $3 }'
}

# ------------------------------------------------------------ Warnings -----
warn() { printf -- '- %s\n' "$*" >> "$tmp/warnings"; }
: > "$tmp/warnings"
source=$(checker_source "$y")
while IFS=$'\t' read -r seed result _ _ uvm_warn checks reason; do
  [ "$checks" -gt 0 ] 2>/dev/null || warn "Seed $seed: 0 checks"
  [ "$result" = PASS ] || warn "Seed $seed failed: $reason"
  [ "$uvm_warn" -gt 0 ] 2>/dev/null && warn "Seed $seed: UVM_WARNING=$uvm_warn, see $d/seed_$seed.log"
done < "$d/result.tsv"
while IFS=$'\t' read -r line cond call; do
  case "$call" in
    check_*)
      id=$(printf '%s' "$call" | sed -n 's/^check_[a-z_]* *( *"\([^"]*\)".*/\1/p')
      if [ -z "$id" ] && printf '%s' "$call" | grep -q -E '^check_[a-z_]* *\( *[A-Za-z_]'; then warn "Line $line: the Req ID comes from a table in the code: \`$call\`. Section 5 shows how often each requirement was checked"
      elif ! printf '%s' "$id" | grep -q -x -E "$REQ_PATTERN"; then warn "Check without a Req ID, line $line: \`$call\`"
      elif ! printf '%s\n' "$ids" | grep -q -x -F -- "$id"; then warn "Line $line checks another requirement: $id"; fi
      [ "$cond" = 1 ] && warn "Conditional check, line $line: it is skipped silently if the condition does not occur" ;;
    packets_o*) warn "Line $line: \`$call\` switches a packet check on or off. Did the test really open or close the interface at that moment?" ;;
    '`uvm_error'*|assert*) warn "Line $line: check outside the check_* tasks, it is not in the number of checks" ;;
  esac
done < "$tmp/calls"
awk -F'\t' '$3 ~ /^check_/ { v = 1 } END { exit !v }' "$tmp/calls" ||
  case "$(yaml_get "$y" checker)" in subscriber*) ;; *) warn "The test itself has no check, the result depends only on the approved checker" ;; esac
strip_comments "$t" code | grep -q -E 'urandom|randomize' || warn "No random value in the test: all seeds run the same scenario"
for s in "$d"/seed_*.log; do
  for r in $ids; do [ "$(req_count "$s" "$r" "$source")" -gt 0 ] || warn "$(basename "$s"): the approved checker ('$source') made no check for $r"; done
  as_utf8 "$s" | turkish > "$tmp/tr" && warn "$(basename "$s"): $(wc -l < "$tmp/tr") line(s) are not in English, the first is line $(head -1 "$tmp/tr" | cut -d: -f1). List them with: tools/lang_check.sh $s"
done
yaml_filled "$y" reject_note && warn "Earlier reject note: $(yaml_get "$y" reject_note | one_line)"
csv_read checker_locks.csv 2>/dev/null | awk -F'\t' -v a="$(yaml_get "$y" checker | one_line)" '$1 == a && $6 ~ /^NOT TESTED ON ITS OWN/ { f = 1 } END { exit !f }' &&
  warn "The approved checker was locked without a test of its own, see its evidence note in section 4"
while IFS= read -r line; do warn "$line"; done < <(tools/technique.sh remarks "$t")
left=$(lib_leftover "$y" "$t"); [ -z "$left" ] || warn "Value(s) of the library template that are not in this test case are still in the code: $left"
case "$(lib_short "$y")" in NEW*)
  warn "NEW: nothing like this requirement was seen before (library). The test is an own solution of its author, read it more closely than the others"
  grep -n -i '// *OWN SOLUTION *:' "$t" | tr -d '\r' | sed -E 's|^([0-9]+):.*OWN SOLUTION *: *|\1 |I' > "$tmp/own"
  while read -r line text; do warn "Line $line, own solution: ${text:0:200}"; done < "$tmp/own"
  [ -s "$tmp/own" ] || case "$(info author)" in 'by hand'*) ;; *) warn "The model did not mark its own solution in the code (// OWN SOLUTION:)" ;; esac ;;
esac
case "$(info rtl) $(info tb)" in *M*) warn "There are uncommitted changes in the RTL or the testbench (M in the revision), the run cannot be repeated" ;; esac
n=$(wc -l < "$tmp/warnings")

# --------------------------------------------------------------- Page ------
sections_1_6() {
  echo "# Review packet: $tc"; echo
  if [ "$n" -gt 0 ]; then echo "**WARNINGS ($n)**"; echo; cat "$tmp/warnings"; else echo "The script found no warning."; fi
  echo; echo "## 1. Identification"; echo; echo "| Field | Value |"; echo "| --- | --- |"
  echo "| Test case | $tc |"; echo "| Req ID | $(printf '%s' "$ids" | tr '\n' ' ') |"; echo "| Date of the run | $(info date) |"
  if yaml_filled "$y" vp_test; then
    case "$(vp_state "$y")" in
      OK) in_vp=', the VP lists the requirement there' ;; MISSING*) in_vp=', the VP does not list the requirement there yet' ;; UNKNOWN) in_vp=', not found in the VP' ;; *) in_vp='' ;; esac
    echo "| Test in the VP | $(yaml_get "$y" vp_test | one_line)$in_vp |"
  fi
  if yaml_filled "$y" library; then echo "| Library of earlier projects | $(lib_short "$y") |"; fi
  techniques=$(tools/technique.sh of "$t" full | paste -sd';' - | sed 's/;/; /g')
  [ -z "$techniques" ] || echo "| Technique | $techniques |"
  echo "| RTL revision | $(info rtl) |"; echo "| Testbench revision | $(info tb) |"; echo "| Simulator | $(info vsim) |"; echo "| Machine | $(info host) |"
  echo "| Test written by | $(info author), skill $(info skill) |"
  echo "| Expected result approved by | $(yaml_get "$y" approved_by), $(yaml_get "$y" approval_date) |"
  echo "| Test sha256 | \`$(sha "$t")\` |"; echo "| Test case sha256 | \`$(sha "$y")\` |"
  echo; echo "## 2. Requirement and expected result"; echo; echo "**Requirement**"; echo; yaml_get "$y" req_text | quote
  echo; echo "**Expected result**"; echo; yaml_get "$y" expected | quote
  echo; echo "## 3. Stimulus"; echo; echo "**Description in the test case**"; echo; yaml_get "$y" stimulus | quote
  echo; echo "**Calls in the code** ($t)"; echo; echo '```'
  awk -F'\t' '$3 !~ /^(check_|`uvm_error|assert)/ { printf "%5d  %s\n", $1, $3 }' "$tmp/calls"; echo '```'
  echo; echo "## 4. Checks"; echo; echo "Selected checker: \`$(yaml_get "$y" checker | one_line)\`"
  if [ "$source" != test ]; then
    csv_read checker_locks.csv 2>/dev/null | awk -F'\t' -v a="$(yaml_get "$y" checker | one_line)" '$1 == a { printf "Lock: %s, %s, %s, evidence: %s\n", $2, $4, $5, $6 }'
  fi
  echo; echo '```'; awk -F'\t' '$3 ~ /^(check_|`uvm_error|assert)/ { printf "%5d  %s\n", $1, $3 }' "$tmp/calls"; echo '```'
  echo; echo "## 5. Results"; echo; echo "| Seed | Result | UVM_ERROR | UVM_FATAL | UVM_WARNING | Checks | Log |"; echo "| --- | --- | --- | --- | --- | --- | --- |"
  awk -F'\t' -v d="$d" '{ printf "| %s | %s | %s | %s | %s | %s | %s/seed_%s.log |\n", $1, $2, $3, $4, $5, $6, d, $1 }' "$d/result.tsv"
  echo; echo "Figures from the log for this requirement and the approved checker ('$source'):"; echo; echo '```'
  for s in "$d"/seed_*.log; do figures "$s" 1 | sed "s/^/$(basename "$s" .log)  /"; done; echo '```'
  others=$(for s in "$d"/seed_*.log; do figures "$s" 0; done | sort -u | paste -sd, - | sed 's/,/, /g')
  [ -z "$others" ] || { echo; echo "Other requirements that were also checked in this test, see the log: $others"; }
  echo; echo "## 6. Warnings"; echo; if [ "$n" -gt 0 ]; then cat "$tmp/warnings"; else echo "None."; fi
}
sections_1_6 > "$tmp/page"

# ------------------------------------------------------------- Auditor -----
if [ "$AUD" = 1 ] && [ -f .opencode/agents/auditor.md ]; then
  ask="Audit the test below. Do not decide on acceptance or rejection, only list doubtful places with their line number. Answer in English.

$(sed -n '/^## 2\./,/^## 5\./p' "$tmp/page" | sed '$d')

Test code (with line numbers):
$(cat -n "$t" | tr -d '\r')"
  oc_ask auditor "$AI_TIMEOUT" "$ask" "$tmp/aud" "$tmp/aud_err" || printf 'The auditor did not answer (%s). The packet is still valid.\n' "$(tail -1 "$tmp/aud_err" | tr -d '\033' | cut -c1-120)" > "$tmp/aud"
  [ -s "$tmp/aud" ] || echo "The auditor gave an empty answer." > "$tmp/aud"
  if turkish < "$tmp/aud" > /dev/null; then echo "The answer of the auditor was not in English and was left out. Build the packet again: ./packet.sh $tc" > "$tmp/aud"; fi
else echo "The auditor was not run." > "$tmp/aud"; fi
{ echo; echo "## 7. Auditor notes"; echo; echo "**View of a model, not evidence.** Only a list of places to look at, not a basis for the decision."; echo
  tr -d '\033' < "$tmp/aud" | head -60 | quote; echo; } >> "$tmp/page"

# ------------------------------------------------------------ Checklist ----
seal=$(sed 's/[ \t\r]*$//' "$tmp/page" | sha256sum | cut -d' ' -f1)
mkdir -p reviews; [ -f "$p" ] && mv "$p" "log/archive/$tc.packet.$(date +%Y%m%d_%H%M%S).md" 2>/dev/null
{ cat "$tmp/page"
  echo "## 8. Checklist"; echo
  echo "Mark every item that is true with \`[x]\`. The test is accepted only if all items are marked."; echo
  echo "- [ ] The expected result comes from the requirement"
  echo "- [ ] The stimulus really creates the condition in the requirement"
  echo "- [ ] The check looks at the right signal or value at the right time"
  echo "- [ ] Boundary and error cases are covered"
  echo; echo "Reviewer notes:"; echo; echo "<!-- seal: $seal -->"
  echo; echo "## Appendix: test code"; echo; echo '```systemverilog'; cat -n "$t" | tr -d '\r'; echo '```'; } > "$p"
say '%s is ready, warnings: %s' "$p" "$n"
