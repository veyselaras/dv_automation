#!/usr/bin/env bash
# run.sh: tries the scripts on this machine with a fake opencode and a fake make. Does not touch a real project.
#   bash selftest/run.sh          installs into a temporary folder, tries, deletes it
#   bash selftest/run.sh --keep   does not delete the folder, prints its path
PKG=$(cd "$(dirname "$0")/.." && pwd); G=$(mktemp -d) || exit 1
[ "${1:-}" = --keep ] || trap 'rm -rf "$G"' EXIT
export PATH="$PKG/selftest/fake:$PATH"; chmod +x "$PKG"/selftest/fake/*
unset FORCE_UI; passed=0; failed=0
ok()   { passed=$((passed + 1)); printf '  ok      %s\n' "$1"; }
bad()  { failed=$((failed + 1)); printf '  FAILED  %s\n' "$1"; [ -n "${2:-}" ] && printf '          %s\n' "$2"; }
state() { if [ -f "tc/$2/$1.yaml" ]; then ok "$1 -> $2"; else bad "$1 -> $2" "it is in: $(ls tc/*/"$1".yaml 2>/dev/null)"; fi; }
has()  { if grep -q -E -- "$2" "$1" 2>/dev/null; then ok "$3"; else bad "$3" "not in $1: $2"; fi; }
hasnt() { if grep -q -E -- "$2" "$1" 2>/dev/null; then bad "$3" "found in $1: $2"; else ok "$3"; fi; }
does() { local n=$1; shift; if "$@" > "$G/last" 2>&1 < /dev/null; then ok "$n"; else bad "$n" "$(tail -2 "$G/last")"; fi; }
refuses() { local n=$1 pattern=$2; shift 2; if "$@" > "$G/last" 2>&1 < /dev/null; then bad "$n" "it did not refuse"; elif grep -q -E -- "$pattern" "$G/last"; then ok "$n"; else bad "$n" "$(tail -2 "$G/last")"; fi; }
TR=0; [ -f "$PKG/tr/selftest_samples.tsv" ] && [ -f "$PKG/tr/words.txt" ] && TR=1
sample() { sed -n "s/^$1	//p" "$PKG/tr/selftest_samples.tsv"; }
WHO='A. Tester'; [ "$TR" = 1 ] && WHO=$(sample person)
REQ2='The counter shall expire after 10 cycles (T = 25 °C).'; [ "$TR" = 1 ] && REQ2=$(sample req_text)     # not English on purpose

new_project() {  # <folder>
  cp -r "$PKG/example_project" "$1"; bash "$PKG/tools/install.sh" "$1" > "$G/install.txt" 2>&1 || { cat "$G/install.txt"; exit 1; }
  cd "$1" || exit 1
  sed -i -e "s/^AI_RETRY_WAIT=.*/AI_RETRY_WAIT=0/" -e "s/^AI_RETRIES=.*/AI_RETRIES=2/" -e "s/^PERSON=.*/PERSON='$WHO'/" -e "s/^NIGHT_LIMIT=.*/NIGHT_LIMIT=50/" -e "s|^MODEL=.*|MODEL='fake/model'|" settings.sh
  sed 's/MODEL-SERVER/127.0.0.1/' opencode.example.json > opencode.json
}
P="$G/project"; new_project "$P"
printf 'ID;Text;DAL\n;Section 1;\nREQ-DEMO-001;The PERIOD register shall start at zero.;A\nREQ-DEMO-002;%s;B\nREQ-DEMO-005;Requirement without a test case.;C\n' "$REQ2" > list.csv
tc() {  # <name> <state> [checker] [open question] [reject note]
  printf "req: REQ-DEMO-001\nreq_text: |\n  The PERIOD register shall start at zero.\nstimulus: |\n  1. Write to PERIOD\nexpected: |\n  - PERIOD reads 0x5\nchecker: %s\nexample: example_irq_timing\nopen_questions: '%s'\napproved_by: '%s'\napproval_date: '%s'\nreject_note: '%s'\n" \
    "${3:-in_test}" "${4:-}" "$([ "$2" = draft ] || echo "$WHO")" "$([ "$2" = draft ] || echo 2026-01-01)" "${5:-}" > "tc/$2/$1.yaml"; }

