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
  sed -i -e "s/^AI_RETRY_WAIT=.*/AI_RETRY_WAIT=0/" -e "s/^AI_RETRIES=.*/AI_RETRIES=2/" -e "s/^PERSON=.*/PERSON='$WHO'/" -e "s/^NIGHT_LIMIT=.*/NIGHT_LIMIT=50/" -e "s/^MIN_FREE_MB=[0-9]*/MIN_FREE_MB=1/" -e "s|^MODEL=.*|MODEL='fake/model'|" settings.sh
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
does "lock: the checker is locked" tools/lock.sh --untested "scoreboard timer_sb" "review 12" tb/demo_env.svh; state tc_y_sb approved
tools/lock.sh --untested "subscriber other_sub" "review 13" tb/demo_env.svh > "$G/last"; has checker_locks.csv '"scoreboard timer_sb";"tb/demo_env.svh"' "lock: two checkers in one file are both locked"
cp tb/demo_env.svh "$G/env"; echo '// changed' >> tb/demo_env.svh; tools/lock.sh --untested "subscriber other_sub" "review 14" tb/demo_env.svh > "$G/last"; has "$G/last" 'the lock of scoreboard timer_sb in it is gone' "lock: after a change the other checker has to be locked again"
cp "$G/env" tb/demo_env.svh; rm -f checker_locks.csv; tools/lock.sh --untested "scoreboard timer_sb" "review 12" tb/demo_env.svh > /dev/null
rm -f tc/approved/*.yaml tc/draft/*.yaml

echo "== Test of a checker on its own"
LOCKED=$(cat checker_locks.csv); printf 'The status interface shall send the packet A5 01 with a period of 2 us (+/-5%%).\n' > req/REQ-DEMO-006.txt
rm -f checker_tests/draft/*.cases; C="subscriber status_sub"; ct() { echo "${2:-y}" | tools/checker_test.sh "${1:-$C}"; }
refuses "lock: refused a checker without a test of its own" 'no passed test of this checker' tools/lock.sh "$C" "review 20" tb/demo_env.svh
refuses "no list of cases yet: names the command that drafts it" '/test-checker status_sub' tools/checker_test.sh "$C"
tools/checker_test.sh --form status_sub REQ-DEMO-006 > "$G/last"; has "$G/last" 'period of 2 us' "the model gets the requirement"; has "$G/last" 'packet: <items in hexadecimal>' "and the format of the list"; hasnt "$G/last" 'read: ADDR_X' "only the kind of steps this checker needs"
cases() {  # <time of the late packet> <expectation>
  printf 'checker: %s\nrequirements: REQ-DEMO-006\n\ncase: inside both limits\nreq: REQ-DEMO-006\nexpect: quiet\nwhy: 1.9 us to 2.1 us\npacket: A5 01 | after 2.09 us | lasts 0.1 us\npacket: A5 01 | after 1.91 us | lasts 0.1 us\n\ncase: just above the limit\nreq: REQ-DEMO-006\nexpect: %s\npacket: A5 01 | after 2.09 us | lasts 0.1 us\npacket: A5 01 | after %s | lasts 0.1 us\n' "$C" "$2" "$1"
  printf '\ncase: just below the limit\nreq: REQ-DEMO-006\nexpect: error\npacket: A5 01 | after 2.09 us | lasts 0.1 us\npacket: A5 01 | after 1.89 us | lasts 0.1 us\n\ncase: stops coming\nreq: REQ-DEMO-006\nexpect: error\npacket: A5 01 | after 2.09 us | lasts 0.1 us\nwait: 10 us\n'; }
D=checker_tests/draft/status_sub.cases; O=checker_tests/status_sub.result.md
cases 1.91us error > "$D"; ct > "$G/last" 2>&1; has "$G/last" 'send the same, but one expects an error' "two cases that contradict each other are refused"
cases 2.11 error > "$D"; ct > "$G/last" 2>&1; has "$G/last" 'line 15: a packet is written as' "a time without a unit is refused"
cases '9 us' error > "$D"; ct "$C" n > "$G/last" 2>&1; has "$G/last" 'limit 2.1 us .*no error case just outside' "the limits are worked out from the text: a list that does not try them is reported"; has "$G/last" 'Not approved' "nothing runs without the approval of a person"
echo y | OPENCODE_SESSION_ID=ses_1 tools/checker_test.sh "$C" > "$G/last" 2>&1; has "$G/last" 'a person decides this, not a model' "a model cannot approve the list itself"
cases '2.11 us' error > "$D"; ct > "$G/last" 2>&1; hasnt "$G/last" WARNING "a complete list has no warning"; has "$G/last" 'like 1, but: packet 2: after 1.91 -> 2.11 us' "the difference from the right sequence is shown"
has "$O" 'Result \| PASS, 4 of 4 cases' "a checker that notices everything passes"; has checker_tests/status_sub.log '^## Test of the checker status_sub on its own, the design takes no part' "its log says that this is no test of the design"; has checker_tests/status_sub.cases '^approved_by: ' "the approval is in the list"; [ ! -f "$D" ] && [ ! -f tests/generated/ct_status_sub.svh ] && ok "the draft and the test are gone" || bad "the draft and the test are gone"
does "lock: accepted after the test" tools/lock.sh "$C" "review 20" tb/demo_env.svh; has checker_locks.csv 'review 20; tested on its own: 4 of 4 cases' "the lock names the test"
cp tb/demo_env.svh "$G/env"; echo '// changed' >> tb/demo_env.svh; refuses "lock: refused a file that is not the one that was tested" 'has changed since the checker was tested' tools/lock.sh "$C" "review 21" tb/demo_env.svh; cp "$G/env" tb/demo_env.svh
echo deaf > log/fake_checker; tools/checker_test.sh "$C" > "$G/last" 2>&1 < /dev/null; has "$G/last" 'list was approved by' "an approved list is not asked again"; has "$G/last" 'MISSED +just above the limit' "a checker that misses one limit fails"; refuses "and cannot be locked" 'no passed test' tools/lock.sh "$C" "review 22" tb/demo_env.svh
echo noisy > log/fake_checker; tools/checker_test.sh "$C" > "$G/last" 2>&1 < /dev/null; has "$G/last" 'FALSE ALARM inside both limits' "a checker that reports an error for a right sequence fails"
echo other > log/fake_checker; tools/checker_test.sh "$C" > "$G/last" 2>&1 < /dev/null; has "$G/last" 'NOT PROVEN just above the limit' "an error for another requirement is no proof"; rm -f log/fake_checker
sed -i 's/2.11 us/2.12 us/' checker_tests/status_sub.cases; tools/checker_test.sh "$C" > "$G/last" 2>&1 < /dev/null; has "$G/last" 'Not approved' "a list that was changed after the approval needs a new one"
printf '%s\n' "$LOCKED" > checker_locks.csv; rm -f req/REQ-DEMO-006.txt

echo "== Nightly run"
for a in a_pass b_fail c_force d_zero e_nocompile f_missing h_nosummary i_otherreq j_othertest l_simerror m_pass2 n_pass3 o_pass4; do tc "tc_$a" approved; done
tc tc_s_deadsb approved 'scoreboard timer_sb'; tc tc_u_packet approved 'subscriber status_sub'; tc tc_v_onepacket approved 'subscriber status_sub'; tc tc_g_model approved; tc tc_k_byhand approved in_test '' 'WRITE BY HAND | R5 fake_check: trial'
./nightly.sh > "$G/nightly.txt" 2>&1
state tc_a_pass review; state tc_b_fail fail; state tc_c_force forbidden; state tc_d_zero fail; state tc_e_nocompile not_compiled
state tc_f_missing missing; state tc_g_model approved; state tc_h_nosummary fail; state tc_i_otherreq fail; state tc_j_othertest fail; state tc_s_deadsb fail; state tc_k_byhand approved; state tc_l_simerror fail; state tc_u_packet review; state tc_v_onepacket fail
has log/tc_v_onepacket/result.tsv 'never measured this for REQ-DEMO-001: period' "a test that saw one packet and never measured the period did not pass"
has log/summary.txt '[0-9]+ failing test\(s\) in [0-9]+ group' "the summary has the failing tests in groups"
tools/triage.sh > "$G/last"; has "$G/last" 'tests: tc_b_fail tc_d_zero' "the same first error is one group"; has log/groups.csv '"tc_h_nosummary";' "a crash is a group of its own"
refuses "decide: refused an unknown class" 'unknown class' tools/triage.sh decide tc_b_fail bug "x"
does "decide: the decision of a person is stored" tools/triage.sh decide tc_b_fail rtl "Reset value is wrong, DR-1"
tools/triage.sh > "$G/last"; has "$G/last" 'earlier decision on this error, .*: rtl, Reset value is wrong, DR-1' "and shown when the error comes again"; state tc_b_fail fail
tools/fail_digest.sh tc_d_zero > "$G/last"; has "$G/last" 'same first error in other tests: tc_b_fail' "the model learns which tests fail for the same reason"; has "$G/last" 'same message can have another cause' "and that an earlier decision is only a hint"
mkdir "$G/logs"; i=0; for c in i2c_sub i2c_sub uart_sub; do i=$((i + 1)); printf '# UVM_INFO @ 0: reporter [RNTST] Running test old_%s...\n# UVM_WARNING tb/x_sub.svh(9) @ 5: uvm_test_top.env.%s [uvm_test_top.env.%s] late start\n# UVM_ERROR tb/x_sub.svh(84) @ %s000: uvm_test_top.env.%s [uvm_test_top.env.%s] period is %s us, limit 2.10 us\n# --- UVM Report Summary ---\n# UVM_ERROR :    1\n# UVM_FATAL :    0\n' "$i" "$c" "$c" "$i" "$c" "$c" "$i.31" > "$G/logs/$i.log"; done
grep -v 'UVM_ERROR tb' "$G/logs/1.log" | sed 's/old_1/old_4/; s/ERROR :    1/ERROR :    0/' > "$G/logs/4.log"
tools/triage.sh "$G/logs" > "$G/last"; has "$G/last" '4 log\(s\): 1 without an error, 3 with an error in 2 group' "logs of an existing regression, get_full_name() as ID: grouped by component and text"
has "$G/last" 'uvm_test_top.env.i2c_sub \(x_sub.svh\)' "the component is named"; hasnt "$G/last" 'late start' "warnings are left out"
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
for c in "./approve.sh tc_a_pass" "./accept.sh tc_a_pass 1" "./reject.sh tc_a_pass R4 x" "tools/independent.sh tc_a_pass X RVW-1" "tools/triage.sh decide tc_b_fail rtl x" "tools/technique.sh approve" "tools/technique.sh forget x y"; do
  if OPENCODE_SESSION_ID=ses_1 bash $c > "$G/last" 2>&1 < /dev/null || ! grep -q 'a person decides this, not a model' "$G/last"; then bad "no decision from the shell of a model: $c" "$(tail -1 "$G/last")"; else ok "no decision from the shell of a model: ${c%% *}"; fi; done
if OPENCODE_SESSION_ID=ses_1 bash tools/lock.sh --untested "scoreboard timer_sb" "review 12" tb/demo_env.svh > "$G/last" 2>&1 || ! grep -q 'a person decides this' "$G/last"; then bad "no lock from the shell of a model"; else ok "no lock from the shell of a model"; fi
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
tools/lock.sh --untested "scoreboard timer_sb" "again" tb/demo_env.svh > /dev/null; ./nightly.sh > "$G/last" 2>&1; has log/summary.txt 'V1 ignores them' "did not start with OpenCode V1"
cp "$G/settings" settings.sh; rm -f old_oc

echo "== Requirement IDs in the logs"
l=log/tc_a_pass/seed_1.log; has $l '^## Requirements: REQ-DEMO-001$' "a log says at its beginning which requirement it is about"; has $l '^##   REQ-DEMO-001: The PERIOD register shall start at zero' "with its text"
has $l '^## Result      : PASS$' "and at its end the result"; has $l '^##   checked: REQ-DEMO-001 by test, 6 check\(s\), 0 failed$' "and which requirement was checked, how often and by whom"
has log/tc_i_otherreq/seed_1.log '^##   checked: REQ-DEMO-002 by test, 6 check\(s\), 0 failed \(not the subject' "a requirement that is not the subject of the test case is marked"
tools/req_log.sh > "$G/last" 2>&1; has log/req_log.csv '"REQ-DEMO-001";"log/tc_a_pass/seed_1.log";"tc_a_pass";"1";"test";"6";"0";"PASS";"[0-9]+";"-";"yes";"counter"' "req_log: which log checked which requirement"
has log/req_log.csv '"REQ-DEMO-005";"NO LOG"' "req_log: a requirement that no log checks"; has "$G/last" 'Failed check of REQ-DEMO-001: log/tc_b_fail/seed_2.log:[0-9]+' "req_log: names the line of a failed check"
hasnt log/req_log.csv 'ct_status_sub' "req_log: the test of a checker does not count as a test of the design"
tools/req_log.sh REQ-DEMO-001 > "$G/last" 2>&1; has "$G/last" 'tc_a_pass +log/tc_a_pass/seed_3.log:[0-9]+ +6 check' "req_log: the logs of one requirement"
mkdir "$G/old"; o() { printf '# UVM_INFO @ 0: reporter [RNTST] Running test old_%s...\n# Sv_Seed = 77\n%b# --- UVM Report Summary ---\n# UVM_ERROR :    %s\n# UVM_FATAL :    0\n' "$1" "$2" "$3" > "$G/old/$1.log"; }
U='tb/x.svh(9) @ 5: uvm_test_top.env.sub [uvm_test_top.env.sub]'; o named "# UVM_INFO $U REQ-DEMO-002 data ok\\n# UVM_INFO $U REQ-DEMO-002 data ok\\n" 0; o wrong "# UVM_INFO $U [REQ-DEMO-002] PASS a\\n# UVM_ERROR $U [REQ-DEMO-002] FAIL b\\n" 1; o silent "# UVM_INFO $U data ok\\n" 0
o cut "# UVM_INFO tb/dv_common/dv_counter.svh(31) @ 5: reporter [DV_COUNT] FIRST_CHECK REQ-DEMO-002 uvm_test_top.env.sub\\n" 0
tools/req_log.sh "$G/old" > "$G/last" 2>&1; has log/req_log_other.csv 'named.log";"old_named";"77";"uvm_test_top.env.sub";"2";"0";"PASS";.*"messages"' "req_log: logs of an existing regression, counted by the messages that name a requirement"
has log/req_log_other.csv 'wrong.log";.*;"2";"1";"FAIL"' "req_log: with the failed one"; has log/req_log_other.csv 'cut.log";.*"1 or more"' "req_log: a log without totals does not claim a number"; has "$G/last" 'do not name any requirement: 1, for example: .*silent.log' "req_log: a log without a requirement is reported"
cat > tb/old_sub.svh <<'END'
class old_sub extends uvm_subscriber #(int);
  function void write(int t);
    `uvm_info(get_full_name(), "received", UVM_LOW)
    if (t !== 5) `uvm_error(get_full_name(), "value wrong")
    // REQ-DEMO-002
    if (t > 9) begin
      `uvm_error(get_full_name(), $sformatf("too large: %0d, max %0d", t, 9))
    end
    else
      n_ok++;
    case (t) 7: `uvm_error(get_full_name(), "seven") endcase
  endfunction
endclass
END
cp tb/old_sub.svh "$G/old_sub.keep"; L=code_drafts/old_sub.ids
refuses "req_ids: names the command that makes the list" '/add-req-ids tb/old_sub.svh' tools/req_ids.sh tb/old_sub.svh
tools/req_ids.sh --list tb/old_sub.svh REQ-DEMO-001 > "$G/last" 2>&1; has $L '^4: \? \| error \| if t !== 5 \| "value wrong"' "req_ids: the list has every message with its condition"; has $L '^7: REQ-DEMO-002 \| error \| if t > 9' "req_ids: an ID in a comment next to it is found"
sed -i -e 's/^3: ?/3: -/' -e 's/^4: ?/4: REQ-DEMO-009/' $L; refuses "req_ids: refused an ID that is not in the list of requirements" 'req/REQ-DEMO-009.txt does not exist' tools/req_ids.sh tb/old_sub.svh
sed -i -e 's/^4: REQ-DEMO-009/4: REQ-DEMO-001, REQ-DEMO-002/' $L; echo n | tools/req_ids.sh tb/old_sub.svh > "$G/last" 2>&1; has "$G/last" 'Not decided yet .*lines: 11' "req_ids: a line that is not decided is shown"; if cmp -s tb/old_sub.svh "$G/old_sub.keep"; then ok "req_ids: without a yes nothing changes"; else bad "req_ids: without a yes nothing changes"; fi
echo y | OPENCODE_SESSION_ID=ses_1 tools/req_ids.sh tb/old_sub.svh > "$G/last" 2>&1; has "$G/last" 'a person decides this, not a model' "req_ids: a model cannot confirm the list itself"
echo y | tools/req_ids.sh tb/old_sub.svh > "$G/last" 2>&1; has tb/old_sub.svh '    if \(t !== 5\) `req_error\("REQ-DEMO-001 REQ-DEMO-002", get_full_name\(\), "value wrong"\) else `req_passed\("REQ-DEMO-001 REQ-DEMO-002"\)$' "req_ids: the message has the ID, the passed check is counted"
has tb/old_sub.svh '^      begin `req_passed\("REQ-DEMO-002"\) n_ok\+\+; end$' "req_ids: also in front of a statement that is there"; has tb/old_sub.svh '`uvm_info\(get_full_name\(\), "received", UVM_LOW\)' "req_ids: other messages stay"; has "$G/last" 'dv_counter::report' "req_ids: says what is missing in the base test"
sed -e '/^`include "req_macros.svh"$/d' -e 's/`req_error("[^"]*", /`uvm_error(/' -e 's/ else `req_passed("[^"]*")$//' -e 's/^      begin `req_passed("[^"]*") \(.*\) end$/      \1/' tb/old_sub.svh > "$G/back"; if cmp -s "$G/back" "$G/old_sub.keep"; then ok "req_ids: nothing else was changed"; else bad "req_ids: nothing else was changed"; fi
rm -f tb/old_sub.svh

echo "== Reports"
tools/trace.sh > "$G/last" 2>&1; has log/trace.csv '"REQ-DEMO-005";"";"NO TEST CASE"' "trace: requirement without a test case"; has log/trace.csv 'tc_a_pass";"done".*3/3 passed.*B. Reviewer' "trace: finished line"; has log/trace.csv 'tc_a_pass";"done".*"log/tc_a_pass/seed_1.log \(6 checks\), log/tc_a_pass/seed_2.log \(6 checks\)' "trace: names the logs"
mkdir "$G/bin"; printf '#!/bin/sh\necho 1234\n' > "$G/bin/svnversion"; printf '#!/bin/sh\necho "URL: svn://server/trunk"\n' > "$G/bin/svn"; chmod +x "$G/bin/svn" "$G/bin/svnversion"
PATH="$G/bin:$PATH" tools/official_run.sh 1 2 > "$G/last" 2>&1; o=$(ls -d official/*_r1234 2>/dev/null | tail -1); has "$o/environment.txt" '^variables_from_dv_env=' "official run: the environment"; has "$o/results.csv" '"tc_a_pass";"REQ-DEMO-001 ";"2";"PASS"' "official run: the results"; has "$o/req_log.csv" '"REQ-DEMO-001";"official/[^"]*/tc_a_pass_2.log";"tc_a_pass";"2";"test";"6";"0";"PASS"' "official run: which log checked which requirement, next to the logs"; has "$o/sha256.txt" 'req_log.csv' "official run: with its checksum"
tools/weekly.sh > "$G/week" 2>&1; has "$G/week" 'Reject rate +: 80% \(4/5\)' "weekly: reject rate"; has "$G/week" 'Compiled at first try +: 9[0-9]%' "weekly: compile rate"; has log/rejected.csv '"fake/model";"[0-9]+-[0-9a-f]+";"1";"review"' "the reject record has the model and the skill version"

