#!/usr/bin/env bash
# nightly.sh                test cases in approved: the AI writes, the script measures, the result goes to its folder
# nightly.sh tc_a tc_b      only these
# nightly.sh --rerun tc_a   does not call the AI, measures the existing test again (RTL corrected, test written or corrected by hand)
# nightly.sh --dry-run      only the checks before a run: model, compile, locks. Run it before you leave in the evening.
# The summary is log/summary.txt (English) and, if UI_LANG is tr, also tr/ozet.txt (Turkish, only for the user).
. "$(dirname "$0")/tools/common.sh"
RERUN=0; DRY=0
case "${1:-}" in --rerun) RERUN=1; shift; [ $# -gt 0 ] || die 'Usage: %s' './nightly.sh --rerun <tc...>' ;; --dry-run) DRY=1; shift ;; esac
mkdir -p log/archive reviews
exec 9> log/.nightly.lock; flock -n 9 || die 'another nightly.sh is running'

SUMMARY=log/summary.txt; LOCAL=/dev/null
[ -s "$SUMMARY" ] && mv "$SUMMARY" "log/archive/summary_$(date -r "$SUMMARY" '+%Y%m%d_%H%M%S').txt"
if [ "$UI_LANG" = tr ] && [ -f tr/messages.tsv ]; then LOCAL=tr/ozet.txt; : > "$LOCAL"; fi

# An argument can have two versions, "<English><SEP><screen language>": files get the first one
SEP=$'\037'
both() { printf '%s%s%s' "$1" "$SEP" "$2"; }
note() {  # <format> <args...>: one line for the summary, the Turkish summary and the screen
  local f=$1 en=() ui=() a line; shift
  for a in "$@"; do en+=("${a%%"$SEP"*}"); ui+=("${a#*"$SEP"}"); done
  printf -v line -- "$f" "${en[@]}"; printf '%s\n' "$line" >> "$SUMMARY"
  [ "$SCREEN_OUT" = 1 ] || printf '%s\n' "$line"
  printf -v line -- "$(local_text "$f")" "${ui[@]}"; printf '%s\n' "$line" >> "$LOCAL"
  [ "$SCREEN_OUT" = 0 ] || printf '%s\n' "$line"
}
note_file() { while IFS= read -r l; do note '%s' "$l"; done < "$1"; }
finish() {  # always: leave the list with the good tests and close the summary
  rm -f log/.active_tc log/.before
  # shellcheck disable=SC2046
  write_list $(good_tests)
  local d s=''; for d in review fail not_compiled missing forbidden approved; do s="$s$d: $(ls tc/$d/*.yaml 2>/dev/null | wc -l)  "; done
  note '--- finished %s' "$(now)"; note '%s' "$s"
}
trap finish EXIT; trap "note 'stopped (signal)'; exit 130" INT TERM HUP

# ----------------------------------------------- Checks before the run ------
tools/technique.sh sync > /dev/null      # what was approved since the last run, also in other projects
RTL_REV=$(svn_rev "$RTL_DIRS"); TB_REV=$(svn_rev "$TB_DIRS"); VSIM_VER=$(vsim_version); SKILL_VER=$(skill_version)
note '=== nightly run %s' "$(now)"
note 'host=%s rtl=[%s] tb=[%s] vsim=[%s] skill=%s model=%s' "$(hostname)" "$RTL_REV" "$TB_REV" "${VSIM_VER:-not found}" "$SKILL_VER" "${MODEL:-opencode.json}"
[ -t 1 ] && [ -z "${TMUX:-}" ] && [ "$DRY" = 0 ] && note 'WARNING: not inside tmux, the run stops if the connection is lost'
if ! tools/lock.sh --check > log/lock_check.txt; then
  while IFS= read -r l; do note '%s' "$l"; done < <(paste -d "$SEP" log/lock_check.txt <(FORCE_UI=1 tools/lock.sh --check))
  note 'STOPPED: a locked file has changed. If the change is intended, lock it again with tools/lock.sh'; exit 1
fi
if [ "$RERUN" = 0 ]; then
  oc_ready test-writer || { note 'STOPPED: %s' "$(both "$L_REASON" "$L_REASON_UI")"; exit 1; }
  note 'opencode %s, the model answers' "$(oc_version)"
fi
disk_full() { local f; f=$(df -Pk . 2>/dev/null | awk 'NR == 2 { print int($4 / 1024) }'); [ -n "$f" ] && [ "$f" -lt "${MIN_FREE_MB:-2000}" ] && note 'STOPPED: only %s MB are free on the disk (settings.sh: MIN_FREE_MB)' "$f"; }
disk_full && exit 1
write_list
./compile.sh > log/env_compile.txt || { note 'STOPPED: the environment does not compile even without a generated test'; note_file log/env_compile.txt; missing_here > log/missing_here.txt
  while read -r kind names; do if [ "$kind" = window ]; then note 'The command opens the window of the simulator. The scripts need one that runs without it'
    elif [ "$kind" = commands ]; then note 'Commands that are not known in this terminal: %s' "$names"; else note 'Variables that the Makefile uses and that are not set in this terminal: %s' "$names"; fi; done < log/missing_here.txt
  ! grep -q -E '^(commands|variables)' log/missing_here.txt || note 'Start this in the terminal in which your tests run, after the command that fetches the project'; exit 1; }
note 'the environment compiles'
[ "$DRY" = 1 ] && { keep_env; note 'The variables of this terminal are kept in .dv_env, so it compiles in another terminal and in OpenChamber, too'; note 'DRY RUN OK'; exit 0; }
stop_time=0
if [ -n "$STOP_AT" ]; then stop_time=$(date -d "$STOP_AT" +%s) || exit 1; [ "$stop_time" -gt "$(date +%s)" ] || stop_time=$((stop_time + 86400)); fi

# --------------------------------------------------------- AI step ----------
request() {  # <tc> <yaml>
  printf 'Write the UVM test for test case %s.\n\nThe only file you write: tests/generated/%s.svh\nClass name: %s\nLanguage of the file: English, comments and messages included.\n' "$1" "$1" "$1"
  yaml_filled "$2" example && printf 'Example to follow: tests/examples/%s.svh\n' "$(yaml_get "$2" example | head -1 | sed 's/\.svh$//')"
  [ -z "$LIBRARY" ] || tools/library.sh template "$1"
  tools/technique.sh request "$1"
  yaml_filled "$2" reject_note && printf '\nTHIS TEST WAS REJECTED BEFORE. Reason: %s\nDo not repeat the same mistake.\n' "$(yaml_get "$2" reject_note)"
  printf '\nTest case:\n---\n'; grep -v -E '^(#|approved_by:|approval_date:|reject_note:)' "$2" | tr -d '\r'
}
ai_write() {  # 0 file ready, 10 MISSING, 20 model error, 30 unauthorized write
  local tc=$1 yaml=$2 test="tests/generated/$1.svh" d="log/$1" i rc ask
  [ -f "$test" ] && mv "$test" "$d/previous_test.svh"
  write_list "$tc"; ask=$(request "$tc" "$yaml"); echo "$tc $(date +%s)" > log/.active_tc
  for ((i = 1; i <= AI_RETRIES; i++)); do
    manifest "tests/generated/$tc\.svh" > log/.before
    oc_ask test-writer "$AI_TIMEOUT" "$ask" "$d/ai.txt" "$d/ai_error.txt"; rc=$?
    changed_outside log/.before "tests/generated/$tc\.svh" > "$d/unauthorized.txt"
    [ -s "$d/unauthorized.txt" ] && return 30
    rm -f "$d/unauthorized.txt"
    # An empty "MISSING: none" line does not count
    cat "$d/ai.txt" "$test" 2>/dev/null | grep -a -E 'MISSING[[:space:]]*:' | grep -a -v -i -E ':[[:space:]]*(none|-)?[[:space:]]*$' > "$d/missing.txt" && return 10
    if [ -s "$test" ] && [ "$rc" = 0 ]; then return 0; fi
    # Time is up but there is a file: the script compiles it and decides
    if [ -s "$test" ] && [ "$rc" = 124 ]; then return 0; fi
    rm -f "$test"
    [ "$i" -lt "$AI_RETRIES" ] && sleep "$AI_RETRY_WAIT"
  done
  return 20
}

from_library() {  # <tc>: 0 if the accepted test of the same requirement in another project fits here. No model is asked
  local tc=$1 test="tests/generated/$1.svh" d="log/$1" who
  [ -n "$LIBRARY" ] || return 1
  [ -f "$test" ] && mv "$test" "$d/previous_test.svh"
  who=$(tools/library.sh write "$tc") || return 1
  tools/library.sh stamp "$tc"; write_list "$tc"
  if ./check.sh "$test" > "$d/library_check.txt" && ./compile.sh > "$d/library_compile.txt"; then AUTHOR=$who; return 0; fi
  mv "$test" "$d/library_test.svh"; note '  %s: the test of the library does not fit into this project, the model writes it' "$tc"; return 1
}

# ------------------------------------------------- One test case ------------
process() {
  local tc=$1 state yaml test d req seed rc x is_new=0 passed=0 total=0 reason='' reason_ui='' failing='' start t0
  state=$(tc_find "$tc") || return 0
  yaml="tc/$state/$tc.yaml"; test="tests/generated/$tc.svh"; d="log/$tc"
  if [ "$RERUN" = 1 ]; then
    case "$state" in draft|waiting_checker|independent_review|done) note "%s: in '%s', this script does not run it" "$tc" "$state"; return 0 ;; esac
    [ -f "$test" ] || { note '%s: %s does not exist' "$tc" "$test"; return 0; }
  else
    [ "$state" = approved ] || { note '%s: not in approved (%s), skipped' "$tc" "$state"; return 0; }
    case "$(yaml_get "$yaml" reject_note)" in 'WRITE BY HAND'*) note '%s: marked WRITE BY HAND, not given to the AI' "$tc"; return 0 ;; esac
  fi
  yaml_filled "$yaml" approved_by || { note '%s: approved_by is empty, run ./approve.sh first' "$tc"; return 0; }

  AUTHOR='by hand'
  if [ "$RERUN" = 1 ] && [ -f "$d/info.txt" ]; then   # keep the information about who wrote the test
    AUTHOR=$(sed -n 's/^author=//p' "$d/info.txt")
    grep -q "^test_sha=$(sha "$test")$" "$d/info.txt" || AUTHOR="${AUTHOR%% + corrected by hand} + corrected by hand"
  fi
  if [ -d "$d" ]; then find "$d" -type f \( -name '*.wlf' -o -name '*.vcd' -o -name '*.fst' \) -delete; mv "$d" "log/archive/$tc.$(date +%Y%m%d_%H%M%S)"; fi
  mkdir -p "$d"; req=$(req_ids "$yaml" | tr '\n' ' '); start=$(date +%s)

  if [ "$RERUN" = 0 ]; then
    n_new=$((n_new + 1))
    AUTHOR="${MODEL:-$(sed -n 's/^[ \t]*"model":[ \t]*"\([^"]*\)".*/\1/p' opencode.json 2>/dev/null | head -1)}"
    if from_library "$tc"; then rc=0; else ai_write "$tc" "$yaml"; rc=$?; fi
    [ "$rc" != 0 ] || [ -z "$LIBRARY" ] || tools/library.sh stamp "$tc"
    [ "$rc" != 0 ] || tools/technique.sh stamp "$tc"
    case $rc in
      0) MODEL_ERRORS=0 ;;
      10) tc_move "$tc" missing; MODEL_ERRORS=0; reason_ui=$(head -1 "$d/missing.txt" | sed 's/^[^A-Za-z]*//' | cut -c1-160); reason=$reason_ui
          printf '%s\n' "$reason" | turkish > /dev/null && reason="see $d/missing.txt"      # the model did not write in English
          note '%s: missing | %s' "$tc" "$(both "$reason" "$reason_ui")"
          x=$(grep -m1 -oE 'technique[- ][a-z0-9]+(-[a-z0-9]+)*' "$d/missing.txt" | sed 's/^technique[- ]//'); ! technique_file "$x" > /dev/null || note '  its tasks are not in this project yet. In OpenCode: %s' "/use-technique $x <interface>"
          return 0 ;;
      20) MODEL_ERRORS=$((MODEL_ERRORS + 1)); note '%s: stays in approved | model error: %s' "$tc" "$(tail -1 "$d/ai_error.txt" | tr -d '\033' | cut -c1-160)"
          [ "$MODEL_ERRORS" -lt 2 ] || { note 'STOPPED: the model gave no answer for 2 test cases in a row'; exit 1; }
          return 0 ;;
      30) rm -f log/.active_tc; tc_move "$tc" forbidden; note '%s: forbidden | file changed during the AI call: %s' "$tc" "$(head -3 "$d/unauthorized.txt" | tr '\n' ' ')"
          note "STOPPED: a protected file has changed. If you did not change it, look with 'svn diff' and undo with 'svn revert'"; exit 1 ;;
    esac
    csv_add log/time.csv 'date;tc;step;seconds' "$(now)" "$tc" ai_writing "$(( $(date +%s) - start ))"
  fi

  if ! ./check.sh "$test" > "$d/check.txt"; then
    tc_move "$tc" forbidden; note '%s: forbidden | %s' "$tc" "$(head -1 "$d/check.txt" | cut -c1-180)"; return 0
  fi

  rm -f log/.active_tc; write_list "$tc"
  ./compile.sh > "$d/compile.txt"
  case $? in
    0) ;;
    3) note 'STOPPED: no license, %s stays where it is' "$tc"; exit 1 ;;
    *) tc_move "$tc" not_compiled; note '%s: not_compiled | %s' "$tc" "$(sed -n 2p "$d/compile.txt" | cut -c1-180)"; return 0 ;;
  esac

  { echo "date=$(now)"; echo "host=$(hostname)"; echo "vsim=$VSIM_VER"; echo "rtl=$RTL_REV"; echo "tb=$TB_REV"; echo "author=$AUTHOR"
    echo "skill=$SKILL_VER"; echo "technique=$(tools/technique.sh of "$test" | paste -sd' ' -)"; echo "test_sha=$(sha "$test")"; echo "yaml_sha=$(sha "$yaml")"; echo "command=$RUN_CMD"; } > "$d/info.txt"
  t0=$(date +%s)
  for seed in $SEEDS; do
    total=$((total + 1))
    run_seed "$tc" "$seed" "$d/seed_$seed.log" "$req" "$(checker_source "$yaml")"
    if [ "$L_RESULT" = INFRA ]; then note 'STOPPED: %s, %s stays where it is' "$(both "$L_REASON" "$L_REASON_UI")" "$tc"; exit 1; fi
    csv_add log/results.csv 'date;tc;req;seed;result;uvm_error;uvm_fatal;uvm_warning;checks;reason;rtl;tb;vsim' \
      "$(now)" "$tc" "$req" "$seed" "$L_RESULT" "$L_ERR" "$L_FATAL" "$L_WARN" "$L_CHECKS" "$L_REASON" "$RTL_REV" "$TB_REV" "$VSIM_VER"
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$seed" "$L_RESULT" "$L_ERR" "$L_FATAL" "$L_WARN" "$L_CHECKS" "$L_REASON" >> "$d/result.tsv"
    if [ "$L_RESULT" = PASS ]; then passed=$((passed + 1)); else
      failing="$failing $seed"; [ -n "$reason" ] || { reason="$L_REASON${L_FIRST:+ | $L_FIRST}"; reason_ui="$L_REASON_UI${L_FIRST:+ | $L_FIRST}"; }
    fi
  done
  csv_add log/time.csv 'date;tc;step;seconds' "$(now)" "$tc" running "$(( $(date +%s) - t0 ))"
  case "$(lib_short "$yaml")" in NEW*) is_new=1 ;; esac

  if [ "$passed" = "$total" ]; then
    tc_move "$tc" review; note '%s: review | %s/%s passed, checks=%s' "$tc" "$passed" "$total" "$L_CHECKS"
    ./packet.sh "$tc" > "$d/packet.txt" 2>&1 || note '  no review packet: %s' "$(tail -1 "$d/packet.txt")"
  else
    tc_move "$tc" fail; note '%s: fail | %s/%s passed, failing seeds:%s | %s' "$tc" "$passed" "$total" "$failing" "$(both "${reason:0:240}" "${reason_ui:0:240}")"
  fi
  [ "$is_new" = 0 ] || note '  %s: NEW, nothing like this requirement was seen before. Read this test more closely' "$tc"
}