echo "== Requirements and test cases"
does "split_reqs: the list is split" tools/split_reqs.sh list.csv ID Text
has req/REQ-DEMO-002.txt "$(printf '%s' "$REQ2" | cut -c1-12)" "the requirement text is written word for word"
does "draft.sh: a test case came out" tools/draft.sh REQ-DEMO-002
has tc/draft/tc_demo_002_01.yaml "$(printf '%s' "$REQ2" | cut -c1-12)" "the text the model changed is corrected from the list"
hasnt tc/draft/tc_demo_002_01.yaml 'approved_by: model' "the approval the model filled in is removed"
if [ -f log/fake_wrong_language.txt ]; then bad "the answer that goes to a file is asked in English"; else ok "the answer that goes to a file is asked in English"; fi
tc tc_y_bad draft; sed -i 's/start at zero/start at one/' tc/draft/tc_y_bad.yaml
refuses "yaml_check: caught a changed requirement text" 'not the same as the text' tools/yaml_check.sh tc/draft/tc_y_bad.yaml
tc tc_y_question draft in_test 'How long?'; refuses "approve: no approval while a question is open" 'a question is open' ./approve.sh tc_y_question
tc tc_y_good draft; refuses "approve: no approval without a yes" 'Not approved' ./approve.sh tc_y_good
echo y | ./approve.sh tc_y_good > "$G/last" 2>&1; state tc_y_good approved
tc tc_y_sb draft 'scoreboard timer_sb'; echo y | ./approve.sh tc_y_sb > "$G/last" 2>&1; state tc_y_sb waiting_checker
does "lock: the checker is locked" tools/lock.sh "scoreboard timer_sb" "review 12" tb/demo_env.svh; state tc_y_sb approved
rm -f tc/approved/*.yaml tc/draft/*.yaml

echo "== Nightly run"
for a in a_pass b_fail c_force d_zero e_nocompile f_missing h_nosummary i_otherreq j_othertest l_simerror m_pass2 n_pass3 o_pass4; do tc "tc_$a" approved; done
tc tc_s_deadsb approved 'scoreboard timer_sb'; tc tc_u_packet approved 'subscriber status_sub'; tc tc_v_onepacket approved 'subscriber status_sub'; tc tc_g_model approved; tc tc_k_byhand approved in_test '' 'WRITE BY HAND | R5 fake_check: trial'
./nightly.sh > "$G/nightly.txt" 2>&1
state tc_a_pass review; state tc_b_fail fail; state tc_c_force forbidden; state tc_d_zero fail; state tc_e_nocompile not_compiled
state tc_f_missing missing; state tc_g_model approved; state tc_h_nosummary fail; state tc_i_otherreq fail; state tc_j_othertest fail; state tc_s_deadsb fail; state tc_k_byhand approved; state tc_l_simerror fail; state tc_u_packet review; state tc_v_onepacket fail
has log/tc_v_onepacket/result.tsv 'never measured this for REQ-DEMO-001: period' "a test that saw one packet and never measured the period did not pass"
has log/summary.txt 'tc_b_fail: fail \| 2/3' "fail: the summary names the failing seed"
has log/tc_d_zero/result.tsv '0 checks' "0 checks did not pass"
has log/tc_i_otherreq/result.tsv 'made no check for REQ-DEMO-001' "a test that measured another requirement did not pass"
has log/tc_s_deadsb/result.tsv "'timer_sb'\) made no check for REQ-DEMO-001" "a test whose approved checker did not run did not pass"
has log/tc_j_othertest/result.tsv "the test in the log is 'old_test'" "caught that another test ran"
if ls log/tc_c_force/seed_* > /dev/null 2>&1; then bad "a test with force is not simulated"; else ok "a test with force is not simulated"; fi
has tests/generated_list.svh 'tc_a_pass' "good tests are in the list"; hasnt tests/generated_list.svh 'tc_e_nocompile' "a test that does not compile is not in the list"

echo "== Review packet, acceptance, independent review"
p=reviews/tc_a_pass.md
has $p '\| 1 \| PASS \| 0 \| 0 \| 0 \| 6 \|' "the packet has the results of the seeds"
has $p 'check_reg\("REQ-DEMO-001", ADDR_PERIOD, d\)' "a check that spans two lines is shown on one"
has reviews/tc_u_packet.md 'SUBSCRIBER status_sub packets=11' "the packet has the figures of the subscriber"
has reviews/tc_u_packet.md 'packets_off\("status_sub"\).*really' "warned about a test that switches the packet check off"
hasnt reviews/tc_u_packet.md 'has no check' "no needless warning for a subscriber test"
refuses "accept: refused a list that is not marked (not fooled by the [x] line of the auditor)" 'Not marked: The expected result' ./accept.sh tc_a_pass
sed -i 's/^- \[ \]/- [x]/' $p reviews/tc_m_pass2.md reviews/tc_n_pass3.md
does "accept: accepted a complete list" ./accept.sh tc_a_pass 12; state tc_a_pass independent_review
echo '// changed later' >> tests/generated/tc_m_pass2.svh; refuses "accept: refused a test that changed after the packet" 'test has changed since the packet' ./accept.sh tc_m_pass2
sed -i 's/| 1 | PASS | 0 |/| 1 | PASS | 1 |/' reviews/tc_n_pass3.md; refuses "accept: refused an edited packet" 'were edited' ./accept.sh tc_n_pass3
refuses "independent: refused the person who accepted" 'does not count as independent' tools/independent.sh tc_a_pass "$WHO" 'RVW-1'
does "independent: recorded another person" tools/independent.sh tc_a_pass 'B. Reviewer' 'RVW-1'; state tc_a_pass 'done'

echo "== Rejection"
refuses "reject: refused without an explanation" 'cannot be empty' ./reject.sh tc_o_pass4 R4 ''
refuses "reject: there is no R7" 'Unknown code' ./reject.sh tc_o_pass4 R7 x
does "reject: R4 recorded" ./reject.sh tc_o_pass4 R4 "the DUT's enable was not written; write it \"first\""; state tc_o_pass4 approved
has tc/approved/tc_o_pass4.yaml "reject_note: 'R4 wrong_stimulus: the DUT''s enable" "the explanation is in the test case"
if ls tests/rejected/tc_o_pass4.*.svh > /dev/null 2>&1 && [ ! -f tests/generated/tc_o_pass4.svh ]; then ok "the old test is kept"; else bad "the old test is kept"; fi
./nightly.sh tc_o_pass4 > "$G/last" 2>&1; state tc_o_pass4 review; has reviews/tc_o_pass4.md 'Earlier reject note: R4' "the earlier reject note is at the top of the packet"
./reject.sh tc_o_pass4 R5 "there is no check" > "$G/last" 2>&1; has tc/approved/tc_o_pass4.yaml "reject_note: 'WRITE BY HAND" "marked WRITE BY HAND at the second rejection"
./nightly.sh tc_o_pass4 > "$G/last" 2>&1; state tc_o_pass4 approved; has log/summary.txt "not given to the AI" "a WRITE BY HAND test did not go to the AI"
./reject.sh tc_n_pass3 R1 "wrong value" > "$G/last" 2>&1; state tc_n_pass3 draft; has tc/draft/tc_n_pass3.yaml "^approved_by: ''" "the approval is removed after R1"
./reject.sh tc_m_pass2 R8 "checker" > "$G/last" 2>&1; state tc_m_pass2 waiting_checker

echo "== Scanner of the VIP folder"
mkdir -p "$G/vip"; printf 'virtual class base_item extends uvm_sequence_item;\n  local time t0;\n  extern function time get_start_time();\nendclass\n' > "$G/vip/base.svh"
printf 'package p;\nclass status_txn #(int W = 8,\n   type T = bit) extends base_item;\n  `uvm_object_utils(status_txn)\n  rand byte payload[]; // comment\n  constraint c { payload.size() < 9; }\n  function void f(); int hidden; endfunction : f\nendclass\nendpackage\n' > "$G/vip/p.sv"
printf 'class old_sub extends uvm_subscriber #(status_txn);\n  function void write(status_txn t); if (t.get_start_time() > 5) return; endfunction\nendclass\n' > "$G/old_sub.svh"
does "scan_vip: it ran" tools/scan_vip.sh "$G/vip" "$G/old_sub.svh"; cp "$G/last" "$G/vip.txt"
has "$G/vip.txt" 'rand byte payload\[\]' "found a field"; has "$G/vip.txt" 'function time get_start_time' "found the time function of the parent class"
has "$G/vip.txt" 'old_sub.svh:2:.*get_start_time' "found the line that uses it today"; hasnt "$G/vip.txt" 'hidden|t0' "local variables and local members are not listed"

echo "== Protection"
printf 'class x;\n  task scenario();\n    packet_watchdog::registry["status_sub"].deactivate();\n  endtask\nendclass\n' > "$G/x.svh"
refuses "check: caught a test that silences the packet watchdog" "FORBIDDEN.*interferes with a checker" ./check.sh "$G/x.svh"
rm -f tc/approved/*.yaml; tc tc_p_intruder approved; ./nightly.sh > "$G/last" 2>&1; state tc_p_intruder forbidden; has log/tc_p_intruder/unauthorized.txt 'rtl/demo_timer.sv' "caught a model that wrote into the RTL, the run stopped"
tc tc_r_license approved; ./nightly.sh > "$G/last" 2>&1; state tc_r_license approved; has log/summary.txt 'STOPPED: no license' "a missing license is not a failing test"
echo '// touched' >> tb/demo_env.svh; ./nightly.sh > "$G/last" 2>&1; has log/summary.txt 'STOPPED: a locked file' "the run did not start after a locked checker changed"
cp settings.sh "$G/settings"; sed -i 's/^OPENCODE=.*/OPENCODE=.\/old_oc/' settings.sh; printf '#!/bin/sh\necho 1.17.5\n' > old_oc; chmod +x old_oc
tools/lock.sh "scoreboard timer_sb" "again" tb/demo_env.svh > /dev/null; ./nightly.sh > "$G/last" 2>&1; has log/summary.txt 'V1 ignores them' "did not start with OpenCode V1"
cp "$G/settings" settings.sh; rm -f old_oc