echo "== Language"
keys() {  # message formats used by the scripts
  grep -hoE "(^|[^-A-Za-z_\"'])(say|die|why|note|E|W|show|title|text|yes_no) (\"([^\"\\\\]|\\\\.)*\"|'[^']*')" ./*.sh tools/*.sh | sed -E "s/^[^A-Za-z]?(say|die|why|note|E|W|show|title|text|yes_no) .//; s/.\$//" | grep -v '^[$]'
  grep -hoE "(ask|ask_command) (\"[^\"]*\"|'[^']*'|[^ \"']+) '[^']*'" tools/setup.sh | sed -E "s/^.* '([^']*)'\$/\1/"
  printf '%s\n' ERROR WARNING 'no data' 'n no' '%s is not in any tc folder' '%s is in more than one tc folder, delete the extra one' '%s changed. Affected test cases:%s' '%s is no longer in the list. Affected test cases:%s' \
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
  refuses "lock: refused a note that is not in English" 'write it in English' tools/lock.sh --untested "scoreboard timer_sb" "$(sample lock_note)" tb/demo_env.svh
  sed "1i // $(sample comment_letters)" tb/demo_sva.sv > tb/tr_sva.sv; refuses "lock: refused a file that is not in English" 'must be in English' tools/lock.sh "sva a_irq" "review 13" tb/tr_sva.sv; rm -f tb/tr_sva.sv
  sed -i -e 's/^- \[ \]/- [x]/' -e "s/^Reviewer notes:.*/Reviewer notes: $(sample packet_note)/" reviews/tc_x_audtr.md; refuses "accept: refused a note that is not in English" 'not in English' ./accept.sh tc_x_audtr
  sed -i "s/^Reviewer notes:.*/Reviewer notes: looked at the waveform/" reviews/tc_x_audtr.md; does "accept: accepted it with an English note" ./accept.sh tc_x_audtr
  FORCE_UI=1 ./reject.sh > "$G/last" 2>&1; has "$G/last" "$(awk -F'\t' '$1 == "Usage: %s" { sub(/ .*/, "", $2); print $2 }' tr/messages.tsv)" "on the screen the messages are translated"
  has tr/ozet.txt 'tc_x_trlog: review' "the translated summary is written"
  rm -rf log/tc_x_trlog log/archive/tc_x_trlog* reviews/tc_x_trlog.md tc/*/tc_x_trlog.yaml log/tc_x_trmissing tests/generated/tc_x_tr*.svh      # the Turkish written on purpose
  does "no Turkish text in any file the flow wrote" tools/lang_check.sh tc tests prompt tb reviews log checker_locks.csv .opencode AGENTS.md
  does "and none in the scripts" tools/lang_check.sh tools approve.sh accept.sh reject.sh nightly.sh check.sh compile.sh packet.sh settings.sh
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
printf 'ID;Text\r\nREQ-DEMO-001;\320\335\336\360\375\376 \304\326\334\307\344\366\374\347 25 \260C\r\n' > w1254.csv; tools/split_reqs.sh w1254.csv ID Text > "$G/last"; if [ "$(cat req/REQ-DEMO-001.txt)" = "$(printf '\304\236\304\260\305\236\304\237\304\261\305\237 \303\204\303\226\303\234\303\207\303\244\303\266\303\274\303\247 25 \302\260C')" ]; then ok "the letters of Windows-1254, without its table in iconv (Rocky, RHEL)"; else bad "the letters of Windows-1254, without its table in iconv (Rocky, RHEL)" "$(cat req/REQ-DEMO-001.txt)"; fi
printf 'module m; // %b\nendmodule\n' 's\0375f\0375rlan\0375yor' > "$G/old1254.sv"; tools/lang_check.sh "$G/old1254.sv" > "$G/last" 2>&1; has "$G/last" 'line 1' "an old file in this encoding is not missed by the language check"
printf 'ID;Text\nREQ-DEMO-001;x\201y\n' > broken.csv; refuses "a byte that is no character: refused, not cut off" 'encoding is not clear' tools/split_reqs.sh broken.csv ID Text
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
echo "== Library of earlier projects"
LIBT="$G/library"
lib_project() {  # <name> <ID prefix> <frequency> <bit of EN> <more rows>: a project with an I2C interface
  new_project "$G/$1"; rm -f tc/draft/*.yaml; sed -i -e "s|^LIBRARY=''|LIBRARY='$LIBT'|" -e "s|^PROJECT=''|PROJECT='$1'|" settings.sh
  printf "ID;Text;DAL\n;2. Registers;\n;CTRL: address 0x0, bit $4 = EN;\n;3. I2C interface;\n$2-01;The I2C master shall generate SCL with a frequency of $3 kHz.;B\n$2-02;When CTRL.EN is 1 and a NACK is received, the I2C master shall generate a STOP condition.;B\n$2-03;The I2C master shall release SDA and SCL during reset.;B\n$5" > i2c.csv
  tools/split_reqs.sh i2c.csv ID Text > "$G/split"; }
lib_run() {  # <req...>: draft, approve, night, accept
  tools/draft.sh "$@" > "$G/draft" 2>&1; for y in tc/draft/*.yaml; do echo y | ./approve.sh "$(basename "$y" .yaml)" > /dev/null 2>&1; done
  ./nightly.sh > "$G/night" 2>&1; for y in tc/review/*.yaml; do y=$(basename "$y" .yaml); sed -i 's/^- \[ \]/- [x]/' "reviews/$y.md"; ./accept.sh "$y" > "$G/accept" 2>&1; done; }
lib_project PROJ_A REQ-A 100 0 ''; has "$G/split" 'The library is empty' "an empty library is no problem"
lib_run REQ-A-01 REQ-A-02 REQ-A-03; has "$G/accept" 'Stored in the library: tc_a_03_01 as i2c/003' "accept: the test is stored in the library"; hasnt tests/generated/tc_a_01_01.svh 'Library' "no remark in the code while there is nothing to compare with"
lib_project PROJ_B REQ-B 400 0 'REQ-B-04;The LED shall blink with 2 Hz in maintenance mode.;B\n'
has "$G/split" 'i2c: 4, closest version i2c_1 \(seen in PROJ_A\). Same: 2, other values: 1, similar: 0, new: 1' "split_reqs: the interface and its closest version are recognized"; has req/library.csv '"REQ-B-01";"i2c";"other values";"i2c/001".*"100 -> 400 khz"' "the list says what is different"
lib_run REQ-B-01; has log/fake_draft.txt 'old -> new: 100 -> 400 khz' "the model sees the accepted test case and the difference"; has "$(ls tc/*/tc_b_01_01.yaml)" "library: 'i2c/001 other values: 100 -> 400 khz \| template PROJ_A__REQ-A-01/tc_a_01_01" "the test case names its template"
has log/fake_request.txt 'log/tc_b_01_01/template.svh' "the model gets the accepted test as a template"; has log/tc_b_01_01/template.svh 'class tc_a_01_01' "it is the test of the other project"
sed -e '/^approved_by/s/.*/approved_by: /' -e '/^approval_date/s/.*/approval_date: /' -e "s/^expected: .*/expected: 'SCL has 100 kHz'/" "$(ls tc/*/tc_b_01_01.yaml)" > tc/draft/tc_b_01_09.yaml; tools/yaml_check.sh tc/draft/tc_b_01_09.yaml > "$G/last"; has "$G/last" 'not in this requirement: 100' "yaml_check: a value of the old project that stayed"; rm -f tc/draft/*.yaml
lib_run REQ-B-04; has "$G/draft" 'REQ-B-04: NEW, not like any requirement seen before' "draft: a requirement that is not like the others is reported"; has "$G/night" 'tc_b_04_01: NEW, nothing like this' "the summary of the night says it, too"
has tests/generated/tc_b_04_01.svh '^// Library   : NEW, not like any requirement seen before \(closest: ' "a comment in the code says that the requirement is new"; has log/fake_request.txt 'NEW REQUIREMENT' "the model is told to go its own way"
has reviews/tc_b_04_01.md '^- NEW: nothing like this' "the packet warns about it"; has reviews/tc_b_04_01.md 'Line [0-9]+, own solution: there is no example' "the packet lists the places where the model chose its own way"
lib_run REQ-B-02 REQ-B-03
lib_project PROJ_C REQ-C 400 0 'REQ-C-04;The LED shall blink with 2 Hz in maintenance mode.;B\n'; has "$G/split" 'i2c: 4, this is version i2c_2 \(seen in PROJ_B\)' "an interface version that was seen before is recognized"
lib_run REQ-C-03; has "$G/draft" 'REQ-C-03: the test cases come from the library \(i2c/003, same text\), without the model' "seen twice: the test case comes from the library"; has log/tc_c_03_01/info.txt 'author=library i2c/003 \(test of PROJ_B__REQ-B-03, written by fake/model\)' "and its test, too"
if [ "$(grep -c -v auditor log/fake_calls.txt)" = 1 ]; then ok "no model was asked for it (only: does it answer)"; else bad "no model was asked for it (only: does it answer)" "$(tr '\n' ' ' < log/fake_calls.txt)"; fi; has tests/generated/tc_c_03_01.svh 'check_reg\("REQ-C-03"' "the test has the Req ID of this project"; hasnt tests/generated/tc_c_03_01.svh 'REQ-B|tc_b_' "and nothing of the other project"
lib_project PROJ_D REQ-D 400 3 ''; lib_run REQ-D-02; hasnt "$G/draft" 'without the model' "the same text with another register definition goes to the model"; has "$(ls tc/*/tc_d_02_01.yaml)" 'same text, other definitions around it' "and it is said"; has log/fake_draft.txt 'then: CTRL: address 0x0, bit 0 = EN' "the model sees the old definition"
./reject.sh tc_d_02_01 R4 "the enable bit was not written" > "$G/last" 2>&1; has "$G/last" 'Taken out of the library: tc_d_02_01' "reject: the test is no longer a template"; ./nightly.sh > "$G/last" 2>&1; has log/fake_request.txt '^- R4 wrong_stimulus: the enable bit was not written' "the model is told which mistakes were made before"
lib_project PROJ_OLD REQ-O 50 0 ''; printf 'Test;Requirement;Step\nI2C clock;REQ-O-01;Measure SCL for 100 periods\n' > oldvp.csv; tools/split_vp.sh oldvp.csv Test Requirement > /dev/null; mkdir -p old; echo '// I2C clock: old test' > old/i2c_clk.sv; sed -i "s|^OLD_TESTS=''|OLD_TESTS='old'|" settings.sh; tools/library.sh remember > "$G/last"; has "$G/last" 'Remembered: 3 requirement\(s\), 0 accepted test\(s\), VP text or old test for 1 more' "remember: a project from before this package"
lib_project PROJ_E REQ-E 50 0 ''; tools/library.sh match REQ-E-01 > "$G/last"; has "$G/last" 'Measure SCL for 100 periods' "its VP text is shown for the same requirement"; has "$G/last" 'old_i2c_clk.sv' "and its old test"
tools/library.sh show i2c > "$G/last"; has "$G/last" 'i2c/[0-9]+ \(1x, i2c_[0-9]\): 100 -> 50 khz' "show: what is different between the versions"; tools/library.sh rename i2c_2 i2c_fast > /dev/null; tools/library.sh > "$G/last"; has "$G/last" 'i2c_fast +4 +PROJ_B' "rename: a version gets your own name"
mkdir -p "$G/before/tb"; printf 'Req;Description\nSYS_I2C_1;The I2C master shall generate SCL with a frequency of 400 kHz.\nSYS_I2C_2;The I2C master shall wait 5 us between two transfers.\n' > "$G/before/rs.csv"; printf 'Name;Covers;Steps\nGap test;SYS_I2C_2;Measure the gap between two transfers\n' > "$G/before/vp.csv"; echo '// SYS_I2C_2' > "$G/before/tb/gap.sv"
OLD_REQ_PATTERN='SYS_[A-Z0-9_]+' tools/library.sh import BEFORE "$G/before/rs.csv" Req Description "$G/before/vp.csv" Name Covers "$G/before/tb" > "$G/last" 2>&1; has "$G/last" 'Remembered: 2 requirement\(s\), 0 accepted test\(s\), VP text or old test for 1 more' "import: an old project without this package, from its RS and VP"
if ls "$LIBT"/i2c/*/BEFORE__SYS_I2C_2/old_gap.sv > /dev/null 2>&1 && grep -q 'Measure the gap' "$LIBT"/i2c/*/BEFORE__SYS_I2C_2/old_vp.txt && [ ! -e req/SYS_I2C_1.txt ]; then ok "its VP text and old test are kept, this project is not touched"; else bad "its VP text and old test are kept, this project is not touched"; fi
refuses "import: a wrong column name is reported" "no row with the columns 'Req' and 'Nope'" tools/library.sh import BEFORE2 "$G/before/rs.csv" Req Nope
v=$(tools/library.sh compare | sed -n 's/.*i2c: .*this is version \([^ ]*\) .*/\1/p'); echo '// a subscriber' > "$G/before/i2c_subscriber.svh"; tools/library.sh keep "$v" "$G/before/i2c_subscriber.svh" > /dev/null; tools/library.sh compare > "$G/last"; has "$G/last" "checkers stored for $v: i2c_subscriber.svh" "keep: the subscriber of a version is named when the version is recognized"
tools/library.sh code i2c_sub REQ-E-01 > "$G/last"; has "$G/last" "closest to version $v .*code_drafts/library/$v/: i2c_subscriber.svh" "and the model gets it as a template"; has "code_drafts/library/$v/i2c_subscriber.svh" 'a subscriber' "the file is in the project"
sed -i 's/"share": "disabled"/"share": "auto"/' opencode.json; tools/library.sh match REQ-E-01 > "$G/last"; has "$G/last" '^STOP' "nothing of the library goes to a model outside"; if [ -d "$LIBT/.lock" ]; then bad "the lock of the library is released"; else ok "the lock of the library is released"; fi
echo "== Techniques: the memory of the AI"
new_project "$G/tech"; rm -f tc/draft/*.yaml; K=tools/technique.sh; N=packet-end-flag; F=code_drafts/techniques/$N.md; SK=.opencode/skills/technique-$N/SKILL.md; TLIB="$G/techlib"
$K > "$G/last"; has "$G/last" '/learn <how you do it' "none yet: names the command that writes one down"
printf 'interface st_if;\n  logic st_end = 0;\nendinterface\n' > tb/st_if.sv; printf 'task old_use();\n  // st_end is set by the subscriber\n  wait (vif.st_end);\nendtask\n' > tests/old_use.svh; echo '// st_end' > rtl/x.sv
$K where st_end nothing_like_it > "$G/last"; has "$G/last" '^tests/old_use.svh:3: wait \(vif.st_end\);' "where: shows the places in the testbench and the tests"; has "$G/last" 'nothing_like_it: not found' "and says what is not there"; hasnt "$G/last" 'rtl/' "but nothing of the RTL"
if [ "$(sed -n 2p "$G/last" | cut -c1-8)" = 'tb/st_if' ] && [ "$(sed -n 4p "$G/last" | cut -d: -f2)" = 2 ]; then ok "a comment comes last"; else bad "a comment comes last" "$(sed -n 2,4p "$G/last")"; fi
card() { awk '/^-->/ { on = 1; next } on' prompt/technique_template.md | sed -e 's|// source: tb/[a-z_]*\.svh*:[0-9]*|// source: tb/st_if.sv:2|' "$@"; }
learn() { echo "${1:-y}" | $K approve "$N" > "$G/last" 2>&1; }
mkdir -p code_drafts/techniques; card -e 's/^wait_<if>_end(20000);/wait (vif.<if>_end);/' > "$F"; learn; has "$G/last" 'a test only calls tasks.*wait \(vif' "approve: refused a test part that waits for a signal itself"
card -e '/^use when/d' > "$F"; learn; has "$G/last" "'use when' has to describe the situation" "refused one that does not say when to use it"
if [ "$TR" = 1 ]; then card -e "s/^- The flag says.*/- $(sample comment_letters)/" > "$F"; learn; has "$G/last" 'write it in English' "refused text that is not English"; fi
card > "$F"; learn n; if [ -e techniques ] || [ -e "$SK" ] || [ ! -f "$F" ]; then bad "nothing is stored without a yes"; else ok "nothing is stored without a yes"; fi; has "$G/last" 'not in the files named as source.* is_last_data' "a name that is in none of the files it names is reported"
$K > "$G/last"; has "$G/last" 'Waits for your approval: tools/technique.sh approve packet-end-flag' "a proposal that waits is shown"
learn; has "techniques/$N.md" '^approved by: .' "approve: stored after the yes"; has "$SK" '^description: "Use when the test has to go on exactly .* Words: uart, spi' "its situation is in the list of skills of every session"; has "$SK" 'still 1 from the packet before' "and its text behind it"
has "$G/last" 'not in prompt/tasks.svh yet: clear_<if>_end wait_<if>_end. .*/use-technique packet-end-flag' "it says which tasks a test still needs"
card | sed 's/^name: .*/name: end-of-frame/' > code_drafts/techniques/end-of-frame.md; echo n | $K approve end-of-frame > "$G/last" 2>&1; has "$G/last" 'close to a technique that is there already: packet-end-flag' "a second one for the same situation is reported"; rm -f code_drafts/techniques/end-of-frame.md
{ printf -- '---\n'; card | sed -e 's/^name:/**Name:**/' -e 's/^use when: \(.*\), and/- Use when: "\1,\n  and/' -e 's/whole packets$/whole packets"/' -e 's/^## How it works/# Packet end flag\n---\n&/'; } > "$F"; learn n; if [ "$(grep -c -x -E 'Use when: the test has to go on exactly when .* arrived, and the VIP reports .* whole packets|Words: uart, spi, .* done flag' "$G/last")" = 2 ]; then ok "a card that is written a little differently is understood"; else bad "a card that is written a little differently is understood" "$(sed -n 2,3p "$G/last")"; fi; rm -f "$F"
printf 'function void clear_pkt_end();   // right before the stimulus\ntask wait_pkt_end(int max_cycles);   // waits for the last data of the packet\n' >> prompt/tasks.svh
for a in a_tech b_pass c_pass d_techmissing; do tc "tc_$a" approved; done; for a in a_tech c_pass; do echo "technique: $N" >> "tc/approved/tc_$a.yaml"; done; ./nightly.sh tc_a_tech > "$G/last" 2>&1; state tc_a_tech review
has log/fake_request.txt '^TECHNIQUE of this test case: packet-end-flag' "night: the model gets the technique the test case names"; has log/fake_request.txt 'cleared after the stimulus' "with its traps"; has tests/generated/tc_a_tech.svh '^// Technique : packet-end-flag' "the header of the test names it"
has log/tc_a_tech/info.txt '^technique=packet-end-flag' "the record of the test, too"; has reviews/tc_a_tech.md '\| Technique \| packet-end-flag \(approved by .+ on [0-9-]+\)' "the packet says who approved it"; hasnt reviews/tc_a_tech.md 'names the technique' "no warning if the test really does it"
./nightly.sh tc_b_pass > "$G/last" 2>&1; has log/fake_request.txt '^- packet-end-flag: the test has to go on exactly when' "without one in the test case the model gets the list and when to use each"; hasnt log/fake_request.txt 'cleared after the stimulus' "and opens the one that fits itself"; hasnt tests/generated/tc_b_pass.svh 'Technique' "a test without a technique says nothing about it"
./nightly.sh tc_c_pass > "$G/last" 2>&1; has reviews/tc_c_pass.md 'names the technique packet-end-flag, but the code does not call clear_<if>_end or wait_<if>_end' "the packet warns if the test does not do it"
./nightly.sh tc_d_techmissing > "$G/last" 2>&1; has log/summary.txt '/use-technique packet-end-flag' "tasks that are not there yet: the summary names the command that drafts them"
sed -i 's/^- \[ \]/- [x]/' reviews/tc_a_tech.md; ./accept.sh tc_a_tech > "$G/last" 2>&1; has "$SK" 'Used in 1 accepted test' "accept: remembered with the technique"
./reject.sh tc_c_pass R4 "the flag was cleared after the write" > "$G/last" 2>&1; has "$SK" '^- tc_c_pass \(tech\): R4 wrong_stimulus: the flag was cleared after the write' "reject: the mistake, too"
tc tc_e_pass approved; echo "technique: $N" >> tc/approved/tc_e_pass.yaml; ./nightly.sh tc_e_pass > "$G/last" 2>&1; ./reject.sh tc_e_pass R1 "the expected value was wrong" > "$G/last" 2>&1; hasnt "$SK" 'expected value was wrong' "but not if the test case was wrong"
./nightly.sh tc_c_pass > "$G/last" 2>&1; has log/fake_request.txt '^Tests that used it and were rejected. Do not repeat' "and the next test is told about it"; has reviews/tc_c_pass.md 'packet-end-flag: 1 test\(s\) that used it were rejected before.*R4 wrong_stimulus' "the reviewer, too"
echo 'After the last byte of the packet STATUS.SENT shall be 1.' > req/REQ-DEMO-070.txt; tools/draft.sh REQ-DEMO-070 > "$G/last" 2>&1; has log/fake_draft.txt '^- packet-end-flag: the test has to go on' "draft: the model gets the list, too"; has tc/draft/tc_demo_070_01.yaml "^technique: 'packet-end-flag'" "and chooses one"; has "$G/last" 'taken out of tc_demo_070_01: made-up-one' "a name it made up is taken out"
echo n | ./approve.sh tc_demo_070_01 > "$G/last" 2>&1; has "$G/last" '\(the test has to go on exactly when' "the person who approves the test case sees what it is for"
sed -i "s/^technique: .*/technique: other-one/" tc/draft/tc_demo_070_01.yaml; refuses "yaml_check: refused a technique that does not exist" "no technique 'other-one'" tools/yaml_check.sh tc/draft/tc_demo_070_01.yaml
mkdir -p techniques/removed; echo '## Removed' > techniques/removed/old-one.20260101_000000.md
sed -i "s|^LIBRARY=''|LIBRARY='$TLIB'|" settings.sh; $K > "$G/last"; has "$G/last" 'packet-end-flag: used in 1 accepted test\(s\), 1 rejected' "with a library: moved there, with its experience"; if [ -f "$TLIB/techniques/$N.md" ] && [ -f "$TLIB/techniques/removed/old-one.20260101_000000.md" ] && [ ! -e techniques ]; then ok "it is in one place only"; else bad "it is in one place only"; fi
new_project "$G/tech2"; sed -i "s|^LIBRARY=''|LIBRARY='$TLIB'|" settings.sh; ./nightly.sh > "$G/last" 2>&1; has "$SK" 'Used in 1 accepted test' "another project knows it, too"
$K edit $N > "$G/last"; sed -i 's/^- The flag says.*/- A new trap./' "$F"; learn; has "$G/last" '^> - A new trap' "edit: what is different is shown at the approval"; has "$SK" 'A new trap' "and stored"; if grep -q 'The flag says' "$TLIB"/techniques/removed/$N.*.md; then ok "the version before it is kept"; else bad "the version before it is kept"; fi
mv "$TLIB" "$TLIB.off"; $K > "$G/last"; has "$G/last" 'library cannot be reached' "the library is away: it is said"; has "$SK" 'A new trap' "and the copy of the project stays"
cd "$G/tech" || exit 1; sed -i 's/^- \[ \]/- [x]/' reviews/tc_c_pass.md; ./accept.sh tc_c_pass > "$G/last" 2>&1; rm -rf "$TLIB"; mv "$TLIB.off" "$TLIB"; $K > "$G/last"; has "$G/last" 'used in 2 accepted test' "what was accepted meanwhile is taken over later"
$K forget $N 'replaced by the VIP' > "$G/last"; if [ ! -e "$SK" ] && grep -q 'replaced by the VIP' "$TLIB"/techniques/removed/$N.*.md; then ok "forget: gone from the list, kept with the reason"; else bad "forget: gone from the list, kept with the reason"; fi; cd "$G/tech2" || exit 1; $K sync; if [ -e "$SK" ]; then bad "in the other project, too"; else ok "in the other project, too"; fi