# --------------------------------------------------------- Main loop --------
if [ $# -eq 0 ]; then for y in tc/approved/*.yaml; do [ -f "$y" ] && set -- "$@" "$(tc_name "$y")"; done; fi
[ $# -gt 0 ] || { note 'no test case in approved'; exit 0; }
MODEL_ERRORS=0; n_new=0
for tc in "$@"; do
  tc=$(tc_name "$tc")
  if [ "$RERUN" = 0 ]; then
    [ "$n_new" -lt "$NIGHT_LIMIT" ] || { note 'limit reached (%s), the rest stays in approved' "$NIGHT_LIMIT"; break; }
    queue=$(ls tc/review/*.yaml 2>/dev/null | wc -l)
    [ "$queue" -lt "$QUEUE_LIMIT" ] || { note '%s tests wait in review (QUEUE_LIMIT=%s), review them first' "$queue" "$QUEUE_LIMIT"; break; }
  fi
  if disk_full; then break; fi
  if [ "$stop_time" -gt 0 ] && [ "$(date +%s)" -ge "$stop_time" ]; then note 'it is %s, the rest stays where it is' "$STOP_AT"; break; fi
  process "$tc"
done
# The failing tests by their first error, so that one cause is looked at once
if ls tc/fail/*.yaml tc/not_compiled/*.yaml > /dev/null 2>&1; then
  tools/triage.sh | grep . > log/triage.txt
  if [ "$(ls tc/fail/*.yaml tc/not_compiled/*.yaml 2>/dev/null | wc -l)" -gt 1 ] || grep -q 'earlier decision' log/triage.txt; then
    while IFS= read -r l; do note '%s' "$l"; done < <(paste -d "$SEP" log/triage.txt <(FORCE_UI=1 tools/triage.sh | grep .))
  fi
fi
tools/req_log.sh > /dev/null 2>&1      # log/req_log.csv: which log checked which requirement
if ls code_drafts/techniques/*.md > /dev/null 2>&1; then note 'The AI has written down %s technique(s), they wait for your approval: %s' "$(ls code_drafts/techniques/*.md | wc -l)" 'tools/technique.sh approve'; fi