echo "== Reports"
tools/trace.sh > "$G/last" 2>&1; has log/trace.csv '"REQ-DEMO-005";"";"NO TEST CASE"' "trace: requirement without a test case"; has log/trace.csv 'tc_a_pass";"done".*3/3 passed.*B. Reviewer' "trace: finished line"
tools/weekly.sh > "$G/week" 2>&1; has "$G/week" 'Reject rate +: 80% \(4/5\)' "weekly: reject rate"; has "$G/week" 'Compiled at first try +: 9[0-9]%' "weekly: compile rate"; has log/rejected.csv '"fake/model";"[0-9]+-[0-9a-f]+";"1";"review"' "the reject record has the model and the skill version"

echo "== Language"
keys() {  # message formats used by the scripts
  grep -hoE "(^|[^-A-Za-z_\"'])(say|die|why|note|E|W|show) (\"([^\"\\\\]|\\\\.)*\"|'[^']*')" ./*.sh tools/*.sh | sed -E "s/^[^A-Za-z]?(say|die|why|note|E|W|show) .//; s/.\$//" | grep -v '^[$]'
  printf '%s\n' ERROR WARNING 'no data' '%s is not in any tc folder' '%s is in more than one tc folder, delete the extra one' '%s changed. Affected test cases:%s' '%s is no longer in the list. Affected test cases:%s' \
    'a definition row of the RS that is quoted in a test case has changed. Affected test cases:%s'
}
holders() { grep -oE '%[sd]' <<< "$1" | tr -d '\n'; }
if [ "$TR" = 1 ]; then
  n=0; while IFS= read -r k; do
    t=$(K="$k" awk -F'\t' '$1 == ENVIRON["K"] { print $2; exit }' tr/messages.tsv)
    [ -n "$t" ] && [ "$(holders "$k")" = "$(holders "$t")" ] || { bad "translation of a screen message" "$k"; n=$((n + 1)); }
  done < <(keys | sort -u)
  [ "$n" = 0 ] && ok "all $(keys | sort -u | wc -l) screen messages have a translation"
  rm -f tc/approved/*.yaml; for a in trletters trascii trlog trmissing audtr; do tc "tc_x_$a" approved; done; ./nightly.sh > "$G/last" 2>&1
  state tc_x_trletters forbidden; has log/tc_x_trletters/check.txt 'Turkish text' "caught a comment with Turkish letters"
  has log/fake_compile.txt 'LANGUAGE ERROR in tests/generated/tc_x_trletters' "compile.sh tells the model about the language"; state tc_x_trascii forbidden
  state tc_x_trmissing missing; has log/summary.txt 'tc_x_trmissing: missing \| see log/' "a model answer that is not in English is not copied into the summary"
  state tc_x_audtr review; hasnt reviews/tc_x_audtr.md "$(sample comment_ascii)" "an auditor answer that is not in English is left out"
  state tc_x_trlog review; has reviews/tc_x_trlog.md 'seed_1.log: 1 line\(s\) are not in English' "warned about a log line that is not in English"
  does "lang_check: accepted the names of people and the requirement text" tools/lang_check.sh tc checker_locks.csv log/accepted.csv
  refuses "lang_check: found the log line" 'seed_1.log: 1 line' tools/lang_check.sh log/tc_x_trlog
  tc tc_y_tr draft; sed -i "s/^  - PERIOD.*/  - $(sample expected)/" tc/draft/tc_y_tr.yaml; refuses "yaml_check: caught a field that is not in English" "'expected' is not in English" tools/yaml_check.sh tc/draft/tc_y_tr.yaml; rm -f tc/draft/tc_y_tr.yaml
  refuses "reject: refused an explanation that is not in English" 'write it in English' ./reject.sh tc_x_audtr R4 "$(sample reject_note)"
  refuses "lock: refused a note that is not in English" 'write it in English' tools/lock.sh "scoreboard timer_sb" "$(sample lock_note)" tb/demo_env.svh
  sed "1i // $(sample comment_letters)" tb/demo_sva.sv > tb/tr_sva.sv; refuses "lock: refused a file that is not in English" 'must be in English' tools/lock.sh "sva a_irq" "review 13" tb/tr_sva.sv; rm -f tb/tr_sva.sv
  sed -i -e 's/^- \[ \]/- [x]/' -e "s/^Reviewer notes:.*/Reviewer notes: $(sample packet_note)/" reviews/tc_x_audtr.md; refuses "accept: refused a note that is not in English" 'not in English' ./accept.sh tc_x_audtr
  sed -i "s/^Reviewer notes:.*/Reviewer notes: looked at the waveform/" reviews/tc_x_audtr.md; does "accept: accepted it with an English note" ./accept.sh tc_x_audtr
  FORCE_UI=1 ./reject.sh > "$G/last" 2>&1; has "$G/last" "$(awk -F'\t' '$1 == "Usage: %s" { sub(/ .*/, "", $2); print $2 }' tr/messages.tsv)" "on the screen the messages are translated"
  has tr/ozet.txt 'tc_x_trlog: review' "the translated summary is written"
  rm -rf log/tc_x_trlog log/archive/tc_x_trlog* reviews/tc_x_trlog.md tc/*/tc_x_trlog.yaml log/tc_x_trmissing tests/generated/tc_x_tr*.svh      # the Turkish written on purpose
  does "no Turkish text in any file the flow wrote" tools/lang_check.sh tc tests prompt tb reviews log checker_locks.csv .opencode AGENTS.md
else echo "  skipped: tr/ is missing"; fi
rm -rf tr; rm -f tc/approved/*.yaml; tc tc_z_pass approved; FORCE_UI=1 ./nightly.sh > "$G/last" 2>&1; state tc_z_pass review; has "$G/last" 'finished' "it also runs without the tr folder, with English messages"

echo "== RS and VP"
new_project "$G/vp"
does "split_reqs: the RS is read, with a title and headings above the requirements" tools/split_reqs.sh rs.csv ID Text
has req/rows.tsv 'STATUS: address 0x8' "the interface and register rows are kept"
does "split_vp: the VP is read and compared" tools/split_vp.sh vp.csv Test Requirement
has vp/gaps.csv '"NOT IN VP";"REQ-DEMO-004"' "found a requirement that the VP does not have"; has vp/gaps.csv '"NOT IN RS";"REQ-DEMO-060".*maybe REQ-DEMO-006' "found an ID that is not in the RS, with a suggestion"
has vp/gaps.csv '"TEXT DIFFERS";"REQ-DEMO-003".*RS: .*within 2 clock.* / VP: .*within 3 clock' "found an old requirement text in the VP"; has vp/gaps.csv '"NO REQUIREMENT";"";"Power-up"' "found a test without a requirement"
has vp/map.tsv 'Register defaults.REQ-DEMO-008' "an empty test cell belongs to the test above"; has vp/map.tsv 'Register access.REQ-DEMO-008' "'REQ-DEMO-001, 008' is read as two IDs"; has vp/map.tsv 'Timer interrupt.REQ-DEMO-003' "'REQ_DEMO_003' is recognized"
hasnt vp/tests.tsv 'Register tests' "a heading is not a test"; has vp/Timer_interrupt.txt '^Expected result: irq becomes 1 within 3' "the text of a VP test is kept word for word"
printf 'Req,Step\n"Reset, all",\nREQ-DEMO-001..003,"read ""PERIOD"""\n' > odd.csv; bash prompt/convert_template.sh odd.csv simple.csv 2> "$G/last"; has "$G/last" 'rows read: 3, written: 1' "convert_template: a list with another layout is converted"
sed -e 's/60;/06;/' vp.csv > vp_b.csv; tools/split_vp.sh vp_b.csv Test Requirement > "$G/last"; has "$G/last" 'vp_b.csv replaces vp.csv' "a new version of the VP replaces the old one"; hasnt vp/gaps.csv 'REQ-DEMO-06' "the corrected ID is no longer in the list"
tools/draft.sh --show-tc REQ-DEMO-003 > "$G/last"; has "$G/last" 'listed under: Timer interrupt' "the model sees the test of the VP"; has "$G/last" 'RS row 6: irq: output' "the model sees the definition of the signal in the RS"
rm -f tc/draft/*.yaml; does "draft: a requirement that the VP does not have" tools/draft.sh REQ-DEMO-004
y=tc/draft/tc_demo_004_01.yaml; has $y '^  \[RS row 9\] CTRL: address 0x0' "the RS row that the test case names is copied into it"; has "$G/last" 'WARNING tc_demo_004_01: the test is new in the VP' "a new test for the VP is reported"
sed -i "s/^NO_TEST=''/NO_TEST='^Method: Analysis'/" settings.sh; tools/split_vp.sh --compare > "$G/last"; hasnt vp/gaps.csv 'NOT IN VP";"REQ-DEMO-009' "a requirement that is verified by analysis is not missing in the VP"
tools/draft.sh --not-in-vp > "$G/last" 2>&1; if [ "$(ls tc/draft | wc -l)" = 3 ]; then ok "draft --not-in-vp: only the 3 requirements that the VP does not have"; else bad "draft --not-in-vp: only the 3 requirements that the VP does not have" "$(ls tc/draft | tr '\n' ' ')"; fi
sed "s/^vp_test: .*/vp_test: 'Register tests'/" $y > tc/draft/tc_v_name.yaml; refuses "yaml_check: caught a test that the VP does not have" "the VP has no test 'Register tests'" tools/yaml_check.sh tc/draft/tc_v_name.yaml
sed 's/RS row 9)/RS row 99)/' $y > tc/draft/tc_v_name.yaml; refuses "yaml_check: caught an RS row that does not exist" "there is no 'RS row 99'" tools/yaml_check.sh tc/draft/tc_v_name.yaml; rm -f tc/draft/tc_v_name.yaml
sed 's/bit 1 = IRQ_EN/bit 2 = IRQ_EN/' rs.csv > rs_b.csv; tools/split_reqs.sh rs_b.csv ID Text > "$G/last"; has "$G/last" 'definition row of the RS.*tc_demo_004_01' "a changed register row names the test cases that use it"
refuses "yaml_check: caught the old text of the register row" "the text of 'RS row 9' in req_text is no longer in the RS" tools/yaml_check.sh $y; tools/draft.sh --text tc_demo_004_01 > "$G/last"; has $y '^  \[RS row 9\].*bit 2 = IRQ_EN' "draft --text writes the new text"
echo y | ./approve.sh tc_demo_004_01 > "$G/last" 2>&1; tools/trace.sh > "$G/last" 2>&1; has vp/update.csv '"Address error";"REQ-DEMO-004";"new test"' "trace: rows to add to the VP"; has log/trace.csv '"REQ-DEMO-005";"NOT IN THE VP"' "trace: a requirement that the VP does not have"
tools/draft.sh --review-vp Register_defaults > "$G/last" 2>&1; has vp/review.csv '"Register defaults";"REQ-DEMO-001";"PARTIAL"' "review-vp: the answer is recorded"; has "$G/last" 'no valid answer for REQ-DEMO-008' "review-vp: a requirement without an answer is reported"; hasnt vp/review.csv 'REQ-DEMO-099' "review-vp: an ID that is not under the test is not recorded"
rm -f tc/*/*.yaml; tc tc_v_pass approved; sed -i "s/^stimulus:/vp_test: 'Timer expiry'\nstimulus:/" tc/approved/tc_v_pass.yaml; tools/draft.sh --text tc_v_pass > /dev/null; ./nightly.sh > "$G/last" 2>&1; has reviews/tc_v_pass.md 'Test in the VP \| Timer expiry, the VP does not list the requirement there yet' "the packet has the test of the VP"
rm -rf req vp; tools/split_reqs.sh rs.csv ID Text > /dev/null; tools/split_vp.sh simple.csv Test Requirement > "$G/last"; has vp/map.tsv 'Reset, all.REQ-DEMO-002' "'REQ-DEMO-001..003' is read as a range"; has vp/gaps.csv '"EXPANDED".*REQ-DEMO-001 REQ-DEMO-002 REQ-DEMO-003' "and it is listed for a look"
printf 'Req;Tests\nREQ-DEMO-004;"tc_reset\ntc_defaults"\n' > by_req.csv; tools/split_vp.sh by_req.csv Tests Req > "$G/last"; has vp/map.tsv 'tc_defaults.REQ-DEMO-004' "a cell with several tests is read"
rm -rf req vp; printf 'ID,Text\r\nREQ-DEMO-001,"first line\nsecond, 5 \261 1"\r\n' > cp.csv; tools/split_reqs.sh cp.csv ID Text > "$G/last"; if [ "$(cat req/REQ-DEMO-001.txt)" = "$(printf 'first line\nsecond, 5 \302\261 1')" ]; then ok "a list with commas, Windows encoding and a line break in a cell"; else bad "a list with commas, Windows encoding and a line break in a cell" "$(cat req/REQ-DEMO-001.txt)"; fi
printf 'ID\tText\r\nREQ-DEMO-002\ttext; with, all\r\n' | iconv -f UTF-8 -t UTF-16 > u16.txt; tools/split_reqs.sh u16.txt ID Text > "$G/last"; has req/REQ-DEMO-002.txt '^text; with, all$' "a list saved as Unicode text (UTF-16, tabs)"
rm -rf req vp; printf 'ID;Text;Type\nREQ-DEMO-001;1. Interfaces;Heading\nREQ-DEMO-002;The irq shall be 1.;Requirement\n' > typed.csv; tools/split_reqs.sh typed.csv ID Text "Type=Requirement" > "$G/last"; if [ "$(cd req && ls ./*.txt)" = ./REQ-DEMO-002.txt ]; then ok "a heading that has an ID is not a requirement"; else bad "a heading that has an ID is not a requirement" "$(ls req)"; fi
rm -rf req vp; printf 'Requirements\n[REQ-DEMO-001] The irq shall be 1.\nREQ-DEMO-002:\302\240The timer shall stop.\n' > one.csv; tools/split_reqs.sh one.csv 1 1 > "$G/last"; if [ "$(cat req/REQ-DEMO-00[12].txt)" = "$(printf 'The irq shall be 1.\nThe timer shall stop.')" ]; then ok "ID and text in one cell"; else bad "ID and text in one cell" "$(cat req/*.txt)"; fi
echo "== Documents and sources of the VIP"
H="$G/vip_home"; mkdir -p "$H/docs/html" "$H/src" "$H/examples/basic"; echo '%PDF' > "$H/docs/timer_vip.pdf"; echo x > "$H/docs/old.chm"
printf '<html><head><title>API</title><style>p { x }</style></head><body><!-- a <b>comment</b> -->\n<h2>tvip_master_write</h2><p>Single write &amp; its response. The field\n<b>resp</b> is valid when <i>start()</i> returns.</p><script>if (a<b) hidden_word();</script><pre>  wr.addr = 4;\n  wr.start(sqr);</pre></body></html>\n' > "$H/docs/html/api.html"
printf 'class tvip_base extends uvm_sequence_item;\n  int id;\nendclass\nclass tvip_master_write extends tvip_base;\n  rand bit [31:0] addr;\n  rand bit [31:0] data;\n  bit resp;\n  extern function realtime get_start_time();\nendclass\n' > "$H/src/tvip.svh"
printf '  task body();\n    // tvip_master_write in a comment\n    tvip_master_write wr = tvip_master_write::type_id::create("wr");\n  endtask\n' > "$H/examples/basic/seq.svh"
tools/vip.sh find write > "$G/last"; has "$G/last" 'VIP_DIRS in settings.sh is empty' "without a VIP folder the model is told that there is nothing"
sed -i "s|^VIP_DIRS=.*|VIP_DIRS='$H'|" settings.sh; does "vip.sh index: PDF, HTML and sources" tools/vip.sh index; has "$G/last" 'Documents: 2, not readable: 0. Source files: 2' "all of them were read"; has "$G/last" 'NOT READ, save them as PDF: .*old.chm' "a format it cannot read is named"
tools/vip.sh index > "$G/last"; hasnt "$G/last" 'pages' "a second run converts nothing"; echo '%PDF 2' > "$H/docs/timer_vip.pdf"; touch -d '2001-01-01' "$H/docs/timer_vip.pdf"; tools/vip.sh index > "$G/last"; has "$G/last" 'timer_vip.txt: 9 pages' "a changed document is converted again, also with an older date"
tools/vip.sh find single write > "$G/last"; has "$G/last" 'timer_vip.txt:[0-9]+  page 3, "2.1 Starting a single write", 2 of 2 words' "vip.sh find: the page of the PDF"; hasnt "$G/last" 'timer_vip.txt:[0-9]+  page 2' "the table of contents is not a result"
tools/vip.sh find write agent > "$G/last"; if [ "$(grep -n '  page 3, ' "$G/last" | head -1 | cut -d: -f1)" -lt "$(grep -n '  page 9, ' "$G/last" | head -1 | cut -d: -f1)" ]; then ok "the index at the end comes after the page itself"; else bad "the index at the end comes after the page itself" "$(head -5 "$G/last")"; fi
hasnt vip_text/doc/timer_vip.txt 'Made-up' "header and footer of the pages are left out"
has "$G/last" 'page api.html \(API\), "tvip_master_write"' "the section of the HTML page"; has "$G/last" 'src/tvip.svh:4: class tvip_master_write' "the definition in the source"; has "$G/last" 'examples/basic/seq.svh:3: ' "the line in the example, not the comment"
has vip_text/doc/docs_html_html.txt '^  wr.start\(sqr\);$' "code in the HTML keeps its lines"; hasnt vip_text/doc/docs_html_html.txt 'hidden_word|comment|p \{ x' "scripts, styles and comments are left out"; has vip_text/doc/timer_vip.txt 'The field resp holds' "joined letters of the PDF are separated"
# A manual in HTML with a menu on each page, one with a folder for each page, and pages that only a browser can show
M=$(for n in 1 2 3 4 5 6 7 8 9; do printf '<LI><A HREF="p%s.htm">Topic %s</A>' "$n" "$n"; done); mkdir -p "$H/docs/ug" "$H/docs/app"
for n in 1 2 3 4 5 6 7 8 9; do printf '<HTML><HEAD><TITLE>Timer VIP guide</TITLE></HEAD><BODY><UL>%s</UL><H1>Topic %s</H1><P>Text number %s.</P>%s<P>Made-up vendor</P></BODY></HTML>\n' "$M" "$n" "$n" \
  "$([ $n = 4 ] && printf '<P>Start tvip&#95;single&#8203;_read to read. The field r\351sp is valid later.</P><PRE># not a heading\nif (a &lt; b &amp;&amp; c) x();</PRE>')" > "$H/docs/ug/p$n.htm"
  printf '<html><head><title>App</title></head><body><div>Loading...</div><script src="a.js"></script></body></html>' > "$H/docs/app/p$n.html"; done
for n in install polling limits; do mkdir -p "$H/docs/site/$n"; printf '<html><body><h1>About %s</h1><p>The page on %s of the made-up timer.</p></body></html>' "$n" "$n" > "$H/docs/site/$n/index.html"; done
tools/vip.sh index > "$G/last"; has "$G/last" 'JavaScript.*docs/app' "HTML pages without text are reported"; has "$G/last" 'docs_ug_html.txt: 9 pages' "HTML in capital letters and in an old encoding"; has "$G/last" 'docs_site_html.txt: 3 pages' "a folder for each page becomes one document"
tools/vip.sh find tvip_single_read > "$G/last"; has "$G/last" 'page p4.htm \(Timer VIP guide\), "Topic 4", 1 of 1 words' "special characters do not break a name"; has vip_text/doc/docs_ug_html.txt '^if \(a < b && c\) x\(\);$' "signs in the code of an HTML page"
tools/vip.sh find topic > "$G/last"; if [ "$(grep -c 'page p1.htm' "$G/last")" = 1 ]; then ok "the menu on each page is not a result"; else bad "the menu on each page is not a result" "$(head -4 "$G/last")"; fi
tools/vip.sh find polling > "$G/last"; has "$G/last" 'page polling/index.html, "About polling"' "the page is named with its folder"
tools/vip.sh find write response > "$G/last"; if sed -n 2p "$G/last" | grep -q api.html; then ok "HTML comes before the PDF if both have it"; else bad "HTML comes before the PDF if both have it" "$(sed -n 2,3p "$G/last")"; fi
tools/vip.sh class tvip_master_write > "$G/last"; has "$G/last" 'extends: tvip_base' "vip.sh class: parent class"; has "$G/last" 'get_start_time' "vip.sh class: functions"
tools/install.sh --permissions > "$G/last"; tools/install.sh --permissions > "$G/last"; if [ "$(grep -c 'external_directory.*vip_home/\*.*allow } # VIP_DIRS' .opencode/agents/drafter.md)" = 1 ]; then ok "install --permissions: the VIP folder is open for reading"; else bad "install --permissions: the VIP folder is open for reading" "$(grep external .opencode/agents/drafter.md)"; fi
cp settings.sh "$G/settings"; ln -s "$H" "$G/vip_link"; sed -i "s|^VIP_DIRS=.*|VIP_DIRS='$G/vip_link'|" settings.sh; tools/install.sh --permissions > "$G/last"
if [ "$(grep -c -E 'external_directory.*(vip_home|vip_link)/\*.*allow } # VIP_DIRS' .opencode/agents/drafter.md)" = 2 ]; then ok "install --permissions: a folder that is a link gets both paths"; else bad "install --permissions: a folder that is a link gets both paths" "$(grep external .opencode/agents/drafter.md)"; fi
sed -i "s|^VIP_DIRS=.*|VIP_DIRS='rtl'|" settings.sh; tools/install.sh --permissions > "$G/last" 2>&1; has "$G/last" 'VIP_DIRS must not contain the RTL' "install --permissions: the RTL is not opened as a VIP folder"; hasnt .opencode/agents/drafter.md '# VIP_DIRS' "folders that are no longer set are closed again"; refuses "vip.sh: the RTL is not made searchable" 'must not contain the RTL' tools/vip.sh index; cp "$G/settings" settings.sh
echo "== Nothing goes to a model outside"
sed -i 's/"share": "disabled",//' opencode.json; tools/draft.sh --show-tc REQ-DEMO-003 > "$G/last" 2>&1; has "$G/last" '^STOP: sharing' "no text of the RS while sharing is open"; hasnt "$G/last" 'irq' "the text is really not printed"
sed 's|http://MODEL-SERVER:8000|https://api.example.com|' opencode.example.json > opencode.json; refuses "draft: did not start with a model outside" 'api.example.com.*not a private one' tools/draft.sh REQ-DEMO-002
sed -e 's/MODEL-SERVER/127.0.0.1/' -e '/"policies"/,/\]/d' -e 's/"update": "disable",/"update": "disable"/' opencode.example.json > opencode.json; ./nightly.sh > "$G/last" 2>&1; has log/summary.txt 'STOPPED: models on the internet are not closed' "nightly: did not start while models on the internet are allowed"
tools/split_reqs.sh rs.csv ID Text > /dev/null; tools/vip.sh find single write > "$G/last"; has "$G/last" '^STOP' "no VIP document either"
for a in vp.csv rs.csv; do if tools/split_vp.sh $a | grep -q '^STOP'; then ok "no preview of $a either"; else bad "no preview of $a either"; fi; done

echo; echo "Result: $passed ok, $failed FAILED ($(bash --version | head -1 | sed 's/.*version \([0-9.]*\).*/bash \1/'), $(awk -W version 2>&1 < /dev/null | head -1 | cut -c1-30))"
[ "${1:-}" = --keep ] && echo "Folder: $P"
[ "$failed" = 0 ]