echo "== Setup, one question after the other"
S="$G/nested"; mkdir -p "$S"/A/B/{rtl/core,rtl/io,doc,tb,tests,mak,sim/rundir} "$S/A/dsp" "$G/empty" "$G/home/.config/opencode"; cd "$S" || exit 1
printf 'module x(input a);\n  always_ff @(posedge a) q <= 1;\nendmodule\n' | tee A/B/rtl/core/x.sv A/B/rtl/io/y.v A/dsp/f.sv > A/B/rtl/top.sv
printf 'class env extends uvm_env;\nendclass\n' > A/B/tb/env.svh; printf 'class t1 extends uvm_test;\nendclass\n' > A/B/tests/t1.sv
printf 'sim_debug:\n\tvsim +UVM_TESTNAME=$(TESTNAME) -sv_seed $(RSEED)\n' > A/B/mak/rules.mk; echo 'include ../../mak/rules.mk' > A/B/sim/rundir/Makefile; printf 'all:\n' > A/B/mak/Makefile
printf '{ "model": "firm/coder", "provider": { "firm": { "options": { "baseURL": "http://10.1.2.3:8000/v1", "apiKey": "secret-1" },\n  "models": { "small": {}, "coder": { "name": "Coder", "limit": { "context": 131072, "output": 16384 } } } } } }\n' > "$G/home/.config/opencode/opencode.json"
answers() { local a=$1; shift; printf "$a" | HOME="$G/home" OPENCODE_CONFIG='' bash "$@" > "$G/last" 2>&1; }      # <answers> <script> [argument]
answers '' "$PKG/tools/setup.sh" "$G/empty"; has "$G/last" 'there is no Verilog' "refused a folder without a design"; if [ -e "$G/empty/settings.sh" ]; then bad "and installed nothing there"; else ok "and installed nothing there"; fi
answers '\n\n\n\n\n\n' "$PKG/tools/setup.sh" .; has "$G/last" '^DRY RUN OK' "installed and set up with Enter only, up to the trial"; hasnt "$G/last" 'secret-1' "the key is not shown"
has opencode.json '"modelID": "coder"' "model: the default one of the settings of OpenCode on this machine"; has opencode.json '"baseURL": "http://10.1.2.3:8000/v1"' "with its address"; has opencode.json '"apiKey": "secret-1"' "its key"
has opencode.json '"context": 131072, "output": 16384' "and its limits"; has opencode.json '"effect": "deny"' "models on the internet stay closed"
has settings.sh "^RTL_DIRS='A/B/rtl A/dsp' " "design folders found, by name and by content"; has settings.sh "^TB_DIRS='A/B/tb A/B/tests tb' " "testbench folders, too"; has .opencode/agents/drafter.md 'read, resource: "A/dsp/\*", effect: deny' "the design is closed to the agents"
has settings.sh "^COMPILE_CMD='cd A/B/sim/rundir && make sim_debug'" "compile: in the folder with the target"; has log/last_compile.log '^folder: rundir' "it is started there"
has settings.sh "^RUN_CMD='cd A/B/sim/rundir && make sim_debug TESTNAME=@TEST@ RSEED=@SEED@'   # name of" "run: names of the test and the seed taken from the Makefiles"
sed -i "s/^RUN_CMD=.*/RUN_CMD='cd A\/B\/sim\/rundir \&\& make go T=@TEST@'/" settings.sh; answers '\n1 2 3\n\n\n\nn\n' tools/setup.sh; has settings.sh "^RUN_CMD='cd A/B/sim/rundir && make go T=@TEST@'" "again: what was answered before is offered again"
has settings.sh "^RTL_DIRS='A/B/rtl A/dsp A/B/tb' " "design folders picked by number"; has settings.sh "^TB_DIRS='A/B/tests tb' " "the others are testbench"
answers '\n\n\n\n\nn\n' tools/setup.sh; has settings.sh "^RTL_DIRS='A/B/rtl A/B/tb A/dsp' " "and stay that way"; answers '\n1 2\n' tools/setup.sh; has "$G/last" 'ERROR: stopped' "no more answers: it stops"
sed -i '/"policies"/,/\]/d; s/"update": "disable",/"update": "disable"/' opencode.json; answers '\n\n\n\n\nn\n' tools/setup.sh; has "$G/last" 'has to be written again: models on the internet are not closed' "a file that allows other models is written again"; has opencode.json '"effect": "deny"' "with the same server, closed"; has opencode.json '"modelID": "coder"' "and the same model"
mkdir "$G/bin3"; printf '#!/bin/sh\n[ "$1" = --version ] && { echo 2.6.7; exit 0; }\necho "connection refused" >&2; exit 1\n' > "$G/bin3/opencode"; chmod +x "$G/bin3/opencode"
PATH="$G/bin3:$PATH" answers '\nn\n\n\n\n\nn\n' tools/setup.sh; has "$G/last" 'It does not work: the model did not answer: connection refused' "a server that does not answer: the reason is shown"
answers '\n\n\n\n\n\nn\n' "$PKG/tools/setup.sh" A/B/sim; has "$G/last" 'already installed in .*nested' "started in a folder below: goes on in the right one"; if [ -e A/B/sim/settings.sh ]; then bad "and installs nothing there"; else ok "and installs nothing there"; fi
printf "WAVE_FILE='A/B/sim/rundir/vsim.wlf'  # source: A/B/mak/rules.mk:2\nHIERARCHY='u_dut tb_top env'\nPERSON='x'\nOPENCODE='rm'\n" > code_drafts/settings.txt; answers '\nn\n' tools/setup.sh --apply
has settings.sh "^WAVE_FILE='A/B/sim/rundir/vsim.wlf' " "--apply: takes over what you said yes to"; has settings.sh "^HIERARCHY='dut tb_top env'" "not what you refused"; has settings.sh "^OPENCODE='opencode'" "and no other setting"
OPENCODE_SESSION_ID=ses_1 answers '\n\n' tools/setup.sh --apply; has "$G/last" 'a person decides this, not a model' "a model cannot change the settings with it"
cp -r "$PKG" "$G/newer"; echo '// first version' > prompt/tasks.svh; echo '// my own line' >> tools/yaml_check.sh; sed -i '/^NIGHT_LIMIT=/d' settings.sh; printf 'prompt/tasks.svh\n// first version\n' | sha256sum | cut -c1-16 >> "$G/newer/tools/versions.txt"
bash "$G/newer/tools/install.sh" . > "$G/last" 2>&1; if cmp -s prompt/tasks.svh "$PKG/prompt/tasks.svh"; then ok "update: an earlier version that nobody has changed is replaced"; else bad "update: an earlier version that nobody has changed is replaced"; fi
has tools/yaml_check.sh 'my own line' "update: a file you have changed stays"; if [ -f tools/yaml_check.sh.new ]; then ok "the new one is next to it"; else bad "the new one is next to it"; fi
has settings.sh "^NIGHT_LIMIT=10" "update: a new setting is added"; has settings.sh "^WAVE_FILE='A/B/sim/rundir/vsim.wlf' " "your answers stay"; if [ -e settings.sh.new ] || [ -e .opencode/agents/drafter.md.new ]; then bad "and nothing else is reported"; else ok "and nothing else is reported"; fi
targets() { mkdir -p "$G/$1"/rtl "$G/$1"/tb; cp A/dsp/f.sv "$G/$1/rtl/"; cp A/B/tb/env.svh "$G/$1/tb/"; printf "# RULES\\n$2" > "$G/$1/Makefile"; DISPLAY=:1 answers "$3" "$PKG/tools/setup.sh" "$G/$1"; }
v='\tvlog -sv rtl/f.sv\n'; targets t1 "compile: x\\n${v}sim_batch: compile\\n\\tvsim -c top +UVM_TESTNAME=\$(TNAME)\\nsim_debug: compile\\n\\tvsim -gui top +UVM_TESTNAME=\$(TNAME)\\n" '\n\n\n\n\n'
has "$G/last" '^  sim_debug   opens the window' "targets of the Makefile: says which one opens the window"; has "$G/t1/settings.sh" "^COMPILE_CMD='make compile'" "offers the one that only compiles"; has "$G/t1/settings.sh" "^RUN_CMD='make sim_batch TNAME=@TEST@ " "and the one that runs without a window"
targets t2 "sim_debug: x\\n$v\\tvsim top \$(VSIM_OPTS) +UVM_TESTNAME=\$(TNAME)\\n" '\n\n\n\n\n'; has "$G/t2/settings.sh" "^RUN_CMD='make sim_debug VSIM_OPTS=\"-c\" TNAME=@TEST@ " "only one that opens it: finds the variable with which it does not"; has "$G/last" '^DRY RUN OK' "and that runs"
targets t3 "sim_debug: x\\n$v\\tvsim -gui top +UVM_TESTNAME=\$(TNAME)\\n" '\n\n\n\n\n\n'; has "$G/last" 'None of the targets runs a test without the window' "no way without the window: says so"; has "$G/last" '^The command opens the window of the simulator' "and the trial does not wait for somebody to close it"
sed -i "s/^SEEDS=.*/SEEDS='1 2/" settings.sh; tools/setup.sh > "$G/last" 2>&1 < /dev/null; has "$G/last" 'a quote is missing in it' "a broken settings.sh is reported by every script"
answers '\n\n\n\n\nn\n' "$PKG/tools/setup.sh" .; has "$G/last" 'It is settings.sh.broken now' "and replaced by the setup"; has settings.sh "^RTL_DIRS='A/B/rtl A/dsp' " "which asks again"
answers '\n\n\n\n\n\nn\n' "$PKG/tools/setup.sh"; has "$G/last" '^  1  .*/nested$' "no folder named: it offers the project we stand in"; has "$G/last" '2/4 Folders' "and Enter takes it"; hasnt "$G/last" 'files updated' "nothing is updated a second time"
cd "$G/empty" && answers "$S\\n\\n\\n\\n\\n\\nn\\n" "$PKG/tools/setup.sh"; has "$G/last" '2/4 Folders' "or the path that is typed"; cd "$PKG" && answers 'selftest/..\n' tools/setup.sh .; has "$G/last" 'is this package and not your project' "but not the package itself"; cd "$S" || exit 1
mkdir "$G/orig"; cp -r A "$G/orig/"; mv A/B/sim/rundir/Makefile A/B/mak/sim.mk; ln -s ../../mak/sim.mk A/B/sim/rundir/Makefile; ln -s ../../rtl/top.sv A/B/sim/rundir/dut.sv; ln -s "$G/orig/A/dsp" A/linked
PRJ="$G/orig" MAK="$G/orig/A/B/mak" PROJECT=team answers '\n\n\n\n\n\n\n' tools/setup.sh; has "$G/last" '^DRY RUN OK' "a Makefile that is a link is found"; has settings.sh "^RTL_DIRS='A/B/rtl A/dsp A/linked' " "a design folder that is a link, too"
has .opencode/agents/drafter.md 'read, resource: "A/B/sim/rundir/dut.sv", effect: deny' "a link that leads to the design is closed"; has "$G/last" '^  PRJ  .*/orig$' "a variable that leads to another copy of the project is reported"; has "$G/last" '^  MAK  .*/orig/A/B/mak$' "a folder below it, too"
hasnt "$G/last" '^  (PROJECT|PWD|HOME)  ' "others are not"; has log/last_compile.log 'PRJ=.*/nested$' "after a yes the commands use this copy"; has settings.sh "^RUN_CMD='cd A/B/sim/rundir && MAK=[^ ]*/nested/A/B/mak PRJ=[^ ]*/nested make sim_debug TESTNAME=@TEST@ RSEED=@SEED@'" "the one for a test as well" has log/last_compile.log 'PROJECT=team' "a command of the project sees the variables of the terminal, not ours with the same name"
mkdir A/later; echo 'module l; endmodule' > A/later/l.v; sed -i "s|^RTL_DIRS='A/B/rtl|RTL_DIRS='A/later A/B/rtl|" settings.sh; ./nightly.sh --dry-run > "$G/last" 2>&1; has .opencode/agents/drafter.md 'read, resource: "A/later/\*", effect: deny' "RTL_DIRS changed by hand: closed before the next call of the model"; has "$G/last" 'permissions of the agents were out of date' "and said"
./nightly.sh --dry-run > "$G/last" 2>&1; hasnt "$G/last" 'out of date' "once"
echo 'include $(VIP_HOME)/compile/vip.mk' >> A/B/mak/sim.mk; ./nightly.sh --dry-run > "$G/last" 2>&1; has "$G/last" 'not known in this terminal: qverify$' "the environment does not compile: names the command that is not there"; has "$G/last" 'not set in this terminal: VIP_HOME$' "and the variable, but not that of the test"
VIP_HOME="$G" MY_TOKEN=abc ./nightly.sh --dry-run > "$G/last" 2>&1; has "$G/last" '^DRY RUN OK' "compiled in the right terminal"; ./nightly.sh --dry-run > "$G/last" 2>&1; has "$G/last" '^DRY RUN OK' "after that in any other"
if tr '\0' '\n' < .dv_env | grep -q 'MY_TOKEN' || [ "$(stat -c %a .dv_env)" != 600 ]; then bad "secrets are not kept, and nobody else can read the file"; else ok "secrets are not kept, and nobody else can read the file"; fi; has .opencode/agents/drafter.md 'read, resource: ".dv_env", effect: deny' "nor the agents"
mkdir -p "$G"/vips/{vip_home,vip_old}/compile "$G/none"; touch "$G"/vips/{vip_home,vip_old}/compile/vip.mk; rm -f .dv_env; echo '# mine' > "$G/my.mk"; answers '' tools/setup.sh --paths "$G/none"; has "$G/last" '^  VIP_HOME  \.\.\./compile/vip.mk$' "--paths: names what is not below the folder"; rm -f paths.mk
sed -i 's/^MIN_FREE_MB=[0-9]*/MIN_FREE_MB=999999999/' settings.sh; ./nightly.sh --dry-run > "$G/last" 2>&1; has "$G/last" 'STOPPED: only [0-9]+ MB are free on the disk' "a disk that is nearly full: does not start"; sed -i 's/^MIN_FREE_MB=[0-9]*/MIN_FREE_MB=1/' settings.sh
mkdir -p "$G/vips/other/B/rtl"; touch "$G/vips/other/B/rtl/top.sv"; echo 'include $(PRJ_WS_DIR)/B/rtl/top.sv' >> A/B/mak/sim.mk
answers "$G/nowhere\\n$G/vips/vip_old/\\n" tools/setup.sh --paths "$G/vips"; has "$G/last" 'nowhere/compile/vip.mk does not exist' "--paths: another path can be typed, it is checked"; has paths.mk "^export VIP_HOME = .*/vips/vip_old$" "and taken"
has paths.mk "^export PRJ_WS_DIR = .*/nested/A$" "--paths: a variable of the project leads into this project, without a question"; rm -f paths.mk
mkdir -p "$G/ready"; printf 'VIP_HOME = %s\nPRJ_WS_DIR = %s\n' "$G/vips/vip_old" "$S/A" > "$G/ready/include.mk"; answers '\n' tools/setup.sh --paths "$G/ready"; has "$G/last" '^  1  .*/ready/include.mk   .[12] variables.' "--paths: finds a file that sets them all"
has paths.mk '^include .*/nested/paths_include.mk$' "and uses a copy of it"; has "$G/last" '^DRY RUN OK' "nothing else is asked"; rm -f paths.mk paths_include.mk
MAKEFILES="$G/my.mk" answers '\n' tools/setup.sh --paths "$G/vips"; has "$G/last" '^  1  .*/vips/vip_home$' "--paths: two places fit, the one with the name of the variable comes first"; has paths.mk "^export VIP_HOME = .*/vips/vip_home$" "written into a file that make reads"
has paths.mk "^include .*/my.mk$" "together with the one of the terminal"; has settings.sh "^RUN_CMD='cd A/B/sim/rundir && [^']*MAKEFILES=[^ ]*/nested/paths.mk make" "the commands name it, so every terminal has it"; has "$G/last" '^DRY RUN OK' "and now it compiles"
printf "COMPILE_CMD='cd A/B/sim/rundir && make other'\n" > code_drafts/settings.txt; answers '\n' tools/setup.sh --apply; has settings.sh "^COMPILE_CMD='cd A/B/sim/rundir && MAK=[^ ]*/nested/A/B/mak PRJ=[^ ]*/nested MAKEFILES=[^ ]*/paths.mk make other'" "--apply: a new command keeps the variables that lead into this copy"

