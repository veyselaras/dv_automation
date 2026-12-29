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

P="$G/project"; cp -r "$PKG/example_project" "$P"; bash "$PKG/tools/install.sh" "$P" > "$G/install.txt" 2>&1 || { cat "$G/install.txt"; exit 1; }
cd "$P" || exit 1
sed -i -e "s/^AI_RETRY_WAIT=.*/AI_RETRY_WAIT=0/" -e "s/^AI_RETRIES=.*/AI_RETRIES=2/" -e "s/^PERSON=.*/PERSON='$WHO'/" -e "s/^NIGHT_LIMIT=.*/NIGHT_LIMIT=50/" -e "s|^MODEL=.*|MODEL='fake/model'|" settings.sh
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
tools/trace.sh > "$G/last" 2>&1; has log/trace.csv '"REQ-DEMO-005";"NO TEST CASE"' "trace: requirement without a test case"; has log/trace.csv 'tc_a_pass";"done".*3/3 passed.*B. Reviewer' "trace: finished line"
tools/weekly.sh > "$G/week" 2>&1; has "$G/week" 'Reject rate +: 80% \(4/5\)' "weekly: reject rate"; has "$G/week" 'Compiled at first try +: 9[0-9]%' "weekly: compile rate"; has log/rejected.csv '"fake/model";"[0-9]+-[0-9a-f]+";"1";"review"' "the reject record has the model and the skill version"

echo "== Language"
keys() {  # message formats used by the scripts
  grep -hoE "(^|[^-A-Za-z_\"'])(say|die|why|note|E|W|show) (\"([^\"\\\\]|\\\\.)*\"|'[^']*')" ./*.sh tools/*.sh | sed -E "s/^[^A-Za-z]?(say|die|why|note|E|W|show) .//; s/.\$//" | grep -v '^[$]'
  sed -n -E "s/^[A-Z_]+='([A-Z][^']*%[sd][^']*|ERROR: [^']*|[^']*, line %d[^']*|%d [^']*)'.*/\1/p" tools/split_reqs.sh
  printf '%s\n' ERROR WARNING 'no data' '%s is not in any tc folder' '%s is in more than one tc folder, delete the extra one' '%s changed. Affected test cases:%s' '%s is no longer in the list. Affected test cases:%s'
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

echo; echo "Result: $passed ok, $failed FAILED ($(bash --version | head -1 | sed 's/.*version \([0-9.]*\).*/bash \1/'), $(awk -W version 2>&1 < /dev/null | head -1 | cut -c1-30))"
[ "${1:-}" = --keep ] && echo "Folder: $P"
[ "$failed" = 0 ]