cd "$G/vp" || exit 1
echo "== Nothing goes to a model outside"
sed -i 's/"share": "disabled",//' opencode.json; tools/draft.sh --show-tc REQ-DEMO-003 > "$G/last" 2>&1; has "$G/last" '^STOP: sharing' "no text of the RS while sharing is open"; hasnt "$G/last" 'irq' "the text is really not printed"
sed 's|http://MODEL-SERVER:8000|https://api.example.com|' opencode.example.json > opencode.json; refuses "draft: did not start with a model outside" 'api.example.com.*not a private one' tools/draft.sh REQ-DEMO-002
sed -e 's/MODEL-SERVER/127.0.0.1/' -e '/"policies"/,/\]/d' -e 's/"update": "disable",/"update": "disable"/' opencode.example.json > opencode.json; ./nightly.sh > "$G/last" 2>&1; has log/summary.txt 'STOPPED: models on the internet are not closed' "nightly: did not start while models on the internet are allowed"
tools/split_reqs.sh rs.csv ID Text > /dev/null; tools/vip.sh find single write > "$G/last"; has "$G/last" '^STOP' "no VIP document either"
for a in vp.csv rs.csv; do if tools/split_vp.sh $a | grep -q '^STOP'; then ok "no preview of $a either"; else bad "no preview of $a either"; fi; done

echo; echo "Result: $passed ok, $failed FAILED ($(bash --version | head -1 | sed 's/.*version \([0-9.]*\).*/bash \1/'), $(awk -W version 2>&1 < /dev/null | head -1 | cut -c1-30))"
[ "${1:-}" = --keep ] && echo "Folder: $P"
[ "$failed" = 0 ]
