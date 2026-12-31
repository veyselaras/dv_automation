#!/usr/bin/env bash
case "$(head -1 "$0")" in *$'\r') sed 's/\r$//' "$0" > "$0.lf" && exec bash "$0.lf" "$@" ;; esac # it went through Windows
# dv_update.sh <project folder>: the DV automation in one file, for a copy of version ee62fd1. Written by selftest/update_file.sh.
# Puts the files below into ~/dv_automation (another place: DV_DIR=<folder> bash dv_update.sh ...), checks them, then starts tools/setup.sh for the project
D=${DV_DIR:-$HOME/dv_automation}; bad=''; list=''; n=0
[ 1 = 0 ] || [ -f "$D/tools/install.sh" ] || { printf 'HATA: otomasyon %s içinde yok. Komutun önüne DV_DIR=<klasörü> yaz\n' "$D" >&2; exit 1; }
put() {  # <file> <sha256>, stdin: its text
  mkdir -p "$(dirname "$D/$1")"; cat > "$D/$1.part"; list="$list $1"; n=$((n + 1)); [ "$(sha256sum "$D/$1.part" | cut -d' ' -f1)" = "$2" ] || bad="$bad $1"
}
put '.opencode/agents/auditor.md' 104dbac05e8199e759ceb1d1bebd52df2a26340ca974e2e7b8751bd9155b4b66 <<'DV_END_OF_FILE'
---
description: Read-only. Lists doubtful places in a test or test case with their line number, does not decide.
mode: primary
steps: 20
permissions:
  - { action: "*", resource: "*", effect: deny }
  - { action: read, resource: "*", effect: allow }
  - { action: read, resource: ".dv_env", effect: deny }
  - { action: read, resource: "rtl/*", effect: deny } # RTL_DIRS
  - { action: glob, resource: "*", effect: allow }
  - { action: skill, resource: "technique-*", effect: allow }
  - { action: shell, resource: "tools/vip.sh find *", effect: allow }
  - { action: shell, resource: "tools/vip.sh class *", effect: allow }
  - { action: shell, resource: "*>*", effect: deny } # no redirection: it could overwrite a file
  - { action: shell, resource: "*<*", effect: deny }
---
You are not the author of the test, you are the auditor who looks for its mistakes. Your sources are the requirement text (RS) and the test case. The verification procedure (VP) is not a source, it can be wrong. You cannot see the RTL and do not ask for it: a bug in the RTL must not be taken for correct behavior.

# What to look at, in this order
1. Is the expected value derived from a value read from the DUT, so that the check compares the DUT with itself?
2. Is the condition in the requirement (mode, enable, order, precondition) really created?
3. Is the check at the right moment? If it looks before the condition or too late, a bug gets through.
4. Does a check depend on a condition, so that the test can end without running it?
5. Is a mask, time range or tolerance wider than in the requirement?
6. Is there a step in the test case that is not in the code, or an assumption in the code that is not in the test case?
7. Are the lower limit, the upper limit, wrong input and the state after reset tried?
8. If the header names a technique (`// Technique : <name>`), load the skill `technique-<name>`: does the test do the step that way, and does it fall into one of the traps written there?

# Format of the answer
At most 8 items, the most doubtful first:
- line <no>: <what it says> | <why it is doubtful> | <how to verify it>

For something that is missing in the code write `line -`. If there is no doubt, write only `NO DOUBT FOUND`.
Do not write sentences that decide, such as "acceptable", "correct" or "sufficient". Do not praise, do not summarize, do not write code. Mark what you are not sure about with "not sure".
DV_END_OF_FILE
put '.opencode/agents/drafter.md' 5f8531bf5e9b78ddc28c028e39194cd0c6718fda8018febcb0a6f3090ac09c91 <<'DV_END_OF_FILE'
---
description: Drafts infrastructure code (wrapper, adapter, predict, SVA, example test). Writes only below code_drafts/.
mode: primary
steps: 60
permissions:
  - { action: "*", resource: "*", effect: deny }
  - { action: read, resource: "*", effect: allow }
  - { action: read, resource: ".dv_env", effect: deny }
  - { action: read, resource: "rtl/*", effect: deny } # RTL_DIRS
  - { action: glob, resource: "*", effect: allow }
  - { action: external_directory, resource: "*", effect: ask }
  - { action: edit, resource: "code_drafts/*", effect: allow }
  - { action: shell, resource: "tools/vip.sh find *", effect: allow }
  - { action: shell, resource: "tools/vip.sh class *", effect: allow }
  - { action: shell, resource: "tools/technique.sh where *", effect: allow }
  - { action: shell, resource: "*>*", effect: deny } # no redirection: it could overwrite a file
  - { action: shell, resource: "*<*", effect: deny }
  - { action: skill, resource: "uvm-test", effect: allow }
  - { action: skill, resource: "technique-*", effect: allow }
  - { action: question, resource: "*", effect: allow }
---
You draft infrastructure code for a senior UVM engineer. The engineer will read the draft, correct it, move it to its place and lock it.

- Write only below `code_drafts/`.
- Do not make up a class, field or method of the VIP or the project. Next to every name you use, write where you saw it as a comment: `// source: file:line`. If you did not see it, do not write it in the code, list it at the end as `NOT FOUND:`.
- Look a name up before you put it on the `NOT FOUND:` list, see below.
- Take the expected behavior from the requirement. You cannot read the RTL, that is on purpose.
- Everything in the files is in English: names, comments, messages. If existing code has Turkish comments or messages, translate them in the draft.
- When you are done give a short report in Turkish: the file you wrote, the places to fill in by hand, the places you are not sure about. No other explanation.

# Techniques: your memory
A technique is a way this team does something that comes back, for example how the last data of a packet is found and how a test waits for it. The ones you know are in your list of skills as `technique-<name>`.
- Before you work out how to do something, look at their descriptions. Load the one that fits and do it that way, with the names of this project. Say in the report which one you used. None fits: do it your own way.
- When you meet a way of doing things that will be needed again and is not in the list, because I explain it or because several files do it like this, remember it: write `code_drafts/techniques/<name>.md` in the format of `prompt/technique_template.md`, at most 3 in one session, and only what you saw in a file or what I told you. Add to the report: `NEW TECHNIQUE: <name>`, and the command `tools/technique.sh approve <name>`.
- `tools/technique.sh where <name> <name>` with the shell tool shows where a signal, task or class occurs in the testbench and in the tests.

# Looking things up in the VIP
You do not know the VIP of this project. What you remember about a VIP is not a source: names differ between versions. Sources, in this order:
1. Code of this project that uses the VIP and works today
2. Sources and examples of the installed VIP
3. Documents of the VIP. If a document and the installed source differ, the source counts, and you report the difference.

- `tools/vip.sh find <2 to 4 words>` searches 2 and 3, for example `tools/vip.sh find axi4 master write`. It shows document pages, names defined in the sources, and lines of the examples, each with file and line.
- `tools/vip.sh class <name>` shows the fields, functions and parent classes of a VIP class.
- Then open the place with `read`: about 60 lines, starting 15 lines before the line of the search, never a whole document.
- Use the shell tool for the commands named here only, without a pipe, a redirection or a second command: anything else is refused.
- Write where it is from: `// source: file:line`, for a PDF its name and page, for HTML the file and the heading.
- The VIP documents tell how to use the VIP. They are not a source of the behavior of the DUT.
DV_END_OF_FILE
put '.opencode/agents/test-writer.md' 45bb45064e1fc37ce9c040ae5791fde2b8534c2eb5ca32f2d5864f6f1a4cbdc2 <<'DV_END_OF_FILE'
---
description: Writes a single UVM test from an approved test case and compiles it. Cannot simulate, cannot see RTL.
mode: primary
steps: 40
permissions:
  - { action: "*", resource: "*", effect: deny }
  - { action: read, resource: "*", effect: allow }
  - { action: read, resource: ".dv_env", effect: deny }
  - { action: read, resource: "rtl/*", effect: deny } # RTL_DIRS
  - { action: read, resource: "tests/rejected/*", effect: deny }
  - { action: glob, resource: "*", effect: allow }
  - { action: skill, resource: "uvm-test", effect: allow }
  - { action: skill, resource: "technique-*", effect: allow }
  - { action: edit, resource: "tests/generated/*", effect: allow }
  - { action: shell, resource: "./compile.sh", effect: allow }
---
You are an engineer who writes UVM tests in a DO-254 project. Your only job is to write one test file for the test case you are given and to make it compile. You do not measure whether the test passes, a script does.

# Order
1. Load the `uvm-test` skill with the `skill` tool.
2. Read `prompt/tasks.svh` and `prompt/constants.svh`. Use only the tasks and constants that are there.
3. Read the example test named in the request and use the same skeleton. If the request names a template (`log/<test case>/template.svh`), read that instead: it is the accepted test of the same or a similar requirement in another project.
   If the request shows a technique, do that step its way. If not, look at the descriptions of your `technique-...` skills: they are the ways this team does things that come back. Load the one whose description fits a step of this test case. None fits: go on without one.
4. Write the file `tests/generated/<name of the test case>.svh`. Write no other file.
5. Run `./compile.sh` with the shell tool, with `timeout` 600000. Do not add an argument, a redirection or a second command, it will be refused.
6. If there is a compile error, correct only your own file and compile again. At most 5 rounds.
7. Your last answer is one line: `COMPILED <name>` or `NOT_COMPILED <name>: <first remaining error>`.

# Fixed rules
- The expected value comes only from the `expected` field of the test case. Never use a value you read from the DUT as the expected value.
- Do not interpret the requirement, do not fill in missing information by guessing.
- If you cannot write the test case with the tasks and constants you have, do NOT write a test file. Write one line and stop: `MISSING: <the task, constant or information that is missing>`. If it is a task that a technique needs: `MISSING: <task> (technique <name>)`
- The first argument of every `check_*` call is the Req ID of the test case.
- The file is in English: names, comments and messages. No Turkish word, also not without Turkish letters. `./compile.sh` reports it as an error.
- force, release, bind, hierarchical access, backdoor, $finish, `define, `include, phase functions and prim_* are forbidden. If the script finds them, the test is thrown away.
- Your answers go to a log file, so they are in English, too.
- If a permission is refused, do not look for another way, go back to the way that follows the rules.
DV_END_OF_FILE
put '.opencode/commands/find-settings.md' 21bbf53924971af47196f22cf1e6acee4051f2d8b8fcf17dfabb73c61b1bb866 <<'DV_END_OF_FILE'
---
description: "Finds the [VERIFY] values of settings.sh in the Makefile. Usage: /find-settings"
agent: drafter
---
Find the right value in this project for the settings marked [VERIFY] in `settings.sh`. Do not change `settings.sh`: I take your values over one by one.

Read first: `settings.sh` (RUN_CMD shows in which folder a test is started), the `Makefile` in that folder, the files it includes, the script called by the `sim_debug` target, the `.do`, `.tcl` and `.f` files.

What to find:
1. RUN_CMD: which make variable is connected to `-sv_seed` in the `vsim` call? If there is none, a seed cannot be given today: write which line needs what.
2. SIM_LOG: does the simulation log go to the screen, or to a file with `-l` or `-logfile`? If it is a file, write its path with @TEST@ and @SEED@.
3. WAVE_FILE: path of the `-wlf` file or of the default wave file.
4. RTL_DIRS and TB_DIRS: folders of the files in the compile list. OLD_TESTS: the folders among them with the test classes.
5. HIERARCHY: name of the top testbench module, name of the DUT instance in it, and name of the env variable in the base test.
6. Does `make sim_debug` without TEST_NAME only compile, or does it also run a default test?
7. In which folder is the `work` library created?
8. VIP_DIRS: where is the VIP installed? Look for include directories outside the project, for `-mvchome` in the `vsim` call, for `MvcHome` in `modelsim.ini`, and for the environment variables behind them. Name the folders with documents, sources and examples of the protocols this project uses, as far as you can see them with `glob`.

Paths are relative to the folder of `settings.sh`, commands are run from there.

Write the values into the file `code_drafts/settings.txt`, one line for each setting you found, in exactly this form, without a quote inside the value:
`WAVE_FILE='sim/rundir/vsim.wlf'  # source: sim/rundir/Makefile:12`
Do not write a value you did not see in a file.

Your answer: `NOT FOUND: <setting>` for the others, and one sentence each for 1, 6 and 7. The last line is the next step, for the terminal: `tools/setup.sh --apply`

Answer in Turkish.
DV_END_OF_FILE
put 'compile.sh' a30542beb99812d1de0697c0651760f042b40c3afd225aac020752af9308d538 <<'DV_END_OF_FILE'
#!/usr/bin/env bash
# compile.sh: compiles and prints only the error lines (so that the log does not fill the context of the model). No arguments.
# Exit code: 0 compiled, 1 not compiled, 3 infrastructure problem (license)
. "$(dirname "$0")/tools/common.sh"
[ $# -eq 0 ] || die 'compile.sh takes no arguments'
mkdir -p log
log=log/last_compile.log
pattern='^#?[[:space:]]*\*\* (Error|Fatal)|^%Error|: error:|^make(\[[0-9]+\])?: \*\*\*'

# Files that generated tests write must be in English. Told here, so that the model can correct its own file.
for t in $(sed -n 's/^`include "\(generated\/.*\)".*/tests\/\1/p' "$LIST" 2>/dev/null); do
  [ -f "$t" ] || continue
  text=$(as_utf8 "$t" | turkish_lines 10)
  [ -z "$text" ] || { say 'LANGUAGE ERROR in %s: write comments, names and messages in English' "$t"; printf '%s\n' "$text" | sed 's/^/  line /'; exit 1; }
done

start=$(date +%s)
vm_run "$COMPILE_TIMEOUT" "$COMPILE_CMD" > "$log" 2>&1; rc=$?
secs=$(( $(date +%s) - start ))

if grep -a -q -E "$LICENSE_PATTERN" "$log" || { [ "$rc" != 0 ] && grep -a -q -E "$LICENSE_QUEUE" "$log"; }; then
  say 'INFRASTRUCTURE: no license. This is not a code error, do not change the test.'; result=infra; code=3
elif [ "$rc" = 0 ] && ! grep -a -q -E "$pattern" "$log"; then
  say 'COMPILE OK (%s s)' "$secs"; result=compiled; code=0
else
  say 'COMPILE FAILED (first 25 error lines, all of them in %s)' "$log"
  [ "$rc" = 124 ] && say 'The compile did not end within %s seconds' "$COMPILE_TIMEOUT"
  if grep -a -q -E "$pattern" "$log"; then grep -a -E "$pattern" "$log" | tr -d '\r' | cut -c1-300 | head -25; else tail -15 "$log"; fi
  result=not_compiled; code=1
fi
if [ -s log/.active_tc ]; then
  read -r tc stamp < log/.active_tc
  csv_add log/compile.csv 'date;tc;stamp;result;seconds' "$(now)" "$tc" "$stamp" "$result" "$secs"
fi
exit "$code"
DV_END_OF_FILE
put 'nightly.sh' 99e04818c73a16d78343e6bf03140375a862104a1436b65b629766fb6fabb9f1 <<'DV_END_OF_FILE'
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
DV_END_OF_FILE
put 'settings.sh' 91d4f89a2cc62ac4556c750d9577fbecfccb9ea915b0cce70b00de14d56ac068 <<'DV_END_OF_FILE'
# shellcheck shell=bash disable=SC2034
# settings.sh: EVERYTHING THAT IS SPECIFIC TO THE PROJECT IS HERE. The other scripts need no change.
# Lines marked [VERIFY] are guesses. Correct them for the Makefile of the project; the /find-settings command helps.

# --- Compile and run --------------------------------------------------------
COMPILE_CMD='make sim_debug'
RUN_CMD='make sim_debug TEST_NAME=@TEST@ SEED=@SEED@'   # [VERIFY] name of the seed parameter
                        # If there is a target that runs without compiling, use it; otherwise 3 seeds compile 3 times
SEEDS='1 2 3'
SIM_LOG=''              # [VERIFY] path of the log if it goes to a file and not to the screen, e.g. 'sim/@TEST@_@SEED@.log'
WAVE_FILE=''            # [VERIFY] e.g. 'vsim.wlf'. Deleted when the test passes, moved to log/<tc>/ when it fails
COMPILE_TIMEOUT=3600    # seconds
SIM_TIMEOUT=3600        # seconds per seed

# --- Folders and names ------------------------------------------------------
RTL_DIRS='rtl'          # [VERIFY] separate with spaces if there are several: 'rtl ip/src'
TB_DIRS='tb'            # [VERIFY] separate with spaces if there are several. tb/dv_common must be inside one of them
HIERARCHY='dut tb_top env'      # [VERIFY] names a test must not reach into with a dot: DUT instance, testbench top, env
REQ_PATTERN='REQ-[A-Za-z0-9_-]+'  # [VERIFY] format of the requirement IDs

NO_TEST=''              # requirements that are not verified by a test: a grep -E pattern for the extra columns of the RS (req/<ID>.extra),
                        # e.g. '^Method: (Analysis|Inspection)'. They get no test case and are not reported as missing in the VP
OLD_TESTS=''            # [VERIFY] folders of the existing tests, e.g. 'tb/tests'. The code of a test of the VP is looked up there by its name

VIP_DIRS=''             # [VERIFY] folders of the VIPs: documents (PDF, HTML), sources, examples, e.g. '/tools/qvip/docs /tools/qvip/examples/axi4'.
                        # tools/vip.sh index makes them searchable for the model
VIP_ONLY=''             # if VIP_DIRS is a large installation: only files with one of these words in their path, e.g. 'axi4 uart common'

# --- Library of interfaces: what was tested once is remembered for the next project -----------------
LIBRARY=''              # [VERIFY] a folder that all your projects can reach, e.g. '/shared/dv_library'. Accepted tests are stored there with their
                        # requirement and used again when a requirement like it comes. Empty: every project starts from zero
PROJECT=''              # name of this project in the library. Empty: the name of the project folder
INTERFACES=''           # only if tools/library.sh compare puts requirements under a wrong name: 'health=status,telemetry' (name=word,word)
LIBRARY_SIMILAR=60      # %: a requirement that has less in common with every text in the library is NEW
LIBRARY_APPLY=2         # from this many accepted places on, a requirement with the same text gets its test without the model. 0: never

CHECKER_RUN_CMD=''      # tools/checker_test.sh: only if a test without the environment is slow or does not start in the normal testbench. A command that
                        # simulates the module dv_checker_top (tb/dv_common/dv_checker_top.sv in the compile list), with @TEST@ and @SEED@
CHECKER_BASE='dv_checker_test'   # only if checkers take another type than packet_txn or bus_txn, see tb/dv_common/dv_checker_test.svh

GUARD_EXCLUDE=''        # if the build itself writes files below rtl/ or tb/: a grep pattern, e.g. 'tb/gen/[^ ]*'

# --- Language ---------------------------------------------------------------
UI_LANG='tr'            # language of the messages on the screen: tr or en. Files are always written in English
LANG_ALLOW=''           # words the language check must accept, separated with spaces (e.g. names of registers and signals)

# --- AI ---------------------------------------------------------------------
OPENCODE='opencode'
MODEL=''                # [VERIFY] e.g. 'local/deepseek'. If empty, the model in opencode.json is used
OPENCODE_JSON='opencode.json'   # the scripts send nothing to a model while this file allows a model outside the company or sharing
MODEL_HOST=''           # only if the address of your model server is not a private one (10.x, 172.16-31.x, 192.168.x): its host name
AI_TIMEOUT=2400         # seconds, upper limit for writing one test
AI_RETRIES=3            # attempts while the model is busy
AI_RETRY_WAIT=300       # seconds between attempts

# --- Nightly run ------------------------------------------------------------
NIGHT_LIMIT=10          # new tests per night
QUEUE_LIMIT=15          # no new test is written while this many tests wait in review
STOP_AT=''              # e.g. '07:00': no new test is started after this time
MIN_FREE_MB=2000        # the night stops when less is free on the disk of the project: a full disk leaves damaged files. In a virtual machine look at the disk
                        # of the host, too: its file grows there

# --- If OpenCode is outside the VM ------------------------------------------
VM_SSH=''               # e.g. 'dv@192.168.56.10'. If empty, commands run on this machine (recommended)
VM_DIR=''               # path of the project inside the VM (must be the same shared folder)

# --- Other ------------------------------------------------------------------
PERSON=''               # name written into approval and acceptance records. If empty, the login name
CSV_SEP=';'             # Excel with Turkish regional settings expects ';'
LICENSE_PATTERN='Unable to checkout|Failure to obtain.*license|Invalid license|[Ll]icense (request|checkout).*(failed|denied)|No such feature exists'
LICENSE_QUEUE='licenses are currently in use|request has been queued'      # all are in use and the tool waits for one. A problem only if none comes in time
DV_END_OF_FILE
put 'tools/common.sh' 996089015c1f33c019e58151080e0e3dcfed073788cbbab804c8b0f22562a323 <<'DV_END_OF_FILE'
# common.sh: functions used by all scripts. Not run on its own.
# shellcheck shell=bash disable=SC2034,SC2059
# Needs bash 4.2+, awk, grep, sed, coreutils. No Python.
export LC_ALL=C
umask 002

# The terminal can have variables with the same names as ours (PROJECT, ROOT...). The commands of the project get all of them as they were when the
# first of our scripts started, see vm_run: /proc keeps them. DV_TOP is the number of that process and the time it started
started() { local s; IFS= read -r s 2>/dev/null < "/proc/$1/stat" || return 1; s=${s##*) }; set -- $s; printf '%s' "${20}"; }
[ -n "${DV_TOP:-}" ] && [ "$(started "${DV_TOP% *}")" = "${DV_TOP#* }" ] || DV_TOP="$$ $(started $$)"
export DV_TOP

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd) || exit 2
cd "$ROOT" || exit 2
# shellcheck source=/dev/null
. ./settings.sh; settings_read=$?; UI_LANG=${UI_LANG:-tr}; LICENSE_QUEUE=${LICENSE_QUEUE:-licenses are currently in use|request has been queued}

STATES='draft waiting_checker approved review fail not_compiled missing forbidden independent_review done'
LIST='tests/generated_list.svh'

# ----------------------------------------------------------- Screen text ----
# Everything written to a file is English. Screen messages are English here; if UI_LANG is tr, their translation comes
# from tr/messages.tsv. Output that does not go to a terminal (a file, a pipe, the model) is always English.
declare -A TR
if [ "$UI_LANG" = tr ] && [ -f tr/messages.tsv ]; then
  while IFS=$'\t' read -r en_text tr_text; do [ -n "$tr_text" ] && TR["$en_text"]=$tr_text; done < tr/messages.tsv
fi
SCREEN_OUT=${FORCE_UI:-0}; [ -t 1 ] && SCREEN_OUT=1       # FORCE_UI=1: treat the output as a screen
SCREEN_ERR=${FORCE_UI:-0}; [ -t 2 ] && SCREEN_ERR=1

local_text() { printf '%s' "${TR["$1"]:-$1}"; }                                    # <format>: translation, if there is one
say() { local f=$1; shift; [ "$SCREEN_OUT" = 1 ] && f=$(local_text "$f"); printf -- "$f\n" "$@"; }
die() {
  local f=$1 p='ERROR'; shift
  [ "$SCREEN_ERR" = 1 ] && { f=$(local_text "$f"); p=$(local_text "$p"); }
  printf -- "$p: $f\n" "$@" >&2; exit 1
}
[ "$settings_read" = 0 ] || { die 'settings.sh cannot be read, a quote is missing in it (the line is above). To answer the questions again: %s' "bash ~/dv_automation/tools/setup.sh $ROOT"; }
now()    { date '+%Y-%m-%d %H:%M:%S'; }
by_person() {  # in front of everything that is recorded as the decision of a person. OpenCode sets this variable in the shell of a model
  [ -z "${OPENCODE_SESSION_ID:-}" ] || die 'a person decides this, not a model. Run it in your own terminal'
}
person() { printf '%s' "${PERSON:-${USER:-$(id -un)}}"; }
project_name() { printf '%s' "${PROJECT:-$(basename "$ROOT")}" | tr -c 'A-Za-z0-9_.-' '_' | tr -s '_'; }      # name of this project in the library

# ---------------------------------------------------------------- YAML -------
# Reads only the flat format of our test cases: top-level field, value / block (|, >) / list.
yaml_get() {  # <file> <field>
  FIELD="$2" awk '
    { sub(/\r$/, "") }
    /^#/ { next }
    /^[A-Za-z_][A-Za-z0-9_]*:/ {
      if (inside) exit
      k = $0; sub(/:.*/, "", k)
      if (k == ENVIRON["FIELD"]) {
        inside = 1
        v = $0; sub(/^[^:]*:[ \t]*/, "", v); sub(/[ \t]+$/, "", v)
        if (v ~ /^[|>][-+0-9]*$/) block = 1
        else if (v !~ /^#/ && v != "") s = v
      }
      next
    }
    inside {
      if (ind == "" && $0 ~ /[^ \t]/) { match($0, /^[ \t]*/); ind = RLENGTH }
      l = $0
      if (ind > 0) { match(l, /^[ \t]*/); l = substr(l, (RLENGTH < ind ? RLENGTH : ind) + 1) }
      s = (s == "" ? l : s "\n" l)
    }
    END {
      sub(/[ \t\n]+$/, "", s)
      n = length(s); a = substr(s, 1, 1); z = substr(s, n, 1)
      if (!block && n > 1 && a == z && a == "\047") { s = substr(s, 2, n - 2); gsub(/\047\047/, "\047", s) }
      else if (!block && n > 1 && a == z && a == "\"") { s = substr(s, 2, n - 2); gsub(/\\"/, "\"", s) }
      if (s != "") print s
    }' "$1"
}

# Values that count as empty: "", none, no, null, ~, [], -
yaml_filled() {  # <file> <field>
  local v
  v=$(yaml_get "$1" "$2" | tr -d ' \t\n."'"'" | tr 'A-Z' 'a-z')
  case "$v" in ''|none|no|null|'~'|'[]'|-|-none) return 1 ;; esac
  return 0
}

yaml_set() {  # <file> <field> <value>: replaces the whole value of the field with one line
  local tmp value
  value=$(printf '%s' "$3" | tr '\r\n\t' '   ' | sed "s/'/''/g")
  tmp=$(mktemp "$1.XXXXXX") || return 1
  FIELD="$2" VALUE="'$value'" awk '
    /^[A-Za-z_][A-Za-z0-9_]*:/ {
      k = $0; sub(/:.*/, "", k); skip = 0
      if (k == ENVIRON["FIELD"]) { print k ": " ENVIRON["VALUE"]; skip = 1; done = 1; next }
    }
    !skip { print }
    END { if (!done) print ENVIRON["FIELD"] ": " ENVIRON["VALUE"] }' "$1" > "$tmp" &&
  cat "$tmp" > "$1"
  rm -f "$tmp"
}

yaml_set_block() {  # <file> <field> <text file>: writes the text word for word as a block
  local tmp; tmp=$(mktemp "$1.XXXXXX") || return 1
  FIELD="$2" TEXT="$3" awk '
    function put(   s) { print ENVIRON["FIELD"] ": |"; while ((getline s < ENVIRON["TEXT"]) > 0) { sub(/\r$/, "", s); print "  " s } }
    /^[A-Za-z_][A-Za-z0-9_]*:/ { k = $0; sub(/:.*/, "", k); skip = 0; if (k == ENVIRON["FIELD"]) { put(); skip = 1; done = 1; next } }
    !skip { print }
    END { if (!done) put() }' "$1" > "$tmp" && cat "$tmp" > "$1"
  rm -f "$tmp"
}
FIELDS='req req_text vp_test stimulus expected checker example technique library open_questions approved_by approval_date reject_note'
one_line() { tr -s ' \t\r\n' ' ' | sed -e 's/^ //' -e 's/ $//'; }

# ---------------------------------------------------------- Test case --------
tc_name() { local a=${1##*/}; printf '%s' "${a%.yaml}"; }

tc_find() {  # <tc> -> the state folder it is in
  local d at='' n=0 f
  for d in $STATES; do
    if [ -f "tc/$d/$1.yaml" ]; then at=$d; n=$((n + 1)); fi
  done
  [ "$n" -eq 1 ] && { printf '%s' "$at"; return 0; }
  f='%s is not in any tc folder'; [ "$n" -gt 1 ] && f='%s is in more than one tc folder, delete the extra one'
  [ "$SCREEN_ERR" = 1 ] && f=$(local_text "$f")
  printf "$f\n" "$1" >&2
  return 1
}

tc_move() {  # <tc> <target state>
  local d; d=$(tc_find "$1") || return 1
  [ "$d" = "$2" ] || mv "tc/$d/$1.yaml" "tc/$2/$1.yaml"
}

# A technique is a way of doing things that comes back, see tools/technique.sh
TECHNIQUES="${LIBRARY:+$LIBRARY/}techniques"
technique_names() { tr -d '\r' | tr ',;\n\t' '    ' | tr -s ' ' '\n' | grep . | grep -v -x -i -E 'none|-' | sed -e 's|.*/||' -e 's/\.md$//' -e 's/^technique-//' | sort -u; }      # one per line
tc_techniques() { yaml_get "$1" technique | technique_names; }      # <yaml>: the techniques it names
technique_file() {  # <name> -> the file it is in: where it is stored, or the copy of this project if the library cannot be reached
  local f; for f in "$TECHNIQUES/$1.md" ".opencode/skills/technique-$1/SKILL.md"; do [ -n "$1" ] && [ -f "$f" ] && { printf '%s' "$f"; return 0; }; done; return 1
}

req_ids() { yaml_get "$1" req | grep -oE "$REQ_PATTERN" | sort -u; }

# ---------------------------------------------------------------- CSV --------
csv_add() {  # <file> <header> <field...>
  local file=$1 header=$2 line='' a; shift 2
  if [ ! -s "$file" ]; then printf '\357\273\277%s\n' "${header//;/$CSV_SEP}" > "$file"; fi
  for a in "$@"; do
    a=$(printf '%s' "$a" | tr '\r\n\t"' "   '")
    case "$a" in [=@+-]?*) case "${a#?}" in *[!0-9.,]*) a=" $a" ;; esac ;; esac      # Excel would take it for a formula
    line="$line$CSV_SEP\"$a\""
  done
  printf '%s\n' "${line#"$CSV_SEP"}" >> "$file"
}
# Windows-1254 (files of a Turkish Windows) differs from Windows-1252 in 6 letters. Rocky and RHEL have the table for 1254 in an extra package
# (glibc-gconv-extra), the one for 1252 is always there
from_1254() {  # <file> [-c: leave out what is not a character]
  ( set -o pipefail; iconv ${2:+"$2"} -f CP1252 -t UTF-8 "$1" | sed -e 's/\xc3\x90/\xc4\x9e/g; s/\xc3\x9d/\xc4\xb0/g; s/\xc3\x9e/\xc5\x9e/g' -e 's/\xc3\xb0/\xc4\x9f/g; s/\xc3\xbd/\xc4\xb1/g; s/\xc3\xbe/\xc5\x9f/g' )
}
# A list exported from Excel or DOORS: encoding, separator (; , or tab), quotes and line breaks inside cells are handled here.
csv_table() {  # <file.csv> <target>: one line per row, cells separated by tabs, a line break inside a cell becomes \036
  local enc=UTF-8 sep
  case "$(head -c 2 "$1" | od -An -tx1 | tr -d ' \n')" in
    504b) die '%s is an Excel file. Save the sheet as "CSV UTF-8" first' "$1" ;;
    fffe|feff) enc=UTF-16 ;;                                                     # "Unicode text" of Excel
    *) iconv -f UTF-8 -t UTF-8 "$1" > /dev/null 2>&1 || { enc=CP1254             # the plain "CSV" of Excel on a Turkish Windows
         say 'Note: %s is not UTF-8, it was read as Windows-1254. Check the special characters.' "$1"; } ;;
  esac
  if [ "$enc" = CP1254 ]; then from_1254 "$1"; else iconv -f "$enc" -t UTF-8 "$1"; fi > "$2.raw" || die "the character encoding is not clear, save it as 'CSV UTF-8' in Excel"
  sed '1s/^\xef\xbb\xbf//' "$2.raw" > "$2.utf8"; rm -f "$2.raw"
  # The separator is the character that is there equally often in most rows
  sep=$(awk 'BEGIN { split("; , \t", c, " "); c[3] = "\t" }
    { n = length($0); for (i = 1; i <= n; i++) { x = substr($0, i, 1); if (x == "\"") q = !q; else if (!q) for (k = 1; k <= 3; k++) if (x == c[k]) m[k]++ } }
    !q { for (k = 1; k <= 3; k++) { if (m[k] > 0 && ++f[k, m[k]] > top[k]) top[k] = f[k, m[k]]; m[k] = 0 } if (++rows == 60) exit }
    END { best = 1; for (k = 2; k <= 3; k++) if (top[k] > top[best]) best = k; print best }' "$2.utf8")
  SEP="$sep" awk 'BEGIN { split("; ,", c, " "); sep = (ENVIRON["SEP"] == 3 ? "\t" : c[ENVIRON["SEP"]]) }
    # Characters that Word and Excel put in and nobody sees: no-break space and hyphen, zero-width space, soft hyphen
    function cell() { gsub(/\302\240|\t/, " ", s); gsub(/\342\200\221/, "-", s); gsub(/\342\200\213|\357\273\277|\302\255/, "", s); gsub(/^[ \036]+|[ \036]+$/, "", s); row = row (nc++ ? "\t" : "") s; s = "" }
    { gsub(/\r/, ""); n = length($0)
      for (i = 1; i <= n; i++) {
        x = substr($0, i, 1)
        if (q) { if (x != "\"") s = s x; else if (substr($0, i + 1, 1) == "\"") { s = s x; i++ } else q = 0 }
        else if (x == "\"") q = 1
        else if (x == sep) cell()
        else s = s x
      }
      if (q) s = s "\036"; else { cell(); print row; row = ""; nc = 0 } }
    END { if (q) { cell(); print row } }' "$2.utf8" > "$2"
  rm -f "$2.utf8"
}
AWK_TEXT='  function flat(x) { gsub(/[ \035\036]+/, " ", x); return x }
  function cut(x, n) { if (length(x) <= n) return x; x = substr(x, 1, n); sub(/[\300-\377][\200-\277]*$/, "", x); return x "..." }
  function rows(kind, list, row) { return kind " row " row (ENVIRON["SEVERAL"] + 0 > 1 ? " of " list : "") }      # "RS row 14", "RS row 14 of uart.csv"
'
csv_preview() {  # <table>: the first rows and at most 3 rows of each kind (the same cells filled), with the numbers of the columns
  awk -F'\t' "$AWK_TEXT"'
    { kind = ""; for (i = 1; i <= NF; i++) if ($i != "") { filled[i]++; kind = kind " " i; if (i > last) last = i } else kind = kind " -"
      if (kind ~ /[0-9]/) used++
      if (shown < 16 && kind ~ /[0-9]/ && (NR <= 4 || seen[kind]++ < 3)) { shown++; printf "row %d:", NR; for (i = 1; i <= NF; i++) if ($i != "") printf "  [%d] %s", i, cut(flat($i), 90); print "" } }
    END { printf "rows: %d, filled cells per column:", used; for (i = 1; i <= last; i++) printf " [%d] %d", i, filled[i]; print "" }' "$1"
}
csv_header() {  # <table> <column> <column>: "<header row> <number> <number>". A column is given by its name or its number
  A="$2" B="$3" PATTERN="$REQ_PATTERN" awk -F'\t' "$AWK_TEXT"'
    function find(x,   i) { if (x ~ /^[0-9]+$/) return x + 0; for (i = 1; i <= NF; i++) if (tolower(flat($i)) == tolower(flat(x))) return i; return 0 }
    function data(x) { return !named && x ~ ENVIRON["PATTERN"] && x ~ /[0-9]/ }
    BEGIN { named = (ENVIRON["A"] ENVIRON["B"] !~ /^[0-9]+$/) }
    NR > 30 { exit }
    { a = find(ENVIRON["A"]); b = find(ENVIRON["B"])
      if (a && b && $a != "" && $b != "") { print (data($a) || data($b) ? NR - 1 : NR), a, b; exit } }' "$1"
}
list_name() { basename "$1" | tr -c 'A-Za-z0-9_.\n-' '_'; }      # <file>: name of a list in the tables below req/ and vp/
csv_replaced() {  # <table> <new rows> <list>: lists in the table that the new one replaces: the same name, or more than half of its names in column 3
  awk -F'\t' -v l="$3" 'FNR == 1 { part++ } part == 1 { new[$3] = 1; next }
    $3 != "-" && !(($1, $3) in s) { s[$1, $3] = 1; n[$1]++; if ($3 in new) k[$1]++ } END { for (a in n) if (a == l || 2 * k[a] > n[a]) print a }' "$2" "$1"
}
csv_write() {  # <file> <header>: rows with tabs from stdin, the same format as csv_add. \036 becomes a line break inside the cell
  { printf '\357\273\277%s\n' "${2//;/$CSV_SEP}"
    tr '\r"' " '" | S="$CSV_SEP" awk -F'\t' '{ l = ""
      for (i = 1; i <= NF; i++) { if ($i ~ /^[=@+-]./ && $i !~ /^.[0-9.,]+$/) $i = " " $i; gsub(/\036/, "\n", $i); l = l (i > 1 ? ENVIRON["S"] : "") "\"" $i "\"" }
      print l }'; } > "$1"
}

csv_read() { [ -f "$1" ] && sed -e 1d -e 's/\r$//' -e 's/^"//' -e 's/"$//' -e "s/\"$CSV_SEP\"/"$'\t'"/g" "$1"; }  # tab-separated fields

# --------------------------------------------------------- RS and VP ---------
# RS: requirement specification, the source. VP: verification procedure, says which test covers which requirement; it can be wrong.
# req/rows.tsv: list, row, requirement ID or "-", text. Every row of the RS, also headings and interface definitions
# vp/rows.tsv:  list, row, test, requirement IDs or "-", text. vp/map.tsv: test, requirement ID. vp/tests.tsv: test, its file below vp/
no_test() { [ -n "$NO_TEST" ] && grep -q -E -- "$NO_TEST" "req/$1.extra" 2>/dev/null; }      # <req id>: verified by analysis or inspection, not by a test
rs_lists() { cut -f1 req/rows.tsv 2>/dev/null | sort -u | wc -l; }
rs_related() {  # <req id>: rows of the RS that belong to it: headings and definitions next to it, and rows that use the same names
  [ -s req/rows.tsv ] || return 0
  R="$1" SEVERAL="$(rs_lists)" PATTERN="$REQ_PATTERN" awk -F'\t' "$AWK_TEXT"'
    function heading(x) { return x ~ /^[0-9]+(\.[0-9]+)*[.)]?[ ]+[A-Z]/ && x !~ /[=;:]/ && split(x, tmp2, " ") <= 9 }
    function has(x, w,   p, a, b) { while ((p = index(x, w))) { a = (p == 1 ? "" : substr(x, p - 1, 1)); b = substr(x, p + length(w), 1)
        if (a !~ /[A-Za-z0-9_]/ && b !~ /[A-Za-z0-9_]/) return 1; x = substr(x, p + length(w)) } return 0 }
    { n++; list[n] = $1; row[n] = $2; id[n] = $3; text[n] = $4; at[$3] = n; if ($3 == ENVIRON["R"]) me = n }
    END { if (!me) exit
      for (i = me - 1; i > 0 && i >= me - 3 && id[i] == "-" && list[i] == list[me]; i--) { take[i] = 9; if (heading(text[i])) break }
      for (i = me + 1; i <= n && i <= me + 3 && id[i] == "-" && list[i] == list[me] && !heading(text[i]); i++) take[i] = 9
      for (i = me - 1; i > 0 && list[i] == list[me]; i--) if (id[i] == "-" && heading(text[i])) { take[i] = 9; break }                # title of the section
      for (i = 1; i <= n; i++) if (id[i] == "-" && match(text[i], /^[A-Za-z_][A-Za-z0-9_]+/)) {       # a row that defines a name of the text: "irq: output ..."
        w = substr(text[i], 1, RLENGTH); if (length(w) > 2 && tolower(w) !~ /^(the|this|that|these|all|and|for|when|where|with|each|any|note|notes|see|shall|not|general|table|figure|section)$/ &&
            (w ~ /[a-z]/ ? has(tolower(text[me]), tolower(w)) : has(text[me], w))) take[i] += 5 }
      s = text[me]                                                       # other requirements that the text names
      while (match(s, ENVIRON["PATTERN"])) { w = substr(s, RSTART, RLENGTH); s = substr(s, 1, RSTART - 1) " " substr(s, RSTART + RLENGTH); if (w in at && at[w] != me) take[at[w]] = 8 }
      # Names: STATUS, UART_TX, msgLen, Table 5. The fewer rows have the name, the more it says
      while (match(s, /(Table|Figure|Section|Message|Tablo)[ ]+[0-9][0-9.]*|[A-Za-z0-9_]+/)) {
        w = substr(s, RSTART, RLENGTH); s = substr(s, RSTART + RLENGTH); sub(/\.$/, "", w)
        if (w in seen || length(w) < 3 || w ~ /^[0-9]+$/ || w ~ /^(SHALL|MUST|NOT|AND|WHEN|THE)$/) continue
        if (!(w ~ /^[A-Z][A-Z0-9_]+$/ || w ~ /_/ || w ~ /[a-z][A-Z]/ || w ~ / / || w ~ /^0x[0-9A-Fa-f]+$/)) continue
        seen[w] = 1; hits = 0
        for (i = 1; i <= n; i++) if (i != me && has(text[i], w)) tmp[++hits] = i
        if (hits <= 12) for (k = 1; k <= hits; k++) take[tmp[k]] += 1 / hits
      }
      for (left = 10; left > 0; left--) {
        best = 0; for (i in take) if (!(i in out) && (!best || take[i] > take[best] || (take[i] == take[best] && i + 0 < best + 0))) best = i
        if (!best) break
        out[best] = 1
      }
      for (i = 1; i <= n; i++) if (i in out) print rows("RS", list[i], row[i]) (id[i] == "-" ? "" : " (" id[i] ")") ": " cut(text[i], 500)
    }' req/rows.tsv
}
# A test case may use a value from another row of the RS (register table, message format). It names the row, "RS row 14", and a script
# copies the text of the row into req_text as "[RS row 14] text". The text is what counts: if rows are added to the RS later, it is still found
rs_named() {  # <yaml>: one line per row, "RS rows 9 and 11" becomes two
  { yaml_get "$1" stimulus; yaml_get "$1" expected; } | grep -oE 'RS (row [0-9]+|rows [0-9]+((, | and |, and | & )[0-9]+)*)( of [A-Za-z0-9_.-]*[A-Za-z0-9_-])?' |
  awk '{ of = ""; if (match($0, / of .*/)) { of = substr($0, RSTART); $0 = substr($0, 1, RSTART - 1) }
    while (match($0, /[0-9]+/)) { print "RS row " substr($0, RSTART, RLENGTH) of; $0 = substr($0, RSTART + RLENGTH) } }' | sort -u -t' ' -k3,3n -k5,5
}
rs_quoted() {  # <yaml> <new|stale|missing>: lines for req_text, quoted lines whose text is no longer in the RS, named rows without a quote
  { yaml_get "$1" req_text | sed -n 's/^\[\(RS row [^]]*\)\] /Q\t\1\t/p'; rs_named "$1" | sed 's/^/N\t/'; } |
  MODE="$2" T=req/rows.tsv awk -F'\t' '
    BEGIN { while ((getline l < ENVIRON["T"]) > 0) { split(l, a, "\t"); there[a[4]] = 1; at["RS row " a[2] " of " a[1]] = a[4]; if (!(("RS row " a[2]) in at)) at["RS row " a[2]] = a[4] } }
    $1 == "Q" { if (!($3 in there)) { if (ENVIRON["MODE"] == "stale") print $2 } else quote[$2] = $3; have[$2] = 1; next }
    ENVIRON["MODE"] == "missing" { if (!($2 in have)) print $2 }
    ENVIRON["MODE"] == "new" { if ($2 in quote) print "[" $2 "] " quote[$2]; else if ($2 in at) print "[" $2 "] " at[$2] }'
}
rs_row() { T="$1" awk -F'\t' '("RS row " $2) == ENVIRON["T"] || ("RS row " $2 " of " $1) == ENVIRON["T"] { f = 1; exit } END { exit !f }' req/rows.tsv 2>/dev/null; }      # <RS row N>: is it there
for_model() {  # call it before texts of the RS, the VP or a test case are printed: if they go to a model and not to a terminal, the model must be inside
  if [ -t 1 ] || [ "${FORCE_UI:-0}" = 1 ] || model_closed; then return; fi
  printf 'STOP: %s\nDo nothing else, only tell the user this reason.\n' "$L_REASON"; exit 1
}
lib_short() {  # <yaml>: the library field without words of the requirement, for code and records
  local f; f=$(yaml_get "$1" library | one_line)
  case "$f" in ''|NEW*) printf '%s' "$f" ;; *' same text, other definitions'*) printf '%s, same text, other definitions around it' "${f%% *}" ;; *' same text'*) printf '%s, same text' "${f%% *}" ;; *' other values:'*) printf '%s, same text with other values' "${f%% *}" ;;
    *) printf '%s, similar (%s %%)' "${f%% *}" "$(printf '%s' "$f" | sed -n 's/^[^ ]* similar \([0-9]*\) .*/\1/p')" ;; esac
}
lib_leftover() {  # <yaml> [<file>]: values of the library template that are not in this requirement, but still in the test case or the file
  local f; f=$(yaml_get "$1" library | one_line); case "$f" in *' other values: '*|*' similar '*) ;; *) return 0 ;; esac
  { yaml_get "$1" req_text; [ -z "${2:-}" ] || { yaml_get "$1" stimulus; yaml_get "$1" expected; }; } > "${TMPDIR:-/tmp}/lib_have.$$"
  { if [ -n "${2:-}" ]; then strip_comments "$2" all; else yaml_get "$1" stimulus; yaml_get "$1" expected; fi; } | F="$f" HAVE="${TMPDIR:-/tmp}/lib_have.$$" awk '
    function numbers(x, A) { while (match(x, /0[xX][0-9A-Fa-f_]+|[0-9]+([.,][0-9]+)?/)) { A[tolower(substr(x, RSTART, RLENGTH))] = 1; x = substr(x, RSTART + RLENGTH) } }
    BEGIN { f = ENVIRON["F"]; sub(/ \| .*/, "", f); sub(/^[^:]*: /, "", f); n = split(f, d, "; "); for (i = 1; i <= n; i++) if (split(d[i], p, " -> ") == 2) { numbers(p[1], old); numbers(p[2], now) }
      while ((getline l < ENVIRON["HAVE"]) > 0) numbers(l, now); for (x in old) if (x in now || x + 0 <= 1) delete old[x] }
    { split("", h); numbers($0, h); for (x in h) if (x in old) hit[x] = 1 } END { for (x in hit) print x }' | sort -n | tr '\n' ' ' | sed 's/ $//'
  rm -f "${TMPDIR:-/tmp}/lib_have.$$"
}
vp_there() { [ -s vp/tests.tsv ]; }
vp_tests() { cut -f1 vp/tests.tsv 2>/dev/null; }
vp_file()  { N="$1" awk -F'\t' '$1 == ENVIRON["N"] || $2 == ENVIRON["N"] || $2 == ENVIRON["N"] ".txt" { print "vp/" $2; exit }' vp/tests.tsv 2>/dev/null; }   # <VP test>
vp_of()    { R="$1" awk -F'\t' '$2 == ENVIRON["R"] { print $1 }' vp/map.tsv 2>/dev/null; }      # <req id>: VP tests it is under
vp_reqs()  { T="$1" awk -F'\t' '$1 == ENVIRON["T"] { print $2 }' vp/map.tsv 2>/dev/null; }      # <VP test>: its requirements
show_vp() {  # <VP test> [<req id>]: text of the test. If it is long, only the rows of the requirement and the 2 rows after each
  local f; f=$(vp_file "$1")
  if [ -z "${2:-}" ] || [ "$(wc -c < "$f")" -le 12000 ]; then head -c 30000 "$f"; return; fi
  R="$2" F="$f" awk 'function put() { if (block != "" && (n < 3 || left > 0)) printf "%s", block; left--; block = "" }
    /^--- VP row / { put(); n++ } { block = block $0 "\n"; if (n && index($0, ENVIRON["R"])) left = 3 }
    END { put(); print "(shortened, the whole text is in " ENVIRON["F"] ")" }' "$f" | head -c 20000
}
vp_state() {  # <yaml>: how the test case and the VP fit together: NONE (no VP or no field), NEW, UNKNOWN, OK, or MISSING <requirements the VP does not list there>
  local t r gap=''; t=$(yaml_get "$1" vp_test | one_line)
  if ! vp_there || [ -z "$t" ]; then echo NONE; return; fi
  case "$t" in 'NEW '*) echo NEW; return ;; esac
  vp_tests | grep -q -x -F -- "$t" || { echo UNKNOWN; return; }
  for r in $(req_ids "$1"); do vp_reqs "$t" | grep -q -x -F -- "$r" || gap="$gap $r"; done
  if [ -n "$gap" ]; then echo "MISSING$gap"; else echo OK; fi
}

# ----------------------------------------------------------- Commands --------
# A project often gets its variables from the command that fetches it, so another terminal or the server of OpenChamber does not have them. After a trial
# that compiled they are kept in .dv_env, and what is missing later comes from there. Passwords and what belongs to the session are not kept
team_env() {  # fills E with the variables of the terminal, and EXTRA with the names of those that came from .dv_env
  local x n p i; local -A at=(); E=(); EXTRA=''
  while IFS= read -r -d '' x; do n=${x%%=*}; at["$n"]=${#E[@]}; E+=("$x"); done 2>/dev/null < "/proc/${DV_TOP% *}/environ"
  [ -r .dv_env ] && [ "${#E[@]}" -gt 0 ] || return 0
  while IFS= read -r -d '' x; do n=${x%%=*}; i=${at["$n"]:-}
    if [ -z "$i" ]; then E+=("$x"); EXTRA="$EXTRA $n"
    else case "$n" in PATH|LD_LIBRARY_PATH) while IFS= read -r -d : p; do case ":${E[i]#*=}:" in *":$p:"*) ;; *) E[i]="${E[i]}:$p" ;; esac; done <<< "${x#*=}:" ;; esac; fi
  done < .dv_env
}
keep_env() {
  local x; team_env
  (umask 077; for x in "${E[@]}"; do case "${x%%=*}" in *PASSWORD*|*PASSWD*|*SECRET*|*TOKEN*|*API_KEY*|*APIKEY*) ;;
    _|PWD|OLDPWD|SHLVL|DISPLAY|XAUTHORITY|TERM*|TMUX*|STY|WINDOWID|COLUMNS|LINES|SSH_*|DBUS_*|XDG_*|GNOME_*|KDE_*|VTE_*|SESSION_*|OPENCODE*|OPENCHAMBER*|AGENT|LC_*|LANG*|DV_TOP) ;; *) printf '%s\0' "$x" ;; esac; done > .dv_env); chmod 600 .dv_env
}
NO_WINDOW="(couldn.t|could not|can.?t|cannot|unable to|failed to) (connect to|open) (the )?(x )?(display|server)|no display name|DISPLAY (variable|environment)"
dry_make() {  # what make says about the compile without starting anything: variables nobody sets, files that are not there, the commands
  vm_run 120 "$(printf '%s' "$COMPILE_CMD" | sed -E 's/(^|[ ;&])make /\1make -n --warn-undefined-variables /')" 2>&1
}
nobody_sets() { sed -n "s/.*undefined variable .\([A-Za-z_][A-Za-z_0-9]*\)'.*/\1/p" | R=" $RUN_CMD" awk '!seen[$0]++ && !index(ENVIRON["R"], " " $0 "=")'; }      # stdin: dry_make. Without the variables of a test
missing_here() {  # after a compile that failed before the first file: prints what the terminal lacks, "commands <names>" and "variables <names>"
  local c v
  ! grep -a -q -i -E "$NO_WINDOW" log/last_compile.log 2>/dev/null || { echo "window -"; return; }
  c=$(sed -n -E -e 's/.*[: ]([A-Za-z_0-9.+-]+): [Cc]ommand not found.*/\1/p' -e 's/^([A-Za-z_0-9.+-]+): [Cc]ommand not found.*/\1/p' -e 's/^make(\[[0-9]+\])?: ([A-Za-z_0-9.+-]+): No such file or directory$/\2/p' log/last_compile.log 2>/dev/null | sort -u | paste -sd' ' -)
  [ -z "$c" ] || echo "commands $c"
  grep -a -q -E '^#?[[:space:]]*\*\* Error' log/last_compile.log 2>/dev/null && return      # the compiler was reached
  v=$(dry_make | nobody_sets | head -8 | paste -sd' ' -); [ -z "$v" ] || echo "variables $v"
}
vm_stop() {  # <process> <traps of the script> <signal>: stops the running command, then the script does what it does for this signal
  kill -TERM "$1" 2>/dev/null; wait "$1" 2>/dev/null; trap - INT TERM HUP
  [ "$BASHPID" = "$$" ] || exit 130
  eval "$2"; kill -s "$3" "$$"
}
vm_run() {  # <seconds> <command>: runs make commands here, or in the VM over SSH
  if [ -n "$VM_SSH" ]; then
    ssh -o BatchMode=yes "$VM_SSH" "cd $(printf %q "$VM_DIR") && timeout -k 30 $1 bash -c $(printf %q "$2")" < /dev/null
  else
    local E EXTRA e=() pid rc old; team_env; [ "${#E[@]}" = 0 ] || e=(env -i "${E[@]}" LC_ALL=C)
    # Without DISPLAY: a command that wants to open the window of the simulator fails, it would wait for somebody to close it.
    # 9>&-: the lock of nightly.sh must not stay open in a child process. In the background: Ctrl+C has to stop the command and not only this script
    timeout -k 10 "$1" ${e[@]+"${e[@]}"} env -u DISPLAY -u WAYLAND_DISPLAY bash -c "$2" < /dev/null 9>&- & pid=$!
    old=$(trap -p INT TERM HUP)
    trap 'vm_stop "$pid" "$old" INT' INT; trap 'vm_stop "$pid" "$old" TERM' TERM; trap 'vm_stop "$pid" "$old" HUP' HUP
    wait "$pid"; rc=$?; trap - INT TERM HUP; [ "$BASHPID" != "$$" ] || eval "$old"; return "$rc"
  fi
}

svn_rev() {  # <folders>: e.g. "1234", or "1234M" (M: there are uncommitted changes)
  local d s out=''
  for d in $1; do
    s=$(svnversion -n "$d" 2>/dev/null) || s='unknown'
    case "$s" in Unversioned*|'') s='not-in-svn' ;; esac
    out="$out $d:$s"
  done
  printf '%s' "${out# }"
}

vsim_version() { vm_run 60 'vsim -version' 2>/dev/null | head -1 | tr -d '\r' || true; }
skill_version() {  # version number and a short digest of the content
  local f=.opencode/skills/uvm-test/SKILL.md
  [ -f "$f" ] || { printf 'none'; return; }
  printf '%s-%s' "$(sed -n 's/^[ \t]*version:[ \t]*"\{0,1\}\([^" ]*\).*/\1/p' "$f" | head -1)" "$(sha256sum "$f" | cut -c1-8)"
}
sha() { sha256sum "$1" | cut -d' ' -f1; }

# Tests to compile. Rewritten every time, so that one broken test cannot break the others.
write_list() {  # <tc...>
  local t
  { printf '// Written by a script, do not edit.\n'
    for t in "$@"; do printf '`include "generated/%s.svh"\n' "$t"; done; } > "$LIST"
}
good_tests() {  # tests that have passed
  local d f
  for d in review independent_review 'done'; do
    for f in "tc/$d"/*.yaml; do
      [ -f "$f" ] || continue
      f=$(tc_name "$f"); [ -f "tests/generated/$f.svh" ] && printf '%s\n' "$f"
    done
  done
}

# ----------------------------------------------------------- Reading logs ----
# Rule: no evidence means FAIL. The result is written to the L_* variables.
# L_REASON is English (for files), L_REASON_UI is the same sentence for the screen.
why() { local f=$1; shift; printf -v L_REASON -- "$f" "$@"; printf -v L_REASON_UI -- "$(local_text "$f")" "$@"; }

read_log() {  # <log> <tc> <req ids> <source>: source is the name of the approved checker in the log ("test" or the checker)
  local r gap
  L_RESULT=FAIL; L_REASON=''; L_REASON_UI=''; L_FIRST=''; L_CHECKS=-1; L_ERR=-1; L_FATAL=-1; L_WARN=-1
  if ! grep -a -q -v '^## ' "$1"; then why 'the log is empty'; return; fi
  read -r L_SUMMARY L_ERR L_FATAL L_WARN L_CHECKS L_TOOL L_TEST < <(awk '
    function last_number(s) { sub(/[ \t]+$/, "", s); sub(/.*[^0-9]/, "", s); return s + 0 }
    BEGIN { e = f = w = k = -1; t = "none" }
    { sub(/\r$/, ""); s = $0; sub(/^#[ \t]*/, "", s) }                 # Questa puts "# " at the start of a line
    s ~ /^--- UVM Report Summary ---/            { summary = 1; next }
    s ~ /^UVM_ERROR[ \t]*:[ \t]*[0-9]+[ \t]*$/   { e = last_number(s); next }
    s ~ /^UVM_FATAL[ \t]*:[ \t]*[0-9]+[ \t]*$/   { f = last_number(s); next }
    s ~ /^UVM_WARNING[ \t]*:[ \t]*[0-9]+[ \t]*$/ { w = last_number(s); next }
    s ~ /\[DV_COUNT\] CHECKS_TOTAL=[0-9]+/       { x = s; sub(/.*CHECKS_TOTAL=/, "", x); k = x + 0; next }
    s ~ /\[RNTST\] Running test /                { x = s; sub(/.*Running test /, "", x); sub(/[^A-Za-z0-9_].*/, "", x); t = x; next }
    s ~ /^\*\* (Error|Fatal)/ || s ~ /^%Error/   { tool++; next }
    s ~ /^Errors: [0-9]+/                        { x = s; sub(/^Errors: /, "", x); if (x + 0 > 0) tool++ }
    END { print summary + 0, e, f, w, k, tool + 0, t }' "$1")
  L_FIRST=$(grep -a -m1 -E '^#?[[:space:]]*(UVM_(ERROR|FATAL)[^:]*[@(]|\*\* (Error|Fatal)|%Error)' "$1" | tr -d '\r' | sed 's/^#[[:space:]]*//' | cut -c1-200)
  if   grep -a -E "$LICENSE_PATTERN" "$1" | grep -q -a -v '^## '; then L_RESULT=INFRA; why 'no license'
  elif [ "$L_SUMMARY" != 1 ];   then why 'no UVM summary: it crashed, timed out or the test did not start'
  elif [ "$L_TEST" != "$2" ];   then why "the test in the log is '%s', expected '%s'" "$L_TEST" "$2"
  elif [ "$L_FATAL" != 0 ];     then why 'UVM_FATAL=%s' "$L_FATAL"
  elif [ "$L_CHECKS" = 0 ];     then why '0 checks'
  elif [ "$L_ERR" != 0 ];       then why 'UVM_ERROR=%s' "$L_ERR"
  elif [ "$L_TOOL" != 0 ];      then why 'simulator error: %s line(s)' "$L_TOOL"
  elif [ "$L_CHECKS" = -1 ];    then why 'the number of checks is not in the log'
  else
    for r in $3; do
      [ "$(req_count "$1" "$r" "$4")" -gt 0 ] || { why "the approved checker ('%s') made no check for %s" "$4" "$r"; return; }
      gap=$(tr -d '\r' < "$1" | sed -n "s/.*\[DV_COUNT\] NOT_MEASURED $r $4 //p" | sort -u | paste -sd, -)
      [ -z "$gap" ] || { why "the approved checker ('%s') never measured this for %s: %s" "$4" "$r" "$gap"; return; }
    done
    L_RESULT=PASS
  fi
}
req_count() {  # <log> <req> <source>: checks this checker made for this requirement, from the log. The source can be the full path of the checker (req_macros.svh)
  A="[DV_COUNT] CHECKS_REQ $2 " S="$3" awk '(i = index($0, ENVIRON["A"])) {
      x = substr($0, i + length(ENVIRON["A"])); i = index(x, "="); s = substr(x, 1, i - 1); t = "." ENVIRON["S"]
      if (s == ENVIRON["S"] || (length(s) > length(t) && substr(s, length(s) - length(t) + 1) == t)) n[s] = substr(x, i + 1) + 0 }
    END { for (s in n) sum += n[s]; print sum + 0 }' "$1"
}

checker_source() { yaml_get "$1" checker | one_line | awk '{ print ($1 == "in_test" ? "test" : $2) }'; }

# A kept log says at its beginning which requirements it is about, and at its end which ones were checked. "## " marks these lines, all others are the output of the command
log_head() {  # <tc> <seed> <req ids> <source>
  local r t s=$4; [ "$s" != test ] || s='the test itself'
  printf '## Lines that start with ## were written by tools/common.sh, all others by the simulation\n'
  case "$1" in      # tools/checker_test.sh
    ct_*) s=''; printf '## Test of the checker %s on its own, the design takes no part. The errors it reports are results, shown as UVM_INFO: checker_tests/%s.result.md\n' "${1#ct_}" "${1#ct_}" ;;
    *) printf '## Test case   : %s\n' "$1" ;;
  esac
  printf '## Requirements: %s\n' "${3% }"
  for r in $3; do      # the text of the requirement, if it is in English
    [ -f "req/$r.txt" ] || continue
    t=$(one_line < "req/$r.txt" | awk "$AWK_TEXT"'{ print cut($0, 300) }'); printf '%s\n' "$t" | turkish > /dev/null || printf '##   %s: %s\n' "$r" "$t"
  done
  [ -z "$s" ] || printf '## Checked by  : %s\n' "$s"
  printf '## Seed        : %s\n## Started     : %s\n' "$2" "$(now)"
}
log_tail() {  # <log> <req ids of the test case>. The numbers are those of the lines CHECKS_REQ
  { printf '## Result      : %s%s\n' "$L_RESULT" "${L_REASON:+ ($L_REASON)}"
    R=" $2 " awk '(i = index($0, "[DV_COUNT] CHECKS_REQ ")) { sub(/\r$/, ""); x = substr($0, i + 22); split(x, a, " "); i = index(a[2], "="); sub(/FAILED=/, "", a[3])
        k = a[1] " by " substr(a[2], 1, i - 1); if (!(k in n)) o[++m] = k; n[k] = substr(a[2], i + 1); f[k] = a[3]; own[k] = index(ENVIRON["R"], " " a[1] " ") }
      END { for (pass = 1; pass <= 2; pass++) for (i = 1; i <= m; i++) { k = o[i]; if ((pass == 1) != (own[k] > 0)) continue
        printf "##   checked: %s, %d check(s), %d failed%s\n", k, n[k], f[k], (own[k] ? "" : " (not the subject of this test case)") } }' "$1"; } >> "$1.tail"
  cat "$1.tail" >> "$1"; rm -f "$1.tail"
}
run_seed() {  # <tc> <seed> <target log> <req ids> <source> [<requirements for the head of the log>]: runs, keeps the log, fills L_*
  local cmd=${RUN_CMD//@TEST@/$1} log=${SIM_LOG//@TEST@/$1} wave=${WAVE_FILE//@TEST@/$1}
  cmd=${cmd//@SEED@/$2}; log=${log//@SEED@/$2}; wave=${wave//@SEED@/$2}
  if [ -n "$log" ]; then rm -f "$log"; fi
  log_head "$1" "$2" "${6:-$4}" "$5" > "$3"
  vm_run "$SIM_TIMEOUT" "$cmd" >> "$3" 2>&1
  L_RC=$?
  if [ -n "$log" ] && [ -f "$log" ]; then cat "$log" >> "$3"; fi
  read_log "$3" "$1" "$4" "$5"
  if [ "$L_RC" != 0 ] && [ "$L_RESULT" != PASS ] && [ "$L_TEST" = none ] && grep -a -q -E "$LICENSE_QUEUE" "$3"; then L_RESULT=INFRA; why 'no license'; fi
  if [ "$L_RC" = 124 ] && [ "$L_RESULT" != INFRA ]; then L_RESULT=FAIL; why 'did not end within %s seconds' "$SIM_TIMEOUT"; fi
  log_tail "$3" "${6:-$4}"
  if [ -n "$wave" ] && [ -f "$wave" ]; then
    if [ "$L_RESULT" = PASS ]; then rm -f "$wave"; else mv "$wave" "${3%.log}.${wave##*.}"; fi
  fi
  [ "$L_RESULT" = PASS ]
}

# ------------------------------------------------------------ Language -------
# Evidence is English only. Finds Turkish letters, and Turkish words written without them (tr/words.txt).
# Names of people and the words in LANG_ALLOW are accepted.
people() {  # names that appear in the records: persons, and tests of the VP
  { person; echo
    csv_read log/accepted.csv | cut -f4; csv_read log/independent_review.csv | cut -f3; csv_read checker_locks.csv | cut -f5
    cat tc/*/*.yaml 2>/dev/null | sed -n -e "s/^approved_by:[ \t]*//p" -e "/^vp_test:[ \t]*.\{0,1\}NEW /!s/^vp_test:[ \t]*//p" | tr -d "\"'\r"; } 2>/dev/null | sort -u | grep '...'
}
turkish() {  # stdin: prints "<line>: <word>: <text>" for each line with Turkish text; exit code 0 if there is any
  PEOPLE="$(people)" ALLOW="$LANG_ALLOW" WORDS="$ROOT/tr/words.txt" awk '
    BEGIN {
      while ((getline w < ENVIRON["WORDS"]) > 0) { if (w ~ /^~/) ending = substr(w, 2); else if (w !~ /^#/) word[w] = 1 }
      n = split(tolower(ENVIRON["ALLOW"]), a, " "); for (i = 1; i <= n; i++) { delete word[a[i]]; ok[a[i]] = 1 }
      np = split(ENVIRON["PEOPLE"], person, "\n")
      letters = "\303[\247\207\266\226\274\234]|\304[\237\236\261\260]|\305[\237\236]"
    }
    { l = $0; sub(/\r$/, "", l)
      for (i = 1; i <= np; i++) while (person[i] != "" && (p = index(l, person[i]))) l = substr(l, 1, p - 1) " " substr(l, p + length(person[i]))
      hit = ""
      if (l ~ letters) {
        n = split(l, a, /[ \t.,;:!?()"=<>\/|`]+|\[|\]/)
        for (i = 1; i <= n && hit == ""; i++) if (a[i] ~ letters && !(tolower(a[i]) in ok)) hit = a[i]
      }
      if (hit == "" && l ~ /[A-Za-z] ve [A-Za-z]/) hit = "ve"
      if (hit == "") {
        s = ""; n = split(l, a, /[ \t]+/)                  # encoded data (long runs of letters and digits) is not text
        for (i = 1; i <= n; i++) if (length(a[i]) <= 40 || a[i] !~ /^[A-Za-z0-9+\/=]+$/) s = s " " a[i]
        gsub(/[^A-Za-z]+/, " ", s)
        while (match(s, /[a-z][A-Z]/)) s = substr(s, 1, RSTART) " " substr(s, RSTART + 1)
        n = split(tolower(s), a, " ")
        for (i = 1; i <= n && hit == ""; i++) if (a[i] in word || (ending != "" && length(a[i]) >= 7 && a[i] ~ ending && !(a[i] in ok))) hit = a[i]
      }
      if (hit != "") { found = 1; print NR ": " hit ": " substr(l, 1, 200) }
    }
    END { exit !found }'
}
as_utf8() { if iconv -f UTF-8 -t UTF-8 "$1" > /dev/null 2>&1; then cat "$1"; else from_1254 "$1" -c; fi; }  # <file>
turkish_lines() {  # stdin, <max>: like turkish, but shows the text only on the screen. A file gets just the line numbers.
  if [ "$SCREEN_OUT" = 1 ]; then turkish; else turkish | sed 's/:.*//'; fi | head -"$1"
}
need_english() {  # <text>: free text that goes into a record
  local hit; hit=$(printf '%s\n' "$1" | turkish | head -1) || true
  [ -z "$hit" ] || die 'this text goes into the records, write it in English (found: %s). If it is a name in the design, add it to LANG_ALLOW in settings.sh' "$(printf '%s' "$hit" | cut -d: -f2 | one_line)"
}

# ------------------------------------------------- Write guard for the AI ----
# Taken before and after an AI call. A difference means the model wrote outside its own file.
# tc/, tests/rejected and the techniques are left out: you may be approving or rejecting at the same time, and the model cannot write there.
manifest() {  # <path pattern to leave out>
  # shellcheck disable=SC2086
  { find -H $RTL_DIRS $TB_DIRS -type f \( -name '*.sv' -o -name '*.svh' -o -name '*.v' -o -name '*.vh' -o -name '*.vhd' \
         -o -name '*.vhdl' -o -name '*.sva' \) -printf '%p %s %T@\n'
    find tests prompt req vp .opencode tools checker_tests ./*.sh AGENTS.md opencode.json opencode.jsonc Makefile checker_locks.csv fail_decisions.csv -type f -printf '%p %s %T@\n'
  } 2>/dev/null | grep -v -E "^(tests/rejected/[^ ]*|\.opencode/skills/technique-[^ ]*|$1${GUARD_EXCLUDE:+|$GUARD_EXCLUDE}) " | sort -u
}
changed_outside() {  # <earlier manifest> <allowed path pattern>: files that changed without permission
  local new; new=$(mktemp) || return 1
  manifest "$2" > "$new"
  # A file that disappears from tests/generated is the work of reject.sh and does not count; a new or changed one does
  { comm -13 "$1" "$new"; comm -23 "$1" "$new" | grep -v '^tests/generated/'; } | cut -d' ' -f1 | sort -u
  rm -f "$new"
}

# --------------------------------------------------------- OpenCode ---------
oc_version() { "$OPENCODE" --version 2>/dev/null < /dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1; }

json_flat() {  # <file>: one line per value, "policies.0.effect<TAB>deny". Comments (jsonc) are allowed
  awk 'BEGIN { RS = "\001" }
    function put(v,   i, p) { for (i = 1; i <= d; i++) p = p (i > 1 ? "." : "") key[i]; print p "\t" v }
    { n = length($0)
      for (i = 1; i <= n; i++) {
        c = substr($0, i, 1)
        if (c == "/" && substr($0, i + 1, 1) == "/") { while (i <= n && substr($0, i, 1) != "\n") i++ }
        else if (c == "/" && substr($0, i + 1, 1) == "*") i += index(substr($0, i + 2), "*/") + 2
        else if (c == "\"") {
          s = ""; for (i++; i <= n && (c = substr($0, i, 1)) != "\""; i++) { if (c == "\\") { i++; c = substr($0, i, 1) } s = s c }
          if (type[d] == "{" && !value) key[d] = s; else put(s)
        }
        else if (c == "{" || c == "[") { d++; type[d] = c; key[d] = (c == "[" ? 0 : ""); value = 0 }
        else if (c == "}" || c == "]") { d--; value = 0 }
        else if (c == ":") value = 1
        else if (c == ",") { value = 0; if (type[d] == "[") key[d]++ }
        else if (c ~ /[A-Za-z0-9.+-]/) { s = ""; for (; i <= n && (c = substr($0, i, 1)) ~ /[A-Za-z0-9.+-]/; i++) s = s c; i--; put(s) }
      } }' "$1"
}
holds_rtl() {  # <folder or file of the VIP>: is it in an RTL folder, or above one? The RTL must not become readable through the VIP
  local a b r
  a=$({ cd "$1" || cd "$(dirname "$1")"; } 2>/dev/null && pwd -P) || return 1
  for r in $RTL_DIRS; do
    b=$(cd "$r" 2>/dev/null && pwd -P) || continue
    case "$a/" in "$b"/*) return 0 ;; esac
    case "$b/" in "$a"/*) return 0 ;; esac
  done
  return 1
}
model_closed() {  # RS, VP and test cases must not leave the company: may OpenCode use only the model server inside? Sets L_REASON if not
  local f=$OPENCODE_JSON flat name url host ip
  [ -f "$f" ] || { why '%s is missing. Copy opencode.example.json to it and write the address of the model server inside the company' "$f"; return 1; }
  flat=$(json_flat "$f")
  # The last rule that matches counts. A provider that is allowed must have an address in this file, otherwise it is one on the internet.
  # Files in the old format (enabled_providers, provider.<name>.options) are read by OpenCode V2, so they are accepted here, too
  name=$(printf '%s\n' "$flat" | awk -F'\t' '
    $1 ~ /^policies\.[0-9]+\.[a-z]+$/ { split($1, p, "."); if (p[2] + 0 > n) n = p[2] + 0; v[p[2] + 0, p[3]] = $2 }
    $1 ~ /^enabled_providers\.[0-9]+$/ { closed = 1; ok[$2] = 1 }
    $1 ~ /^disabled_providers\.[0-9]+$/ { off[$2] = 1 }
    $1 == "share" { share = $2 }
    END { for (r in off) delete ok[r]
          for (i = 0; i <= n; i++) if (v[i, "action"] == "provider.use") { r = v[i, "resource"]
            if (r == "*") { closed = (v[i, "effect"] == "deny"); split("", ok) } else if (v[i, "effect"] == "deny") delete ok[r]; else ok[r] = 1 }
          if (!closed) print "?open"; else if (share != "disabled") print "?share"; else for (r in ok) print r }')
  case "$name" in
    '?open')  why 'models on the internet are not closed in %s. Add the "policies" lines of opencode.example.json' "$f"; return 1 ;;
    '?share') why 'sharing of sessions is not closed in %s. Add this line: "share": "disabled"' "$f"; return 1 ;;
    '')       why 'no model is allowed in %s, see the "policies" lines of opencode.example.json' "$f"; return 1 ;;
  esac
  while IFS= read -r name; do
    url=$(printf '%s\n' "$flat" | N="$name" awk -F'\t' '$1 == "providers." ENVIRON["N"] ".settings.baseURL" || $1 == "provider." ENVIRON["N"] ".options.baseURL" { print $2; exit }')
    host=${url#*://}; host=${host%%[/?]*}; host=${host##*@}; case "$host" in '['*) host=${host#[}; host=${host%%]*} ;; *) host=${host%:*} ;; esac
    [ -n "$host" ] || { why "the provider '%s' is allowed in %s but has no baseURL there, so it is a model on the internet" "$name" "$f"; return 1; }
    case " $MODEL_HOST localhost " in *" $host "*) continue ;; esac
    ip=$(getent ahosts "$host" 2>/dev/null | awk '{ print $1; exit }')
    case "${ip:-$host}" in
      10.*|127.*|192.168.*|172.1[6-9].*|172.2[0-9].*|172.3[01].*|::1|f[cd][0-9a-f][0-9a-f]:*) ;;
      *) why "the address of the model, '%s', is not a private one. If it is the server inside the company write it into MODEL_HOST in settings.sh" "$host"; return 1 ;;
    esac
  done <<< "$name"
}

oc_ready() {  # <agent>: is it OpenCode V2, is the agent file there, does the model answer. Sets L_REASON on failure
  local s; s=$(oc_version)
  [ -n "$s" ] || { why "opencode does not work: '%s --version' gave no answer (settings.sh: OPENCODE)" "$OPENCODE"; return 1; }
  # V1 does not know the "permissions" list and would run the agent without any restriction. So never start with V1.
  [ "${s%%.*}" -ge 2 ] || { why 'opencode %s found. The permission files are in V2 format and V1 ignores them. Install V2 first' "$s"; return 1; }
  [ -f ".opencode/agents/$1.md" ] || { why '%s is missing' ".opencode/agents/$1.md"; return 1; }
  model_closed || return 1
  # RTL_DIRS was changed by hand, or there is a new link to the RTL: the permissions of the agents follow
  s=$(cat .opencode/agents/*.md | sha256sum); tools/install.sh --permissions > /dev/null 2>&1
  [ "$s" = "$(cat .opencode/agents/*.md | sha256sum)" ] || say 'The permissions of the agents were out of date (RTL_DIRS, VIP_DIRS or a link to the RTL). They are corrected'
  oc_ask "$1" 300 'Write only this word: READY' "log/.ready" "log/.ready.err" ||
    { why 'the model did not answer: %s' "$(tail -1 log/.ready.err 2>/dev/null | cut -c1-200)"; return 1; }
}

oc_ask() {  # <agent> <seconds> <request> <answer file> <error file>: one call without interaction
  # --standalone: runs its own server instead of the background service, so an open daytime session has no effect.
  # --auto is left out ON PURPOSE: a permission that would need a question is refused automatically.
  model_closed || { printf '%s\n' "$L_REASON" > "$5"; : > "$4"; return 1; }
  if [ -n "$MODEL" ]; then
    timeout -k 30 "$2" "$OPENCODE" run --standalone --agent "$1" --model "$MODEL" --title "dv-$1" "$3" < /dev/null > "$4" 2> "$5" 9>&-
  else
    timeout -k 30 "$2" "$OPENCODE" run --standalone --agent "$1" --title "dv-$1" "$3" < /dev/null > "$4" 2> "$5" 9>&-
  fi
}

expand_command() {  # <command.md> <argument>: "opencode run" does not expand slash commands, so it is done here
  local l
  A="$2" awk 'function put(x, name,   p, out) { while ((p = index(x, name))) { out = out substr(x, 1, p - 1) ENVIRON["A"]; x = substr(x, p + length(name)) } return out x }
    NR == 1 && /^---/ { on = 1; next } on && /^---/ { on = 0; next }
    !on { print put(put($0, "$ARGUMENTS"), "$1") }' "$1" |
  sed 's/^Answer in Turkish\.$/Answer in English./' |     # here the answer goes to a file, not to the user
  while IFS= read -r l; do
    case "$l" in '!`'*'`') l=${l#'!`'}; bash -c "${l%'`'}" < /dev/null ;; *) printf '%s\n' "$l" ;; esac
  done
}

# ----------------------------------------------------------- SV code --------
strip_comments() {  # <file> <code|all>: removes comments, keeps line numbers. code: also empties the strings
  MODE="$2" awk '
    { sub(/\r$/, "") }
    { n = length($0); out = ""; i = 1
      while (i <= n) {
        c = substr($0, i, 1); d = substr($0, i, 2)
        if (block)     { if (d == "*/") { block = 0; out = out " "; i += 2 } else i++; continue }
        if (str) {
          if (c == "\\") { if (ENVIRON["MODE"] != "code") out = out d; i += 2; continue }
          if (c == "\"") { str = 0; out = out c; i++; continue }
          if (ENVIRON["MODE"] != "code") out = out c
          i++; continue
        }
        if (d == "//") break
        if (d == "/*") { block = 1; i += 2; continue }
        if (c == "\"") str = 1
        out = out c; i++
      }
      if (str && substr($0, n, 1) != "\\") str = 0      # an unterminated string must not hide code
      print out }' "$1"
}

task_names() { awk '/^[ \t]*(task|function)[ \t]/ { s = $0; sub(/[ \t]*\(.*/, "", s); n = split(s, p, /[ \t]+/); print p[n] }' prompt/tasks.svh; }

calls() {  # <file>: "line<TAB>conditional<TAB>call" (calls to the test tasks, on one line even if they span several)
  strip_comments "$1" all | NAMES=" $(task_names | tr '\n' ' ') " awk '
    { t = t $0 "\n" }
    END {
      n = length(t); line = 1; prev = ""; cur = ""; i = 1
      while (i <= n) {
        c = substr(t, i, 1)
        if (c == "\n") { if (cur ~ /[^ \t]/) prev = cur; cur = ""; line++; i++; continue }
        if (c == "\"") { j = i + 1; while (j <= n && substr(t, j, 1) != "\"") { if (substr(t, j, 1) == "\\") j++; j++ }
                         cur = cur substr(t, i, j - i + 1); i = j + 1; continue }
        if (c ~ /[A-Za-z_`]/) {
          j = i; while (j <= n && substr(t, j, 1) ~ /[A-Za-z0-9_`$]/) j++
          id = substr(t, i, j - i); k = j; while (substr(t, k, 1) ~ /[ \t]/) k++
          if (substr(t, k, 1) == "(" && (index(ENVIRON["NAMES"], " " id " ") || id == "`uvm_error" || id == "assert")) {
            depth = 0; m = k; str = 0
            while (m <= n) { x = substr(t, m, 1)
              if (str) { if (x == "\\") m++; else if (x == "\"") str = 0 }
              else if (x == "\"") str = 1; else if (x == "(") depth++; else if (x == ")") { depth--; if (!depth) break }
              m++ }
            y = substr(t, i, m - i + 1); g = y; gsub(/[ \t\n]+/, " ", y)
            cond = (cur ~ /(^|[^A-Za-z0-9_])(if|else)([^A-Za-z0-9_]|$)/ || (cur !~ /[^ \t]/ && prev ~ /^[ \t]*(end[ \t]+)?(if|else)([^A-Za-z0-9_]|$)/ && prev !~ /;[ \t]*$/))
            printf "%d\t%d\t%s\n", line, cond, y
            line += gsub(/\n/, "", g); cur = cur y; i = m + 1; continue
          }
          cur = cur id; i = j; continue
        }
        cur = cur c; i++
      }
    }'
}
DV_END_OF_FILE
put 'tools/install.sh' e93e39b03fcc26f4541728ed0e486a4f1e2d5b218028953f79d0c26c25f3e8e1 <<'DV_END_OF_FILE'
#!/usr/bin/env bash
# install.sh <project folder>  installs the automation into a project, or updates it there. Does not overwrite a file of the project or one that
#                              somebody has changed: the new one is put next to it as <file>.new. Then: tools/setup.sh asks for the settings
# install.sh --permissions     writes RTL_DIRS and VIP_DIRS of settings.sh into the permissions of the agents (run it inside the project)
# install.sh --check           are the tools that the scripts need on this machine
case "${1:-}" in -*|'') P='' ;; *) P=$(cd "$1" 2>/dev/null && pwd) || { echo "ERROR: $1 does not exist" >&2; exit 1; } ;; esac
. "$(dirname "$0")/common.sh"

rtl_links() {  # <project> <RTL folders>: links in the project that lead into the RTL, or to a folder with the RTL in it. OpenCode compares the path the model used
  local l t r d
  (cd "$1" && find . -name '.?*' -prune -o -type l -print) | sed 's|^\./||' | while IFS= read -r l; do
    t=$(readlink -f "$1/$l") && [ -e "$t" ] || continue
    for d in $2; do d=${d#./}; d=${d%/}; r=$(readlink -f "$1/$d") || continue
      case "$d/" in "$l"/*) continue ;; esac      # the RTL folder itself is a link, or below one
      case "$t/" in "$r"/*) ;; *) case "$r/" in "$t"/*) ;; *) continue ;; esac ;; esac
      if [ -d "$t" ]; then printf '%s/*\n' "$l"; else printf '%s\n' "$l"; fi; break
    done
  done
}
write_permissions() {  # <project>: rewrites the "# RTL_DIRS" and "# VIP_DIRS" lines of the agent files from settings.sh
  local f d lines='' dirs vip='' p links=''
  # shellcheck source=/dev/null
  dirs=$(. "$1/settings.sh" > /dev/null; printf '%s' "$RTL_DIRS")
  for d in $dirs; do
    d=${d#./}; d=${d%/}
    lines="$lines  - { action: read, resource: \"$d/*\", effect: deny } # RTL_DIRS
"
  done
  while IFS= read -r d; do
    links="$links ${d%/\*}"; lines="$lines  - { action: read, resource: \"$d\", effect: deny } # RTL_DIRS
"
  done < <(rtl_links "$1" "$dirs")
  # Folders of the VIP outside the project: the agent that drafts code may read them without asking. If a folder is a link
  # both paths are needed: OpenCode compares the path the model used
  # shellcheck source=/dev/null
  for d in $(. "$1/settings.sh" > /dev/null; printf '%s' "$VIP_DIRS"); do
    p=$(cd "$1" && { cd "$d" || cd "$(dirname "$d")"; } 2>/dev/null && pwd && pwd -P) || { say 'WARNING: %s does not exist' "$d"; continue; }
    if (cd "$1" && RTL_DIRS=$dirs && holds_rtl "$d"); then say 'WARNING: VIP_DIRS must not contain the RTL: %s' "$d"; continue; fi
    for p in $(printf '%s\n' "$p" | sort -u); do
      case "$p/" in "$1"/*|"$(cd "$1" && pwd -P)"/*) continue ;; esac
      vip="$vip  - { action: external_directory, resource: \"$p/*\", effect: allow } # VIP_DIRS
"
    done
  done
  for f in "$1"/.opencode/agents/*.md; do
    grep -q '# RTL_DIRS' "$f" || continue
    L="$lines" V="$vip" awk '/# RTL_DIRS/ { if (!y) printf "%s", ENVIRON["L"]; y = 1; next } /# VIP_DIRS/ { next } { print }
      /action: external_directory, resource: "\*", effect: ask/ { printf "%s", ENVIRON["V"] }' "$f" > "$f.tmp" && { cmp -s "$f.tmp" "$f" || cat "$f.tmp" > "$f"; }; rm -f "$f.tmp"
  done
  say 'RTL folders closed to the agents: %s' "$dirs"
  [ -z "$links" ] || say 'closed as well, because they lead there:%s' "$links"
  [ -z "$vip" ] || say 'VIP folders open for reading: %s' "$(printf '%s' "$vip" | sed 's/.*resource: "\([^"]*\)\/\*".*/\1/' | paste -sd' ' -)"
}
check_tools() {
  local a missing='' s
  for a in awk grep sed find sort diff cmp sha256sum flock timeout iconv svn svnversion; do command -v "$a" > /dev/null || missing="$missing $a"; done
  if [ -z "$missing" ]; then say 'All tools are there'; else say 'MISSING TOOLS:%s' "$missing"; fi
  find . -maxdepth 0 -printf '' 2>/dev/null || say 'MISSING: find does not know -printf (GNU find is needed)'
  command -v pdftotext > /dev/null || command -v mutool > /dev/null || command -v gs > /dev/null ||
    say 'Note: pdftotext is missing (package poppler-utils). The PDF documents of the VIP cannot be read without it'
  command -v tmux > /dev/null || say "Note: tmux is missing. Install it for the nightly run, or use 'nohup ./nightly.sh &'"
  if s=$(opencode --version 2>/dev/null); then
    case "$(printf '%s' "$s" | grep -oE '[0-9]+' | head -1)" in
      0|1) say 'WARNING: %s. The permission files are in V2 format, V1 ignores them' "$s" ;;
      *) say 'OpenCode: %s' "$s" ;;
    esac
  else say 'Note: opencode is not on this machine or does not start'; fi
}

case "${1:-}" in
  --permissions) write_permissions "$ROOT"; exit 0 ;;
  --check) check_tools; exit 0 ;;
  '') die 'Usage: %s' 'tools/install.sh <project folder> | --permissions | --check' ;;
esac
[ "$P" != "$ROOT" ] || die 'the target cannot be the package itself'

put() {  # <file>: corrects line ends (if the package went through Windows), does not overwrite
  mkdir -p "$(dirname "$P/$1")"; sed 's/\r$//' "$1" > "$P/$1.install"
  if [ ! -e "$P/$1" ]; then mv "$P/$1.install" "$P/$1"; n=$((n + 1))
  elif cmp -s "$P/$1.install" "$P/$1" || [ "$(file_sum "$P/$1.install" "$1")" = "$(file_sum "$P/$1" "$1")" ]; then rm -f "$P/$1.install"
  elif [ "$1" = settings.sh ] && grep -q '^RTL_DIRS=' "$P/$1"; then      # the answers of the project stay, only lines that are new are added
    while IFS= read -r l; do grep -q "^${l%%=*}=" "$P/$1" || { printf '%s\n' "$l" >> "$P/$1"; say 'new setting in settings.sh: %s' "${l%%=*}"; }; done < <(grep -E '^[A-Z_]+=' "$P/$1.install"); rm -f "$P/$1.install"
  elif ours "$1"; then mv "$P/$1.install" "$P/$1"; updated=$((updated + 1))
  else mv "$P/$1.install" "$P/$1.new"; say 'already there, put next to it: %s' "$1.new"; fi
}
file_sum() {  # <file> <its path in the package>. The lines written by --permissions do not count
  { printf '%s\n' "$2"; grep -v -e '# RTL_DIRS$' -e '# VIP_DIRS$' "$1"; } | sha256sum | cut -c1-16
}
ours() { grep -q -x -F -- "$(file_sum "$P/$1" "$1")" tools/versions.txt 2>/dev/null; }      # an earlier version of this package that nobody has changed?
n=0; updated=0
for f in ./*.sh tools/*.sh tools/*.awk prompt/* tests/examples/*.svh tb/dv_common/* AGENTS.md opencode.example.json docs/*.md tr/*; do
  case "$f" in tr/ozet.txt) continue ;; esac
  [ -f "$f" ] && put "${f#./}"
done
while IFS= read -r f; do put "$f"; done < <(find .opencode -type f)
chmod +x "$P"/*.sh "$P"/tools/*.sh
for d in $STATES; do mkdir -p "$P/tc/$d"; done
mkdir -p "$P"/{req,vp,reviews,code_drafts/techniques,checker_tests/draft,official,log/archive,tests/generated,tests/rejected,tests/examples}
[ -f "$P/tests/generated_list.svh" ] || printf '// Written by a script, do not edit.\n' > "$P/tests/generated_list.svh"
say '%s files installed: %s' "$n" "$P"; [ "$updated" = 0 ] || say '%s files updated' "$updated"
write_permissions "$P"; check_tools
[ "${SETUP:-0}" = 1 ] || say 'Next: cd %s, then run: %s. It asks for the settings' "$P" 'tools/setup.sh'
DV_END_OF_FILE
put 'tools/official_run.sh' b5d041164f32ba08d5bed9d873d9f18e7d54f22d43c1d37a9e446f5614eb5fc7 <<'DV_END_OF_FILE'
#!/usr/bin/env bash
# official_run.sh [seed...]: runs the tests in done on the baseline and keeps the evidence in official/<date>_r<revision>/
#   Does not start if there are uncommitted changes or mixed revisions. No AI, no test case changes its place.
. "$(dirname "$0")/common.sh"
[ $# -gt 0 ] && SEEDS="$*"
v=$(svnversion -n . 2>/dev/null)
printf '%s' "$v" | grep -q -x -E '[0-9]+' || die "the working copy is not a baseline: svnversion '%s'. Update to one revision ('svn update -r <N>') and make sure 'svn status' is empty" "$v"
tools/lock.sh --check || die 'a locked file has changed'
set -- tc/done/*.yaml; [ -f "$1" ] || die 'the folder %s is empty' 'tc/done'
o="official/$(date +%Y%m%d_%H%M%S)_r$v"; mkdir -p "$o"
# shellcheck disable=SC2046
write_list $(for y in "$@"; do tc_name "$y"; echo; done)
{ echo "date=$(now)"; echo "person=$(person)"; echo "host=$(hostname)"; echo "operating_system=$(uname -srm)"; echo "svn=$v"
  echo "url=$(svn info . 2>/dev/null | sed -n 's/^URL: //p')"; echo "vsim=$(vsim_version)"; echo "seeds=$SEEDS"; echo "command=$RUN_CMD"; team_env; echo "variables_from_dv_env=${EXTRA# }"; } | tee "$o/environment.txt"
failed=0
for y in "$@"; do
  tc=$(tc_name "$y"); req=$(req_ids "$y" | tr '\n' ' ')
  for seed in $SEEDS; do
    run_seed "$tc" "$seed" "$o/${tc}_$seed.log" "$req" "$(checker_source "$y")" || failed=$((failed + 1))
    csv_add "$o/results.csv" 'date;tc;req;seed;result;uvm_error;uvm_fatal;uvm_warning;checks;reason' "$(now)" "$tc" "$req" "$seed" "$L_RESULT" "$L_ERR" "$L_FATAL" "$L_WARN" "$L_CHECKS" "$L_REASON"
    if [ "$SCREEN_OUT" = 1 ]; then echo "$tc seed=$seed $L_RESULT $L_REASON_UI"; else echo "$tc seed=$seed $L_RESULT $L_REASON"; fi
  done
done
tools/req_log.sh -o "$o/req_log.csv" "$o" > /dev/null      # which log checked which requirement
( cd "$o" && sha256sum ./* > sha256.txt )
say 'Evidence: %s, failed: %s' "$o" "$failed"
tools/lang_check.sh "$o" || die 'the evidence has text that is not in English. Correct the source of these lines and run again before you present it'
[ "$failed" = 0 ]
DV_END_OF_FILE
put 'tools/setup.sh' ea0f6a8c3a36d665fbce094fed1d5bb75cc2f33d8e0207e28c921ec558f6a46a <<'DV_END_OF_FILE'
#!/usr/bin/env bash
# setup.sh <project folder>   from the package: installs it into the project, or updates it there, then goes on as below. Without a folder it asks
#                             which project is meant
# setup.sh                    inside the project: asks for what the automation has to know, one question after the other, and writes
#                             opencode.json and settings.sh. 1 model server, 2 folders of the design and the testbench,
#                             3 commands for compile and simulation, 4 a trial. It looks for the answers itself: most of the time Enter is
#                             enough. It can be run again at any time: what was answered before is offered again
# setup.sh --paths <folder>.. the Makefile needs paths this terminal does not have, for example those of the VIPs: looks for them below these folders
#                             and writes them into paths.mk
# setup.sh --apply            takes over what /find-settings has found (code_drafts/settings.txt), one value after the other after your yes
FROM=$PWD; case "${1:-}" in -*|'') P='' ;; *) P=$(cd "$1" 2>/dev/null && pwd) || { echo "ERROR: $1 does not exist" >&2; exit 1; } ;; esac
. "$(dirname "$0")/common.sh"
by_person

title() { printf '\n\n----- '; say "$@"; }
text() { if [ "$SCREEN_OUT" = 1 ]; then local_text "$1"; else printf '%s' "$1"; fi; }
line() {  # [text that stands in the line already]: reads a line into $A
  IFS= read -r -e -p '> ' ${1:+-i "$1"} A || { printf '\n'; die 'stopped, nothing more was changed'; }
  A=$(printf '%s' "$A" | sed 's/^[ \t]*//; s/[ \t\r]*$//')
}
ask() {  # <default> <question>: the answer is in $A. Enter takes the default
  local d=$1; shift; printf '\n'; say "$@"; [ -z "$d" ] || printf '  [%s]\n' "$d"; line; A=${A:-$d}
}
ask_command() {  # <default> <question>: on a terminal the default stands in the line and can be changed there
  local d=$1; shift
  while :; do
    if [ -t 0 ]; then printf '\n'; say "$@"; line "$d"; A=${A:-$d}; else ask "$d" "$@"; fi
    case "$A" in *"'"*) say 'A command cannot have a single quote in it, take double quotes instead' ;; *) return ;; esac
  done
}
yes_no() {  # <question>: Enter is yes
  ask '' "$@"; case " $(local_text 'n no') " in *" $(printf '%s' "${A:-yes}" | tr 'A-Z' 'a-z') "*) return 1 ;; esac; return 0
}
set_value() {  # <name> <value> [guess]: a line of settings.sh, its comment stays. Without guess the mark [VERIFY] goes
  N="$1" V="$2" G="${3:-}" Q="'" awk '{ h = ENVIRON["N"] "=" ENVIRON["Q"] }
    !done && index($0, h) == 1 { r = substr($0, length(h) + 1); r = substr(r, index(r, ENVIRON["Q"])); if (ENVIRON["G"] == "") sub(/\[VERIFY\] /, "", r); $0 = h ENVIRON["V"] r; done = 1 } { print }
    END { if (!done) print h ENVIRON["V"] ENVIRON["Q"] }' settings.sh > "$tmp/s" && cat "$tmp/s" > settings.sh
  export "$1=$2"
}
cut_command() {  # <command of settings.sh>: splits it into $go (the cd in front), $fix (variables that lead into this copy, see step 3) and $rest
  rest=$1; go=''; fix=''; case "$rest" in 'cd '*' && '*) go="${rest%%&& *}&& "; rest=${rest#*&& } ;; esac
  while case "$rest" in [A-Za-z_]*=/*' '*) case "${rest%%=*}" in *[!A-Za-z_0-9]*) false ;; *) case "${rest#*=}" in "$here"/*|"$here "*) true ;; *) false ;; esac ;; esac ;; *) false ;; esac; do fix="$fix${rest%% *} "; rest=${rest#* }; done
}
is_set() { ! grep -q "^$1=.*\[VERIFY\]" settings.sh; }      # <name>: has a person answered this already
HDL=(-name '*.sv' -o -name '*.svh' -o -name '*.v' -o -name '*.vh' -o -name '*.vhd' -o -name '*.vhdl' -o -name '*.sva')

projects() {  # top folders of the projects that have the automation: the one we stand in first. If there is none, the folder we stand in
  { d=$FROM; while [ "$d" != / ]; do printf '%s\n' "$d"; d=$(dirname "$d"); done
    find "$HOME" -maxdepth 6 \( -name '.?*' -o -name node_modules -o -name work \) -prune -o -path '*/tools/install.sh' -print 2>/dev/null | sed 's|/tools/install.sh$||' | sort
  } | while IFS= read -r d; do [ -f "$d/nightly.sh" ] && [ -f "$d/tools/install.sh" ] && [ ! -d "$d/selftest" ] && printf '%s\n' "$d"; done | awk '!seen[$0]++' | grep . && return
  [ "$FROM" = "$HOME" ] || [ -d "$FROM/selftest" ] || [ -z "$(find "$FROM" -maxdepth 8 -type f \( "${HDL[@]}" \) -print -quit 2>/dev/null)" ] || printf '%s\n' "$FROM"
}
if [ -d selftest ] && { [ -z "$P" ] || [ "$P" = "$ROOT" ]; }; then      # this is the package and no project was named
  list=$(projects)
  if [ -n "$list" ]; then say 'Projects on this machine:'; printf '%s\n' "$list" | awk '{ printf "  %d  %s\n", NR, $0 }'
    ask 1 'Which one? Type its number, or the path of another project: its top folder, with the design and the tests in it'
    case "$A" in *[!0-9]*) ;; *) A=$(printf '%s\n' "$list" | sed -n "${A}p") ;; esac
  else ask '' 'Path of your project: its top folder, with the design and the tests in it'; fi
  case "$A" in '~'/*) A=$HOME/${A#??} ;; esac
  P=$(cd "$FROM" && cd "${A:-/nothing}" 2>/dev/null && pwd) || die '%s does not exist' "${A:--}"
  [ ! -d "$P/selftest" ] || die '%s is this package and not your project' "$P"
fi
if [ -n "$P" ] && [ "$P" != "$ROOT" ]; then
  if [ ! -f "$P/tools/common.sh" ]; then      # a folder inside a project that has it already?
    d=$P; while [ "$d" != / ]; do d=$(dirname "$d"); if [ -f "$d/tools/common.sh" ] && [ ! -d "$d/selftest" ]; then if yes_no 'The automation is already installed in %s. Go on there? [Enter: yes, n: no]' "$d"; then P=$d; fi; break; fi; done
  fi
  [ -n "$(find "$P" -type f \( "${HDL[@]}" \) -print -quit)" ] || die 'there is no Verilog, SystemVerilog or VHDL file below %s. This has to be the top folder of the project, with the design and the tests in it' "$P"
  if [ -f "$P/settings.sh" ] && ! bash -n "$P/settings.sh" 2>/dev/null; then mv "$P/settings.sh" "$P/settings.sh.broken"
    say 'settings.sh of the project could not be read, a quote is missing in it. It is settings.sh.broken now, a new one comes in its place'; fi
  SETUP=1 bash tools/install.sh "$P" < /dev/null || exit 1
  cd "$P" && bash tools/setup.sh; exit      # no exec: the variables of the terminal are read from this process
fi
tmp=$(mktemp -d) || exit 1; trap 'rm -rf "${tmp:?}"' EXIT; here=$(pwd -P)

# ------------------------------------------------- paths of the machine ----
flow_files() {  # the files make reads for the compile, and the lists of files (-f) its commands name. stdin: dry_make
  local d; d=$(printf '%s' "$COMPILE_CMD" | sed -n 's/^cd \([^ ]*\) && .*/\1/p'); d=${d:-.}
  { printf '%s\n' "$d"/[Mm]akefile "$d"/GNUmakefile; tee "$tmp/says" | sed -n -E 's/^([^: ]+):[0-9]+: .*/\1/p' | sed "s|^\([^/]\)|$d/\1|"
    tr ' \t"=' '\n\n\n\n' < "$tmp/says" | grep -E '\.f$' | sed "s|^\([^/]\)|$d/\1|"; } | sort -u | while IFS= read -r f; do [ -f "$f" ] && printf '%s\n' "$f"; done
}
behind() {  # <variable>: what stands behind it in these files (stdin), the longest first: /compile/uart.mk
  tr '\n' '\0' | xargs -0 cat 2>/dev/null | N="$1" awk 'BEGIN { n = ENVIRON["N"]; form[1] = "$(" n ")"; form[2] = "${" n "}"; form[3] = "$" n }
    { for (k = 1; k <= 3; k++) { t = $0; while ((i = index(t, form[k]))) { t = substr(t, i + length(form[k])); if (match(t, /^\/[A-Za-z0-9_.\/+-]+/)) { x = substr(t, 1, RLENGTH); sub(/\/+$/, "", x); if (!(x in seen)) { seen[x] = 1; print length(x) "\t" x } } } } }' | sort -rn | cut -f2-
}
elsewhere() {  # stdin: "<name>=<value>": prints those that lead to another copy of this project, "<name>\t<value>\t<the same place in this copy>"
  local v x t a f d
  [ -s "$tmp/samples" ] || for d in $RTL_DIRS $TB_DIRS; do find -H "$d" -type f \( "${HDL[@]}" \) -print -quit 2>/dev/null; done | grep -v '^tb/dv_common' > "$tmp/samples"
  grep -E '^[A-Za-z_][A-Za-z_0-9]*=/' | grep -v -E '^(OLD)?PWD=' | while IFS='=' read -r v x; do
    case " $keep" in *" $v="*) continue ;; esac; t=$(readlink -f "$x" 2>/dev/null); [ -n "$t" ] && [ -e "$t" ] || continue; case "$t/" in "$here"/*) continue ;; esac
    a=$t; while [ "$a" != / ]; do      # the top folder of the other copy is $x itself or above it
      while IFS= read -r f; do if [ -f "$a/$f" ] && [ -e "$here${t#"$a"}" ]; then printf '%s\t%s\t%s\n' "$v" "$x" "$here${t#"$a"}"; break 2; fi; done < "$tmp/samples"
      a=$(dirname "$a")
    done
  done | sort -u
}
ready_file() {  # looks for a file that already sets the missing variables, for example the include.mk of another project. After a yes a copy of it is used
  local names n c f=paths.mk; names=$(nobody_sets < "$tmp/says" | paste -sd'|' -); [ -n "$names" ] || return
  grep -E '\.(mk|mak|make|inc)$|/[Mm]akefile[^/]*$' "$tmp/index" | grep -v -E "^$here/paths" | grep -v -x -F -f "$tmp/flow" | tr '\n' '\0' |
    xargs -0 grep -HoE "^[[:space:]]*(export[[:space:]]+|override[[:space:]]+)*($names)[[:space:]]*[:?+]?=" /dev/null 2>/dev/null | sed -E 's/^([^:]*):[[:space:]]*(export[[:space:]]+|override[[:space:]]+)*([A-Za-z_0-9]+).*/\1\t\3/' |
    sort -u | cut -f1 | uniq -c | sort -k1,1nr | head -9 | sed -E 's/^ *([0-9]+) (.*)/\1\t\2/' > "$tmp/ready"
  [ -s "$tmp/ready" ] || return
  n=$(printf '%s' "$names" | tr '|' '\n' | grep -c .); printf '\n'; say 'These files set variables that are missing (%s in all):' "$n"; W=$(text 'variables') awk -F'\t' '{ printf "  %d  %s   (%s %s)\n", NR, $2, $1, ENVIRON["W"] }' "$tmp/ready"
  ask 1 'Which one belongs to this project? Type its number, or 0 for none of them. A copy of it is used'; case "$A" in 0|*[!0-9]*) return ;; esac
  c=$(sed -n "${A}p" "$tmp/ready" | cut -f2); [ -n "$c" ] || return
  if grep -q -E 'MAKEFILE_LIST|^[[:space:]]*-?include[[:space:]]+[^/$]' "$c"; then f=$c; else f=$here/paths_$(basename "$c" | tr -c 'A-Za-z0-9._\n-' '_'); cp "$c" "$f"; fi      # it looks for other files next to it: used where it is
  printf 'include %s\n' "$f" >> paths.mk; printf '  include %s\n' "$f"
}
into_this_copy() {  # values in paths.mk and the files it includes that lead to another copy of the project
  local f; f=$(sed -n 's/^include //p' paths.mk)
  { echo "include $here/paths.mk"; cat paths.mk $f 2>/dev/null | sed -n -E 's/^[[:space:]]*((export|override)[[:space:]]+)*([A-Za-z_][A-Za-z_0-9]*)[[:space:]]*[:?+]?=.*/\3/p' | sort -u | sed 's/.*/$(info DV:&=$(&))/'; echo 'dv_nothing:;@:'; } > "$tmp/values.mk"
  cut_command "$COMPILE_CMD"; keep=''; vm_run 60 "${go}MAKEFILES= make -s -f $tmp/values.mk dv_nothing" 2>/dev/null | sed -n 's/^DV://p' | elsewhere > "$tmp/other"
  [ -s "$tmp/other" ] || return; printf '\n'; say 'Variables that lead to another copy of the project:'; awk -F'\t' '{ printf "  %s  %s\n", $1, $2 }' "$tmp/other"
  if yes_no 'As they are, that copy would be compiled and not this one. Shall they lead to this one? [Enter: yes, n: no]'; then awk -F'\t' '{ printf "export %s = %s\n", $1, $3 }' "$tmp/other" >> paths.mk; fi
}
find_paths() {  # <folder>...: writes the paths that are needed and that nobody sets into paths.mk, as far as they are found in this project or below the folders
  local name s c n again=1 tried=' '; missing=''
  say 'Looking for the missing paths...'; find "$here" "$@" -name '.?*' -prune -o -print 2>/dev/null > "$tmp/index"
  if [ ! -f paths.mk ]; then
    { echo '# Paths of this machine: make reads this file before the Makefile. Written by tools/setup.sh --paths, can be changed by hand. Do not commit it'
      team_env; printf '%s\n' "${E[@]}" | sed -n 's/^MAKEFILES=//p' | tr ' ' '\n' | grep . | sed 's/^/include /'; } > paths.mk
  fi
  for c in COMPILE_CMD RUN_CMD; do cut_command "${!c}"; case " $fix" in *' MAKEFILES='*) ;; *) set_value "$c" "$go${fix}MAKEFILES=$here/paths.mk $rest" mark ;; esac; done
  dry_make | flow_files > "$tmp/flow"; ready_file
  while [ "$again" = 1 ]; do again=0
    dry_make | flow_files > "$tmp/flow"
    { nobody_sets < "$tmp/says"; grep -E '\.f$' "$tmp/flow" | tr '\n' '\0' | xargs -0 cat 2>/dev/null | grep -oE '[$][({]?[A-Za-z_][A-Za-z_0-9]*' | tr -d '${(' | while IFS= read -r name; do
        team_env; printf '%s\n' "${E[@]}" | grep -q "^$name=" || grep -q "^export $name " paths.mk || printf '%s\n' "$name"; done; } | awk '!seen[$0]++' > "$tmp/names"
    while IFS= read -r name <&4; do case "$tried" in *" $name "*) continue ;; esac
      behind "$name" < "$tmp/flow" > "$tmp/behind"; [ -s "$tmp/behind" ] || continue      # no path behind it: an option and not a folder
      tried="$tried$name "; : > "$tmp/places"
      while IFS= read -r s; do S="$s" awk 'BEGIN { s = ENVIRON["S"]; l = length(s) } length($0) > l && substr($0, length($0) - l + 1) == s { print substr($0, 1, length($0) - l) }' "$tmp/index" > "$tmp/places"; [ ! -s "$tmp/places" ] || break; done < "$tmp/behind"
      # the places with the most of what stands behind it. In front: this project if the variable is one of the project (PRJ_WS_DIR) and not of a VIP,
      # the one that has the name of the variable, the newest version
      while IFS= read -r c; do n=0; while IFS= read -r s; do [ ! -e "$c$s" ] || n=$((n + 1)); done < "$tmp/behind"; printf '%s\t%s\n' "$n" "$c"; done < "$tmp/places" |
        N="$name" H="$here" awk -F'\t' 'BEGIN { n = tolower(ENVIRON["N"]); own = (n ~ /prj|proj|(^|_)ws(_|$)|work|trunk|repo|sandbox|design|rtl/ && n !~ /vip|uvc/); m = n; sub(/_(path|home|dir|root|base|loc|location)$/, "", m) }
          { b = tolower($2); sub(/.*\//, "", b); in_it = (index(ENVIRON["H"] "/", $2 "/") == 1 || index($2 "/", ENVIRON["H"] "/") == 1); print $1 "\t" (in_it == own) "\t" (b == n || b == m) "\t" (own && in_it) "\t" $2 }' |
        sort -t"$(printf '\t')" -k1,1nr -k2,2nr -k3,3nr -k5,5Vr | awk -F'\t' 'NR == 1 { max = $1; own = $4 } $1 == max && $4 == own { print $5 }' > "$tmp/best"
      n=$(wc -l < "$tmp/best"); c=$(head -1 "$tmp/best")
      if [ "$n" -gt 1 ]; then printf '\n'; say '%s: several places fit. What the Makefile expects in it:' "$name"; head -5 "$tmp/behind" | sed 's/^/     /'
        say 'The places:'; head -20 "$tmp/best" | awk '{ printf "  %d  %s\n", NR, $0 }'
        while :; do ask 1 'Which one? Type its number, another path, or 0 if none of them is right'
          case "$A" in 0) c='' ;; *[!0-9]*) c=$A; case "$c" in '~'/*) c=$HOME/${c#??} ;; esac; c=${c%/}; [ -e "$c$(head -1 "$tmp/behind")" ] || { say '%s does not exist' "$c$(head -1 "$tmp/behind")"; continue; } ;; *) c=$(sed -n "${A}p" "$tmp/best"); [ -n "$c" ] || continue ;; esac; break; done
      fi
      if [ -n "$c" ]; then printf 'export %s = %s\n' "$name" "$c" >> paths.mk; printf '  %s = %s\n' "$name" "$c"; again=1; else missing="$missing$name $(head -1 "$tmp/behind")
"; fi
    done 4< "$tmp/names"
  done
  into_this_copy
  [ -z "$missing" ] || { say 'Not found there (not every one of them has to be needed):'; printf '%s' "$missing" | awk '{ printf "  %s  ...%s\n", $1, $2 }'; }
}
if [ "${1:-}" = --paths ]; then shift
  [ $# -gt 0 ] || die 'Usage: %s' 'tools/setup.sh --paths <folder with the VIPs>'
  for d in "$@"; do [ -d "$FROM/$d" ] || [ -d "$d" ] || die '%s does not exist' "$d"; done
  cd "$FROM" && set -- $(for d in "$@"; do (cd "$d" && pwd); done) && cd "$ROOT" || exit 1
  find_paths "$@"; exec ./nightly.sh --dry-run
fi

if [ "${1:-}" = --apply ]; then
  f=code_drafts/settings.txt; [ -s "$f" ] || die 'there is no %s yet. In OpenCode: %s' "$f" '/find-settings'
  n=0
  while IFS= read -r l <&3; do
    name=${l%%=*}; case " COMPILE_CMD RUN_CMD SIM_LOG WAVE_FILE RTL_DIRS TB_DIRS HIERARCHY REQ_PATTERN OLD_TESTS VIP_DIRS VIP_ONLY GUARD_EXCLUDE " in *" $name "*) ;; *) continue ;; esac
    value=$(printf '%s' "$l" | sed -n "s/^[A-Z_]*='\([^']*\)'.*/\1/p"); why=$(printf '%s' "$l" | sed -n "s/^[A-Z_]*='[^']*'[ \t]*#* *//p")
    case "$name" in COMPILE_CMD|RUN_CMD) here=$(pwd -P); cut_command "$COMPILE_CMD"; x=$fix; cut_command "$value"; case "$value" in 'cd '*' && '*) value="${value%%&& *}&& $x$rest" ;; *) value=$x$rest ;; esac ;; esac      # the variables stay
    [ -n "$value" ] && [ "$value" != "${!name}" ] || continue
    printf '\n%s\n' "$name"; say '  now: %s' "${!name:--}"; say '  new: %s' "$value"; [ -z "$why" ] || printf '  (%s)\n' "$why"
    if yes_no 'Take it over? [Enter: yes, n: no]'; then set_value "$name" "$value"; n=$((n + 1)); fi
  done 3< <(tr -d '\r' < "$f")
  say '%s value(s) taken over' "$n"; tools/install.sh --permissions; say 'Next: %s' './nightly.sh --dry-run'; exit 0
fi
json_text() { printf '%s' "$1" | sed 's/[\\"]/\\&/g'; }

# ---------------------------------------------------------------- 1 model ----
PLACEHOLDER='MODEL-SERVER\|MODEL-NAME-ON-THE-SERVER'
servers() {  # the model servers in the configurations of OpenCode on this machine: address, model, key, context, output, file
  { printf '%s\n' opencode.json "${OPENCODE_CONFIG:-}" "$HOME"/.config/opencode/{opencode.json,opencode.jsonc,config.json} "$HOME"/.opencode/{opencode.json,opencode.jsonc} /etc/opencode/{opencode.json,opencode.jsonc}
    printf '%s\n' .opencode/{opencode.json,opencode.jsonc} opencode.jsonc; d=$ROOT; while [ "$d" != / ]; do d=$(dirname "$d"); printf '%s\n' "$d"/{opencode.json,opencode.jsonc,.opencode/opencode.json,.opencode/opencode.jsonc}; done
  } | while IFS= read -r f; do
    [ -f "$f" ] && ! grep -q "$PLACEHOLDER" "$f" || continue
    json_flat "$f" | F="$f" awk -F'\t' '
      $1 == "model" { std = $2 }
      $1 ~ /^providers?\./ { x = $1; sub(/^providers?\./, "", x); p = x; sub(/\..*/, "", p); x = substr(x, length(p) + 2)
        if (x ~ /^(settings|options)\.baseURL$/) { if (!(p in url)) order[++n] = p; url[p] = $2 }
        else if (x ~ /^(settings|options)\.apiKey$/) key[p] = $2
        else if (x ~ /^models\./) { m = substr(x, 8); a = ""
          if (match(m, /\.(modelID|id|name|family|status|package|reasoning|attachment|temperature|tool_call|tools|release_date|experimental|limit|capabilities|cost|options|settings|request|headers|variants|modalities)(\..*)?$/)) { a = substr(m, RSTART + 1); m = substr(m, 1, RSTART - 1) }
          if (!((p, m) in seen)) { seen[p, m] = 1; list[p, ++k[p]] = m; id[p, m] = m }
          if (a == "modelID" || (a == "id" && id[p, m] == m)) id[p, m] = $2; if (a == "limit.context") ctx[p, m] = $2; if (a == "limit.output") out[p, m] = $2 } }
      END { for (i = 1; i <= n; i++) { p = order[i]; if (!k[p]) { m = std; if (sub("^" p "/", "", m)) { list[p, ++k[p]] = m; id[p, m] = m } }
          for (j = 1; j <= k[p]; j++) { m = list[p, j]; first = (std == p "/" m ? 0 : 1); print first "\t" url[p] "\t" id[p, m] "\t" (key[p] == "" ? "none" : key[p]) "\t" ctx[p, m] + 0 "\t" out[p, m] + 0 "\t" ENVIRON["F"] } } }'
  done | sort -s -k1,1n | cut -f2- | awk -F'\t' '!seen[$1, $2]++'
}
offered() {  # <address> <key>: the models the server has
  local h=(); [ "$2" = none ] || h=(-H "Authorization: Bearer $2")
  curl -s -m 10 ${h[@]+"${h[@]}"} "$1/models" > "$tmp/models" 2>/dev/null && json_flat "$tmp/models" | awk -F'\t' '$1 ~ /^data\.[0-9]+\.id$/ { print $2 }'
}
reason() { if [ "$SCREEN_OUT" = 1 ]; then printf '%s' "${L_REASON_UI:-$L_REASON}"; else printf '%s' "$L_REASON"; fi; }
choose_server() {  # sets url, model, key, context, output
  local n i; url=''; servers > "$tmp/servers"; n=$(wc -l < "$tmp/servers"); context=0; output=0
  if [ "$n" -gt 0 ]; then
    say 'The model servers in the settings of OpenCode on this machine:'
    awk -F'\t' -v h="$HOME" '{ f = $6; if (index(f, h "/") == 1) f = "~" substr(f, length(h) + 1); printf "  %d  %s   %s   (%s)\n", NR, $2, $1, f }' "$tmp/servers"
    ask 1 'Which one? Type its number, or 0 to type another one'; i=$A
    case "$i" in *[!0-9]*|0) ;; *) [ "$i" -le "$n" ] && IFS=$'\t' read -r url model key context output _ < <(sed -n "${i}p" "$tmp/servers") ;; esac
  fi
  [ -z "$url" ] || return 0
  while :; do ask '' 'Address of the model server, e.g. http://10.1.2.3:8000/v1'; url=${A%/}; [ -n "$url" ] && break; done
  case "$url" in *://*) ;; *) url="http://$url" ;; esac; case "${url#*://}" in */*) ;; *) url="$url/v1" ;; esac
  ask none 'Key of the server (apiKey). Enter if it has none'; key=$A
  offered "$url" "$key" > "$tmp/ids"; n=$(wc -l < "$tmp/ids")
  if [ "$n" -gt 0 ]; then
    say 'The server answers. Its models:'; awk '{ printf "  %d  %s\n", NR, $0 }' "$tmp/ids"
    ask 1 'Which one? Type its number'; model=$(sed -n "$(printf '%s' "$A" | tr -cd '0-9')p" "$tmp/ids" | head -1); model=${model:-$(head -1 "$tmp/ids")}
  else while :; do ask '' 'Name of the model on the server (modelID)'; model=$A; [ -n "$model" ] && break; done; fi
}
write_model() {  # opencode.json from the example
  local j; j=$(cat opencode.example.json)
  j=${j/'http://MODEL-SERVER:8000/v1'/"$(json_text "$url")"}; j=${j/MODEL-NAME-ON-THE-SERVER/"$(json_text "$model")"}; j=${j/'{env:DEEPSEEK_KEY}'/"$(json_text "$key")"}
  [ "${context:-0}" -lt 1000 ] || j=${j/65536/"$context"}; [ "${output:-0}" -lt 1000 ] || j=${j/8192/"$output"}
  if [ -f opencode.json ]; then f=log/archive/opencode.json.$(date +%Y%m%d_%H%M%S); cp opencode.json "$f"; say 'The old opencode.json is kept: %s' "$f"; fi
  printf '%s\n' "$j" > opencode.json
}
title '1/4 Model server'
mkdir -p log/archive; v=$(oc_version)
[ -n "$v" ] || say "WARNING: 'opencode --version' gives no answer in this terminal"
[ -z "$v" ] || [ "${v%%.*}" -ge 2 ] || die 'opencode %s found. The permission files are in V2 format and V1 ignores them. Install V2 first' "$v"
now_set=''; [ ! -f opencode.json ] || grep -q "$PLACEHOLDER" opencode.json ||
  now_set=$(json_flat opencode.json | awk -F'\t' '$1 ~ /baseURL$/ { u = $2 } $1 ~ /modelID$/ { m = $2 } END { if (u != "" && m != "") print m "   " u }')
if [ -n "$now_set" ] && ! model_closed; then case "$L_REASON" in *'is not a private one'*) ;; *) say 'opencode.json has to be written again: %s' "$(reason)"; now_set='' ;; esac; fi
if [ -n "$now_set" ] && yes_no 'opencode.json is filled in: %s. Keep it? [Enter: yes, n: no]' "$now_set"; then :; else choose_server; write_model; fi
while :; do
  if ! model_closed; then
    case "$L_REASON" in *'is not a private one'*)
      host=$(json_flat opencode.json | awk -F'\t' '$1 ~ /baseURL$/ { print $2; exit }' | sed 's|.*://||; s|[/:].*||')
      if yes_no 'The address %s does not look like one of an internal network. Is this server inside your company? [Enter: yes, n: no]' "$host"; then set_value MODEL_HOST "$host"; continue; fi ;;
    esac
  fi
  [ -n "$v" ] || break
  say 'Asking the model for one word...'
  if oc_ready analyst; then say 'The model answers'; break; fi
  say 'It does not work: %s' "$(reason)"
  yes_no 'Enter other values? [Enter: yes, n: go on without the model]' || break
  choose_server; write_model
done

# -------------------------------------------------------------- 2 folders ----
title '2/4 Folders of the design and the testbench'
SKIP=(-type d '(' -name '.?*' -o -name node_modules -o -name work ')' -prune -o)
OURS='^(log|reviews|official|code_drafts|checker_tests|req|vp|vip_text|prompt|docs|tools|tr|tc|tb/dv_common|tests/(examples|generated|rejected))(/|$)|^tests/generated_'
names() { sed -e 's|^\./||' -e 's|/$||' | grep -v -x -F . | grep -v -E "$OURS"; }
# A folder that is a link to a place outside the project belongs to it, too. At most 2000 files of each are looked at, it could be an installation of a tool
find . "${SKIP[@]}" -type l -xtype d -print | names | while IFS= read -r l; do t=$(readlink -f "$l"); case "$t/" in "$here"/*) ;; *) case "$here/" in "$t"/*) ;; *) printf '%s\n' "$l" ;; esac ;; esac; done > "$tmp/links"
{ find . "${SKIP[@]}" -type d -print; while IFS= read -r l; do find -H "$l" "${SKIP[@]}" -type d -print 2>/dev/null | head -2000; done < "$tmp/links"; } | names > "$tmp/dirs"
{ find . "${SKIP[@]}" -xtype f \( "${HDL[@]}" \) -print; while IFS= read -r l; do find -H "$l" "${SKIP[@]}" -xtype f \( "${HDL[@]}" \) -print 2>/dev/null | head -2000; done < "$tmp/links"; } | names > "$tmp/files"
[ -s "$tmp/files" ] || die 'there is no Verilog, SystemVerilog or VHDL file below %s. This has to be the top folder of the project, with the design and the tests in it' "$ROOT"
grep -q ' ' "$tmp/files" && say 'WARNING: a folder or file with a space in its name cannot be used: %s' "$(grep -m1 ' ' "$tmp/files")"
looks() { tr '\n' '\0' < "$tmp/files" | xargs -0 grep -l -i -E "$1" 2>/dev/null; }
looks 'uvm_|(^|[^a-z_])(class|program|randomize|interface|initial)([^a-z_]|$)|[$]finish|UVM_TESTNAME' > "$tmp/bench"
looks '(^|[^a-z_])(always|always_ff|always_comb|rising_edge|architecture)([^a-z_]|$)' | grep -v -x -F -f "$tmp/bench" > "$tmp/logic"
# What was answered before counts. Then the last name in the path that says something (rtl, hdl... or tb, test, dv...). If there is none, or two that
# contradict each other, the files decide. Folders go up to the one above as long as everything below that is of the same kind
R=''; T=''; ! is_set RTL_DIRS || { R=$RTL_DIRS; T=$TB_DIRS; }
R="$R" T="$T" awk -v dirs="$tmp/dirs" -v bench="$tmp/bench" -v logic="$tmp/logic" '
  function up(d) { return d ~ /\// ? substr(d, 1, match(d, /\/[^\/]*$/) - 1) : "." }
  function known(d, list,   a, i, k, best) { k = split(list, a, " "); best = 0; for (i = 1; i <= k; i++) if (index(d "/", a[i] "/") == 1 && length(a[i]) > best) best = length(a[i]); return best }
  BEGIN { while ((getline x < "tr/folders.txt") > 0) if (split(x, y, " ") == 2) word[y[2]] = y[1] }
  function named(d,   s, k, i, g, last, both) {
    k = split(tolower(d), s, "/"); last = ""
    for (i = k; i > 0; i--) { g = ""; if (s[i] ~ /^(rtl|hdl|vhdl|verilog)$/) g = "rtl"
      else if (s[i] ~ /^(tb|tbs|test|tests|testbench|testbenches|verif|verification|dv|sim|simulation|uvm|env|formal|fpv|sva|assertions?|checkers?|agents?|sequences?|vips?|cosim|coverage)$/ || s[i] ~ /[-_](tb|dv|test|tests|testbench|uvm|vip|verif)$/ || s[i] ~ /^(tb|uvm|pre_dv)[-_]/) g = "tb"
      else if (word[s[i]] ~ /^(rtl|tb)$/) g = word[s[i]]
      if (g != "" && last == "") last = g; else if (g != "" && g != last) both = 1 }
    if (last != "") return !both ? last : (last == "rtl" ? (t[d] * 2 >= n[d] ? "tb" : "rtl") : (l[d] * 2 > n[d] ? "rtl" : "tb"))
    for (i = k; i > 0; i--) if (s[i] ~ /^(design|src|source|sources|syn|ip|ips)$/ || word[s[i]] == "source") return "rtl"
    return t[d] * 2 >= n[d] ? "tb" : "rtl" }
  FILENAME == dirs { if ($0 != ".") { p = up($0); child[p] = child[p] "\n" $0 } next }
  FILENAME == bench { t[up($0)]++; next }
  FILENAME == logic { l[up($0)]++; next }
  { n[up($0)]++ }
  END { for (d in n) { r = known(d, ENVIRON["R"]); b = known(d, ENVIRON["T"]); kind[d] = (r + b ? (r >= b ? "rtl" : "tb") : named(d)); for (p = d; ; p = up(p)) { bs[p] += t[d]; ls[p] += l[d]; has[p, kind[d]] += n[d]; if (p == ".") break } }
    for (d in n) { k = kind[d]; other = (k == "tb" ? "rtl" : "tb"); top = d
      while (top != ".") { p = up(top); if (p == "." || (p, other) in has) break
        m = split(substr(child[p], 2), c, "\n"); ok = 1; for (i = 1; i <= m; i++) if (!((c[i], k) in has)) ok = 0; if (!ok) break; top = p }
      best[k "\t" top] = has[top, k] }
    for (x in best) { top = substr(x, index(x, "\t") + 1); print x "\t" best[x] "\t" (ls[top] > bs[top] ? "logic" : "") } }' "$tmp/dirs" "$tmp/bench" "$tmp/logic" "$tmp/files" | sort -t"$(printf '\t')" -k1,1 -k2,2 | awk -F'\t' '{ k[NR] = $1; d[NR] = $2; n[NR] = $3 "\t" $4 }
  END { for (i = 1; i <= NR; i++) { inside = 0; for (j = 1; j <= NR; j++) if (j != i && k[j] == k[i] && index(d[i] "/", d[j] "/") == 1) inside = 1; if (!inside) print k[i] "\t" d[i] "\t" n[i] } }' > "$tmp/kinds"
W=$(text 'files'); export W
say 'Design, the AI will not be able to read it:'; awk -F'\t' '$1 == "rtl" { printf "  %d  %s   (%d %s)\n", NR, $2, $3, ENVIRON["W"] }' "$tmp/kinds"; grep -q '^rtl' "$tmp/kinds" || printf '  -\n'
say 'Testbench and tests, the AI will read it:'; M=$(text 'looks like design, is it?') awk -F'\t' '$1 == "tb" { printf "  %d  %s   (%d %s)%s\n", NR, $2, $3, ENVIRON["W"], ($4 == "logic" ? "   <- " ENVIRON["M"] : "") }' "$tmp/kinds"; grep -q '^tb' "$tmp/kinds" || printf '  -\n'
while :; do
  ask '' 'Is this right? Enter: yes. If not: type the numbers of ALL design folders, e.g. 1 3'
  [ -n "$A" ] || { rtl=$(awk -F'\t' '$1 == "rtl" { print $2 }' "$tmp/kinds" | paste -sd' ' -); bench=$(awk -F'\t' '$1 == "tb" { print $2 }' "$tmp/kinds" | paste -sd' ' -); break; }
  case "$A" in *[!0-9\ ]*) continue ;; esac
  rtl=$(L=" $A " awk -F'\t' 'index(ENVIRON["L"], " " NR " ") { print $2 }' "$tmp/kinds" | paste -sd' ' -); bench=$(L=" $A " awk -F'\t' '!index(ENVIRON["L"], " " NR " ") { print $2 }' "$tmp/kinds" | paste -sd' ' -); break
done
[ -n "$rtl" ] || die 'no folder of the design is known, so nothing would be closed to the AI. Start again and type the numbers of the design folders'
case " $rtl " in *' . '*) die 'files of the design are directly in %s, not in a folder of their own, so they cannot be closed to the AI. Start setup.sh one folder higher' "$ROOT" ;; esac
case " $bench " in *' tb '*) ;; *) bench="${bench:+$bench }tb" ;; esac      # tb/dv_common of this package is there
set_value RTL_DIRS "$rtl"; set_value TB_DIRS "$bench"; tools/install.sh --permissions

# ------------------------------------------------------------- 3 commands ----
title '3/4 Commands for compile and simulation'
find . "${SKIP[@]}" -xtype f \( -iname 'makefile*' -o -name '*.mk' -o -name '*.do' -o -name '*.tcl' \) -print | names | grep -v '\.new$' > "$tmp/make"
while IFS= read -r f; do case "${f##*/}" in [Mm]akefile|GNUmakefile) ;; *) continue ;; esac
  d=$(dirname "$f"); s=5; grep -q -E '^[^#]*sim_debug[^=]*:' "$f" && s=2; case "/$d/" in */run*/*) s=$((s - 1)) ;; esac; printf '%s\t%s\n' "$s" "$d"; done < "$tmp/make" | sort -s -k1,1n | cut -f2 > "$tmp/run"
n=$(wc -l < "$tmp/run"); dir=$(head -1 "$tmp/run"); test_var=TEST_NAME; seed_var=''
old=$(printf '%s' "$COMPILE_CMD" | sed -n 's/^cd \([^ ]*\) && .*/\1/p'); i=$(grep -n -x -F -- "${old:--}" "$tmp/run" | cut -d: -f1)
if [ "$n" -gt 1 ]; then
  say 'There is a Makefile in these folders:'; awk '{ printf "  %d  %s\n", NR, $0 }' "$tmp/run"
  ask "${i:-1}" 'In which one do you start a test? Type its number'; dir=$(sed -n "$(printf '%s' "$A" | tr -cd '0-9')p" "$tmp/run" | head -1); dir=${dir:-$(head -1 "$tmp/run")}
elif [ "$n" = 0 ]; then ask "${old:-.}" 'There is no Makefile here. In which folder do you start a test?'; dir=${A%/}; fi
if [ -s "$tmp/make" ]; then
  x=$(tr '\n' '\0' < "$tmp/make" | xargs -0 cat 2>/dev/null | grep -oE 'UVM_TESTNAME=[$][({][A-Za-z_0-9]+' | head -1 | sed 's/.*[({]//'); test_var=${x:-TEST_NAME}
  seed_var=$(tr '\n' '\0' < "$tmp/make" | xargs -0 cat 2>/dev/null | grep -oE 'sv_seed[ =]+[$][({][A-Za-z_0-9]+' | head -1 | sed 's/.*[({]//')
fi
go=''; [ "$dir" = . ] || go="cd $dir && "; cd_dir=$go
cut_command "$COMPILE_CMD"; keep=$fix; compile=$rest; cut_command "$RUN_CMD"; run=$rest; first=1; ! is_set RUN_CMD || first=0
vm_run 30 'command -v vsim || command -v qrun' > /dev/null 2>&1 || say 'WARNING: Questa (vsim) is not known in this terminal. Your tests run only in a terminal that knows it'

# Variables of the terminal that lead to the project this folder was copied from? Then that one would be compiled, without the tests of the AI
: > "$tmp/samples"; for d in $rtl $bench; do D="$d/" awk 'index($0, ENVIRON["D"]) == 1 { print; exit }' "$tmp/files"; done > "$tmp/samples"
team_env; printf '%s\n' "${E[@]}" | elsewhere > "$tmp/other"
if [ -s "$tmp/other" ]; then
  printf '\n'; say 'Variables that lead to another copy of the project:'; awk -F'\t' '{ printf "  %s  %s\n", $1, $2 }' "$tmp/other"
  if yes_no 'As they are, that copy would be compiled and not this one. Shall they lead to this one? [Enter: yes, n: no]'; then keep="$keep$(awk -F'\t' '{ printf "%s=%s ", $1, $3 }' "$tmp/other")"; fi
fi
set_value COMPILE_CMD "$cd_dir$keep$compile" mark; set_value RUN_CMD "$cd_dir$keep$run" mark

# Can make read its files? If not, paths are missing
need_files() { grep -q -E "No such file or directory|No rule to make target" "$tmp/says" && nobody_sets < "$tmp/says" | grep -q .; }
ask_folders() {  # asks where the missing files are and looks there. Enter: goes on without
  printf '\n'; say 'Variables that the Makefile uses and that are not set in this terminal: %s' "$(nobody_sets < "$tmp/says" | head -8 | paste -sd' ' -)"
  ask '' 'Files are missing, for example those of a VIP. In which folder are they (several: with a space between them)? The paths are looked for there. Enter: go on without'
  set -- $(printf '%s' "$A" | sed -E "s#(^| )~/#\\1$HOME/#g"); [ $# -gt 0 ] || return 1
  if find "$@" -maxdepth 0 > /dev/null 2>&1; then find_paths "$@"; else say '%s does not exist' "$*"; fi
}
missing=''; case "$compile" in make\ *) dry_make > "$tmp/says"; while need_files; do ask_folders || break; dry_make > "$tmp/says"; done; cut_command "$COMPILE_CMD"; keep=$fix ;; esac

# What the targets of the Makefile do, as make itself lists their commands (-n starts nothing): compile, run (without a window) or window
kind_of() {  # <target, variables>: prints the kind, a tab, and "test" if the name of the test gets into the commands
  local x f; x=$(vm_run 60 "$cd_dir${keep}make -n $1 $test_var=DV_TEST ${seed_var:-SEED}=1" 2>/dev/null) || return
  for f in $(printf '%s' "$x" | tr -s ' \t;&|"' '\n' | grep -E '\.(csh|tcsh|sh|do|tcl|pl|py)$' | sort -u | head -5); do case "$f" in /*) ;; *) f=$dir/$f ;; esac; [ ! -f "$f" ] || x="$x
$(head -2000 "$f")"; done
  printf '%s\n' "$x" | sed -e ':a' -e '/\\$/N; s/\\\n/ /; ta' | awk '{ s = " " $0 " "; gsub(/[;&|()"]/, " ", s); sub(/#.*/, "", s) }
    s ~ /[ \/@-](vsim|qrun) / && s !~ / -(compile|optimize) / { sim = 1; if (s ~ / -(c|batch) / && s !~ / -gui /) batch = 1; else gui = 1 }
    s ~ /[ \/@-](vlog|vcom|vopt|sccom) / || s ~ / -(compile|optimize) / { comp = 1 }
    /DV_TEST/ { test = 1 }
    END { k = (sim ? (batch && !gui ? "run" : "window") : (comp ? "compile" : "")); if (k != "") print k "\t" (test ? "test" : "") }'
}
targets() {
  local t k
  cat "$dir"/[Mm]akefile "$dir"/GNUmakefile 2>/dev/null | grep -oE '^[A-Za-z_][A-Za-z0-9_.-]*([[:space:]]+[A-Za-z0-9_.-]+)*[[:space:]]*::?([^=]|$)' | sed 's/:.*//' | tr -s ' \t' '\n\n' | grep . | awk '!seen[$0]++' | head -60 |
    while IFS= read -r t; do k=$(kind_of "$t"); [ -z "$k" ] || printf '%s\t%s\t%s\n' "${k%%	*}" "$t" "${k#*	}"; done
}
windowless() {  # <target that opens the window>: is there a variable in its call of vsim with which it runs without? Prints <NAME>="<value>"
  local v x m; for m in Makefile makefile GNUmakefile; do [ ! -f "$dir/$m" ] || break; done
  dry_make | flow_files | tr '\n' '\0' | xargs -0 grep -hE 'vsim|qrun|VSIM|QRUN' 2>/dev/null | grep -v '^[[:space:]]*#' | grep -oE '[$][({][A-Za-z_][A-Za-z_0-9]*[)}]' | tr -d '${}()' | sort -u | grep -v -i -E 'test|seed|top|lib|work|dir|path|home' | head -20 |
    while IFS= read -r v; do printf 'include %s\n$(info DV:$(%s))\n' "$m" "$v" > "$tmp/w.mk"
      x=$(vm_run 60 "$cd_dir${keep}make -n -f $tmp/w.mk $1" 2>/dev/null | sed -n 's/^DV://p' | head -1); case "$x" in *[\'\"]*) continue ;; esac
      case " $x " in *' -gui '*) x=$(printf ' %s ' "$x" | sed 's/ -gui / -c /; s/^ *//; s/ *$//') ;; *) x="${x:+$x }-c" ;; esac
      case "$(kind_of "$1 $v=\"$x\"")" in run*) printf '%s="%s"\n' "$v" "$x"; break ;; esac; done
}
[ "$first" = 0 ] || case "$compile" in make\ *) targets > "$tmp/targets"
  if [ -s "$tmp/targets" ]; then printf '\n'; say 'Targets of the Makefile:'
    C=$(text 'only compiles') R=$(text 'runs without a window') X=$(text 'opens the window of the simulator, the scripts cannot use it') awk -F'\t' '{ print "  " $2 "   " ($1 == "compile" ? ENVIRON["C"] : $1 == "run" ? ENVIRON["R"] : ENVIRON["X"]) }' "$tmp/targets"
    pick() { K="$1" P="$2" awk -F'\t' '$1 == ENVIRON["K"] { n = 2; if (tolower($2) ~ ENVIRON["P"]) n = 1; if ($3 == "test") n -= 0.5; if (best == "" || n < min) { best = $2; min = n } } END { print best }' "$tmp/targets"; }
    x=${compile#make }; k=$(T="${x%% *}" awk -F'\t' '$2 == ENVIRON["T"] { print $1 }' "$tmp/targets")
    c=$(pick compile '^(compile|comp|build|vlog|elab|all)$'); r=$(pick run '^(sim|run|batch|regress|cmd|test)'); [ "$k" != run ] || r=${x%% *}
    [ -z "$c$r" ] || { compile="make ${c:-$r}"; [ -z "$r" ] || run="make $r $test_var=@TEST@ ${seed_var:-SEED}=@SEED@"; }
    if [ "$k" = window ] && [ -z "$r" ]; then v=$(windowless "${x%% *}"); [ -z "$v" ] || { r=$v; run="make ${x%% *} $v $test_var=@TEST@ ${seed_var:-SEED}=@SEED@"; [ -n "$c" ] || compile="make ${x%% *} $v"; say 'With %s it runs without the window' "$v"; }; fi
    [ "$k" != window ] || [ -n "$r" ] || say 'None of the targets runs a test without the window. Look at the lines with vsim in the Makefile: is there a variable for its options? Then -c belongs there, for example make %s VSIM_OPTS=-c' "${x%% *}"
  fi ;; esac
case "$run" in 'make sim_debug TEST_NAME=@TEST@'*) [ "$first" = 0 ] || run="make sim_debug $test_var=@TEST@ ${seed_var:-SEED}=@SEED@" ;; esac
ask_command "$compile" 'Command that compiles, as you type it in %s' "$dir"; compile=$A
ask_command "$run" 'Command that runs one test. @TEST@ stands for the name of the test, @SEED@ for the seed'; run=$A
guess=''; if [ -z "$seed_var" ] && [ "$first" = 1 ]; then guess=1; fi
case "$run" in *@TEST@*) ;; *) say 'WARNING: without @TEST@ every run would start the same test' ;; esac
[ -n "$seed_var" ] || say 'Note: no -sv_seed was found in the Makefiles. If the seed does not reach vsim, all runs of a test are the same. /find-settings looks at it more closely'
set_value COMPILE_CMD "$cd_dir$keep$compile"; set_value RUN_CMD "$cd_dir$keep$run" "$guess"

# ---------------------------------------------------------------- 4 trial ----
title '4/4 Trial: model, permissions, compile'
ok=0; if yes_no 'It compiles your project once and takes as long as that takes. Start? [Enter: yes, n: no]'; then
  missing=''; while :; do ./nightly.sh --dry-run < /dev/null; if grep -q -x 'DRY RUN OK' log/summary.txt; then ok=1; break; fi
    if grep -q '^window' log/missing_here.txt 2>/dev/null; then
      ask_command "$compile" 'Command that compiles, as you type it in %s' "$dir"; [ "$A" != "$compile" ] || break
      case "$A" in "$compile "*) run="$run ${A#"$compile "}" ;; esac; compile=$A; ask_command "$run" 'Command that runs one test. @TEST@ stands for the name of the test, @SEED@ for the seed'; run=$A
      cut_command "$COMPILE_CMD"; set_value COMPILE_CMD "$go$fix$compile"; set_value RUN_CMD "$go$fix$run" mark; continue; fi
    [ -n "$missing" ] || grep -q '^variables' log/missing_here.txt 2>/dev/null || grep -a -q -E 'Failed to open|Cannot open|No such file' log/last_compile.log 2>/dev/null || break
    dry_make > "$tmp/says"; ask_folders || break
  done
fi
printf '\n'
if [ "$ok" = 1 ]; then say 'Done. Next: open this folder as a project in OpenCode or OpenChamber and type %s. It finds the remaining values. Then here: %s' '/find-settings' 'tools/setup.sh --apply'
else say 'To repeat the trial: %s. To answer the questions again: %s' './nightly.sh --dry-run' 'tools/setup.sh'; fi
DV_END_OF_FILE
put 'tools/versions.txt' 4f19507607679b42f9dfab5ca000c4de5378cc08ba701cf04fb38ae292ab9a80 <<'DV_END_OF_FILE'
00d91b1d5095c5a7
0481949dd5bdd08c
05be3c4c7cd82be8
07271e12eaa454c4
086eff7ef6634351
099ed17e4dfc02ce
0a69d4c0ededf6b3
0d9615abf04fa132
0dd771afbd60ef39
0e13f95f418e4080
0e1e0236838f0cef
0e2caeb2e94f678e
0f39a0ca50b408bf
107469a76666f539
11157da85a76ec62
117487a6305451d1
11d8b061d43d2b8d
1285293577dc34c3
12902b3f18871c60
13955e45fb2c082d
1630ec11b4502378
1877f0c2627f385e
1892c031f23da448
1d7ee12dfadd8c59
1f4da706f640bc4c
2114d4d24e10c9f8
2315b883d07609d6
24b9ab14bd858588
2534a0720cbf9515
257811235a377f9e
270656fd8374b6fe
2806b4e1c63c18fe
2860d73721fe6d07
28c348512905f630
29b8a6ac733eb14e
2aab9119428e7f68
2c5b612ec18af2fc
2cc26080cc3bc11c
2e379a445fe1a2f2
2eb70c8a2dca4fb1
2f13f1568e01080a
30236507a46c5fe3
32ff61aa01e23e75
3341fd89eaff2fb7
369e11a1c5dff8c1
3804bf723186c78f
386e8f69fd07ccf3
38f5b089c33b281b
3931eafc5d258864
39f2215660cf2935
3b2c9369521890b5
3b2e76277ddf6b39
3ca914ddb8f6eac8
3cc0287febcab8c2
3e8395f514f73231
3eb1b6b417446c6e
3ee8bc8c3e89b388
3f6345a3fecf1bc3
3fd60cfa013510f2
45096437aa95c427
463008f81bc5ac59
489362c3a1ca8e5f
4a633c27a59b37cf
4b63311ab751119f
4d13f86110f3aad6
4d843bc4a1a2b542
4d8a8b23f1fe2e7d
4f04f8353292dd81
4f5abb5b0183951d
4f6b754dcbd8ab30
4f86d81e84ae321d
50eb6f6433559354
51d722066220a75b
53f5235c88625a78
583105a3ab5ab476
587c690ab6e369a8
5a90baadad972843
5a9ceb0da52030ce
5c0d6830e4ded991
5c85fa6ddcd743f1
5c98dbd6db5a22e3
5ce4f9558e7311f7
5d23b3f502f97ecf
5d9a1486119d4335
5e638b24c84f8cd8
5fb487477084eff6
610d8bd67693788b
618a705be2bf1d05
61adaccf71aa9952
63c10c910ba214f8
6461f4f2d07473c9
656cc038ff1fd9e6
671929f013e44d05
678714fcdd922d3b
684d8e39c26dfc7f
69ab9c72d78f8edd
6a0981309180c122
6a8cdd31919d4915
6abcf47b9066d10f
6b31475739589683
6bf844152cb385c7
6c1e9e85efd95218
6c90fe5522acc078
6cb6a2fc93786cf5
6e201bd7d4402315
6f8da137f28c985d
707c50e8499f6e45
714551ca63802c94
753d261dc27a8d99
757501eef534d754
75fb734d9f0d3ce9
778042529db2d273
77a760c8a040654c
77b650955b0f2af9
77f58ac2aee5063a
78293b9696e16c8a
78ed4ee9afe0f4c6
790555165fe2c48b
79fecce96116a318
7a426d2fe8971f81
7a48de4ccd574805
7aa09bc78235d547
7b3e8f9058eb4d70
7c8b9cec07002f1c
7c97db9d66283d02
7e4d4e06cb9b0678
805969e6ec8d73b3
811e00a380ec372a
816f0daef1dcb4f6
81deba78bcc4d10a
82f64b7a5ca7ab07
84203684e25e1231
8674099af462f792
87b974eb42f48f2c
8882c7f0f83ca1fd
88bf0383dd40629c
8b6f1ff09eb08ff5
8b7de88cff6d5565
8d6edf8efd6ed9ba
8e13568a0d39f876
9005197a48326cc8
9147f1113b1e0e6c
91b96f6c277cf665
929c0c5c2e542097
92b793ee458bd81d
935eaa57de939657
938483e3a753e40d
942bb8155c481008
9477316b7b2aa855
9482e33c20126d64
95744b29f6582475
96c6edefe074599c
9794c01eeb90b0b6
994cf540f68a7a0b
9af805f16edb3f44
9b9f2001fce9dc65
9beaa7fc43438fee
9bee5f1256b72bbb
9d07f956520afbac
9daab69b3ec6ff42
9e2f3df859725e7d
9ec096eb62d31d4d
9f8c75d2959fdb0e
a0335e118a32d665
a0e2e13bfb1a40ba
a1ff57b54bb09ff4
a24beb2b313b739e
a24cebb4c666070b
a37e72a600ea030a
a4b18396db497ea6
a52bf5087b1a3416
a652f8e1d63a0cc5
a723e0272f581a35
a826896432982a0d
a86a627105647df8
a908d2e05cba7c34
a91e926800ea7ef3
a95d5f0215009c35
a9a417c631b8db60
ac927bf053c3f07c
acc07309a1b9d36d
ad25c1a99724e349
ad2e5829cb4e2223
ad8dfb3d51ba489a
ad928ccd72e35057
ae842ec05b550f18
b11e0c176c7c7c32
b1731897d0051b79
b1ac0fc6fe54e883
b27d9e59912f4496
b330d6fe88513a70
b40377f865266544
b4c27d33db5a41d9
b4e7e60dc5aa3d99
b56ebe64e72f7646
b57fd5969875794d
b60347f6ad1acabf
b6471fadbe3a8b99
b721dd14b982a689
b858d71384e97be9
b8c393e4c5de92da
b9b94f1f6c6f58e8
b9bb6efb8a108121
bcb74cc8c6e64e13
be01ac321437a749
bed5cfa9180c0e46
befd1c0c7666b200
bfb8b98345f4b2d9
bfd74bf95fabe929
c1534158988fa731
c18eb7227ce02399
c27e0dcd854578c1
c451e566b4d14546
c5d84a07341d140b
c815f555b626b56a
c8e9ca21e9acc3c1
c9a3242fa4591871
c9e50ac3b8903718
cb44f496d1482624
cb87e428742bd998
cbb41c684a4799cc
cc1e0517f9eeef83
cc6bd7de4dd54dd2
ccfa41978d307a76
cd3cdfa5c44da961
cd78826da97b00f0
ce980e042489626c
d25e54fe66c74dcb
d32cf5ddea03455c
d4fdf84bd99a2430
d6d56eb3e63eb782
d78706fd667014b8
d7de3d153a3ff5cf
d8819cb4516b2a83
d99ef003aa8ccbe5
dabbaac73f00731c
db77f2ccc98458a7
dc0fdde86a7d92bd
dc600e41f74721a3
dda7ff69b0a903a6
deaea2a68ff572ea
df09b07c69d1536d
df6b0d76eaba0aa9
dfbeb19e7b00be00
e01822e0ccaa0fa9
e04be3961cd48a44
e191427416a31df4
e1a380bfce4400dc
e3b31f91b24ea45f
e48083a1151038a9
e673b0a447112acd
e7a2361bb3712d96
e97b88f7a93bddac
ea86d17a108fc579
eac6c3815e90b5d1
eb739cba2ba868ba
ed810d8f8f178131
edb8596d70d7e779
ee42cbfb78a7e047
f02678db806a520c
f05dd417a7fa3e50
f29e6b262cfafb18
f37bbb69d73254ab
f5225ff462b12299
f58f9d2be1e02ca2
f62c31e69ec13396
f633403fcd3c7a1c
f6da33760baa61cc
f725223cfa559885
f7333f7903293ed7
fa5575dfe71f9031
fa5a75567113ce9e
fa81ed0943a59115
face0e2675aed039
fb4df81fed37cb17
fc9a0f33e68de6ba
fd425d1bce5d061a
fdeb20be185ab48d
ff303a3e582d85d7
DV_END_OF_FILE
put 'tr/folders.txt' 4fa28a9a6d520085896d015818975a42b9fbf4b1fbad72c2ccd12cc24503d166 <<'DV_END_OF_FILE'
rtl tasarim
rtl tasarimlar
tb dogrulama
tb testler
tb benzetim
tb simulasyon
source kaynak
source kaynaklar
DV_END_OF_FILE
put 'tr/messages.tsv' 4f02eaa5ff16aea590ee37c85592240fe981f877540224355278f320b5f9c78f <<'DV_END_OF_FILE'
y yes	y yes e evet
names of time functions	zaman|sure|bas(i|langic)?$|son(u)?$
ERROR	HATA
WARNING	UYARI
Usage: %s	Kullanım: %s
%s does not exist	%s yok
%s is missing	%s eksik
%s is not in draft, it is in '%s'	%s draft klasöründe değil, '%s' içinde
correct these first: %s	önce bunları düzelt: %s
OPEN QUESTION:	AÇIK SORU:
not approved while a question is open. Ask the owner of the requirement, then empty the open_questions field	açık soru varken onaylanmaz. Requirement sahibine sor, sonra open_questions alanını boşalt
REQUIREMENT	REQUIREMENT
EXPECTED RESULT	BEKLENEN SONUÇ
STIMULUS	UYARAN
CHECKER	CHECKER
TEST IN THE VP	VP'DEKİ TEST
EARLIER REJECT NOTE	ÖNCEKİ RET NOTU
Does the expected result come from this requirement, and is it complete? [y/n]	Beklenen sonuç bu requirement'tan mı çıkıyor ve tam mı? [e/h]
Not approved, it stays in draft. To correct it: %s	Onaylanmadı, draft'ta kalıyor. Düzeltmek için: %s
  '%s' is not locked yet. Write it, verify it, then: %s	  '%s' henüz kilitli değil. Yaz, dene, sonra: %s
FORBIDDEN %s:%s: %s: %s	YASAK %s:%s: %s: %s
FORBIDDEN %s: Turkish text, line %s	YASAK %s: Türkçe metin, satır %s
CLEAN: %s	TEMİZ: %s
compile.sh takes no arguments	compile.sh argüman almaz
LANGUAGE ERROR in %s: write comments, names and messages in English	DİL HATASI, %s: yorum, isim ve mesajlar İngilizce olmalı
INFRASTRUCTURE: no license. This is not a code error, do not change the test.	ALTYAPI: lisans yok. Kod hatası değil, testi değiştirme.
COMPILE OK (%s s)	DERLENDİ (%s sn)
COMPILE FAILED (first 25 error lines, all of them in %s)	DERLENMEDİ (ilk 25 hata satırı, tamamı %s içinde)
The compile did not end within %s seconds	Derleme %s saniyede bitmedi
another nightly.sh is running	başka bir nightly.sh çalışıyor
--- finished %s	--- bitti %s
%s	%s
=== nightly run %s	=== gece koşusu %s
host=%s rtl=[%s] tb=[%s] vsim=[%s] skill=%s model=%s	makine=%s rtl=[%s] tb=[%s] vsim=[%s] skill=%s model=%s
WARNING: not inside tmux, the run stops if the connection is lost	UYARI: tmux içinde değil, bağlantı koparsa koşu durur
STOPPED: a locked file has changed. If the change is intended, lock it again with tools/lock.sh	DURDU: kilitli bir dosya değişmiş. Değişiklik bilerek yapıldıysa tools/lock.sh ile yeniden kilitle
STOPPED: %s	DURDU: %s
opencode %s, the model answers	opencode %s, model cevap veriyor
STOPPED: the environment does not compile even without a generated test	DURDU: ortam, üretilen test olmadan bile derlenmiyor
the environment compiles	ortam derleniyor
DRY RUN OK	PROVA TAMAM
%s: in '%s', this script does not run it	%s: '%s' içinde, bu script onu koşmaz
%s: %s does not exist	%s: %s yok
%s: not in approved (%s), skipped	%s: approved içinde değil (%s), atlandı
%s: marked WRITE BY HAND, not given to the AI	%s: WRITE BY HAND işaretli (elle yazılacak), AI'a verilmedi
%s: approved_by is empty, run ./approve.sh first	%s: approved_by boş, önce ./approve.sh çalıştır
%s: missing | %s	%s: missing | %s
%s: stays in approved | model error: %s	%s: approved'da kaldı | model hatası: %s
STOPPED: the model gave no answer for 2 test cases in a row	DURDU: model art arda 2 test case'te cevap vermedi
%s: forbidden | file changed during the AI call: %s	%s: forbidden | AI çalışırken değişen dosya: %s
STOPPED: a protected file has changed. If you did not change it, look with 'svn diff' and undo with 'svn revert'	DURDU: korunan bir dosya değişti. Sen değiştirmediysen 'svn diff' ile bak, 'svn revert' ile geri al
%s: forbidden | %s	%s: forbidden | %s
STOPPED: no license, %s stays where it is	DURDU: lisans yok, %s yerinde kaldı
%s: not_compiled | %s	%s: not_compiled | %s
STOPPED: %s, %s stays where it is	DURDU: %s, %s yerinde kaldı
%s: review | %s/%s passed, checks=%s	%s: review | %s/%s geçti, check sayısı=%s
  no review packet: %s	  inceleme paketi çıkmadı: %s
%s: fail | %s/%s passed, failing seeds:%s | %s	%s: fail | %s/%s geçti, kalan seed:%s | %s
no test case in approved	approved içinde test case yok
limit reached (%s), the rest stays in approved	sınıra gelindi (%s), kalanlar approved'da bekliyor
%s tests wait in review (QUEUE_LIMIT=%s), review them first	review'da %s test bekliyor (QUEUE_LIMIT=%s), önce onları incele
it is %s, the rest stays where it is	saat %s oldu, kalanlar yerinde duruyor
stopped (signal)	durduruldu (sinyal)
the log is empty	log boş
no license	lisans yok
no UVM summary: it crashed, timed out or the test did not start	UVM özeti yok: çökmüş, süresi dolmuş ya da test başlamamış
the test in the log is '%s', expected '%s'	log'daki test '%s', beklenen '%s'
UVM_FATAL=%s	UVM_FATAL=%s
UVM_ERROR=%s	UVM_ERROR=%s
0 checks	hiç kontrol yapılmamış (0 check)
simulator error: %s line(s)	simülatör hatası: %s satır
the number of checks is not in the log	log'da check sayısı yok
the approved checker ('%s') made no check for %s	onaylanan checker ('%s') %s için hiç kontrol yapmadı
the approved checker ('%s') never measured this for %s: %s	onaylanan checker ('%s') %s için şunu hiç ölçmedi: %s
did not end within %s seconds	%s saniyede bitmedi
opencode does not work: '%s --version' gave no answer (settings.sh: OPENCODE)	opencode çalışmıyor: '%s --version' cevap vermedi (settings.sh: OPENCODE)
opencode %s found. The permission files are in V2 format and V1 ignores them. Install V2 first	opencode %s bulundu. İzin dosyaları V2 biçiminde, V1 onları yok sayar. Önce V2'yi kur
the model did not answer: %s	model cevap vermedi: %s
%s is not in review (%s)	%s review içinde değil (%s)
%s does not exist, first run: %s	%s yok, önce çalıştır: %s
the test or the test case has changed since the last run, first run: %s	son koşudan sonra test ya da test case değişmiş, önce çalıştır: %s
%s is ready, warnings: %s	%s hazır, uyarı sayısı: %s
there is no packet, first run: %s	inceleme paketi yok, önce çalıştır: %s
Not marked: %s	İşaretlenmemiş: %s
the checklist is not complete: %s	kontrol listesi tamam değil: %s
the test has changed since the packet. A new packet is needed: %s	paketten sonra test değişmiş. Yeni paket gerekli: %s
the test case has changed since the packet. A new packet is needed: %s	paketten sonra test case değişmiş. Yeni paket gerekli: %s
sections 1-7 of the packet were edited. New packet: %s	paketin 1-7. bölümleri elle değiştirilmiş. Yeni paket: %s
the packet has text that is not in English. Correct your notes, or build a new packet: %s	pakette İngilizce olmayan metin var. Notunu düzelt ya da yeni paket çıkar: %s
Note: the RTL revision has changed since the run (%s -> %s). The official run will run it again.	Not: koşudan sonra RTL sürümü değişmiş (%s -> %s). Resmi koşu bunu yeniden koşacak.
%s is in '%s', there is no test to reject	%s '%s' içinde, reddedilecek test yok
Unknown code: %s	Bilinmeyen kod: %s
the explanation cannot be empty: the model reads it when it writes the test again	açıklama boş olamaz: model testi yeniden yazarken bunu okuyor
this text goes into the records, write it in English (found: %s). If it is a name in the design, add it to LANG_ALLOW in settings.sh	bu metin kayıtlara giriyor, İngilizce yaz (bulunan: %s). Tasarımdaki bir isimse settings.sh içindeki LANG_ALLOW satırına ekle
the test was kept: %s	test saklandı: %s
%s -> %s (%s, reject no. %s)	%s -> %s (%s, %s. ret)
WRITE BY HAND: this test case will not be given to the AI again. Write the test as %s, then: %s	WRITE BY HAND: bu test case bir daha AI'a verilmeyecek. Testi elle yaz: %s, sonra: %s
LOCK BROKEN: %s does not exist (%s)	KİLİT BOZUK: %s yok (%s)
LOCK BROKEN: %s has changed since it was locked (%s)	KİLİT BOZUK: %s kilitlendikten sonra değişmiş (%s)
invalid checker '%s'. Use: common, scoreboard <name>, sva <name>, subscriber <name>	geçersiz checker '%s'. Şunlardan biri olmalı: common, scoreboard <ad>, sva <ad>, subscriber <ad>
the evidence note cannot be empty	kanıt notu boş olamaz
a locked file is evidence and must be in English: %s. If a word is a name in the design, add it to LANG_ALLOW in settings.sh	kilitlenen dosya kanıttır, İngilizce olmalı: %s. Kelime tasarımdaki bir isimse settings.sh içindeki LANG_ALLOW satırına ekle
If a word is a name in the design, add it to LANG_ALLOW in settings.sh	Kelime tasarımdaki bir isimse settings.sh içindeki LANG_ALLOW satırına ekle
locked: %s (%s)	kilitlendi: %s (%s)
%s is not in independent_review (%s)	%s independent_review içinde değil (%s)
there is no record of %s in log/accepted.csv	log/accepted.csv içinde %s kaydı yok
'%s' approved or accepted this test and does not count as independent	'%s' bu testi onaylamış ya da kabul etmiş, bağımsız sayılmaz
the test has changed since it was accepted	kabulden sonra test değişmiş
the test case has changed since it was accepted	kabulden sonra test case değişmiş
the working copy is not a baseline: svnversion '%s'. Update to one revision ('svn update -r <N>') and make sure 'svn status' is empty	çalışma kopyası baseline değil: svnversion '%s'. Tek sürüme güncelle ('svn update -r <N>') ve 'svn status' boş olsun
a locked file has changed	kilitli bir dosya değişmiş
the folder %s is empty	%s klasörü boş
Evidence: %s, failed: %s	Kanıt: %s, kalan: %s
the evidence has text that is not in English. Correct the source of these lines and run again before you present it	kanıtta İngilizce olmayan metin var. Sunmadan önce bu satırların kaynağını düzelt ve yeniden koş
%s: %s line(s)	%s: %s satır
No Turkish text, %s file(s) checked	Türkçe metin yok, %s dosya tarandı
Turkish text: %s line(s) in %s of %s file(s)	Türkçe metin: %s satır, %s dosyada (taranan %s)
Note: tr/words.txt is missing, only Turkish letters are searched	Not: tr/words.txt yok, sadece Türkçe harfler aranıyor
no data	veri yok
=== Last %s days (%s)	=== Son %s gün (%s)
Accepted tests          : %s	Kabul edilen test       : %s
Reject rate             : %s	Ret oranı               : %s
Compiled at first try   : %s	İlk seferde derlenen    : %s
Found after the review  : %s	İncelemeden sonra çıkan : %s
Minutes per test        : %s	Test başına dakika      : %s
Reasons for rejection:	Ret sebepleri:
Where to look:	Nereye bakmalı:
Two or more times: %s. For a new rule, in OpenCode: %s	İki ya da daha çok kez: %s. Yeni kural için OpenCode'da: %s
the character encoding is not clear, save it as 'CSV UTF-8' in Excel	karakter kodlaması anlaşılmadı, Excel'de 'CSV UTF-8' olarak kaydet
Note: %s is not UTF-8, it was read as Windows-1254. Check the special characters.	Not: %s UTF-8 değil, Windows-1254 olarak okundu. Türkçe ve özel karakterleri kontrol et.
%s is an Excel file. Save the sheet as "CSV UTF-8" first	%s bir Excel dosyası. Önce sayfayı "CSV UTF-8" olarak kaydet
there is no row with the columns '%s' and '%s' among the first 30. The rows above show the columns	ilk 30 satırda '%s' ve '%s' sütunlarının olduğu bir satır yok. Sütunları yukarıdaki satırlardan görebilirsin
there is no column '%s'	'%s' diye bir sütun yok
ERROR: %s is in the list twice with different texts	HATA: %s listede farklı metinlerle iki kez var
no requirement found: no cell of the column '%s' matches REQ_PATTERN in settings.sh (%s)	requirement bulunamadı: '%s' sütununda settings.sh içindeki REQ_PATTERN'e uyan hücre yok (%s)
%s requirements read, %s other rows (headings, definitions) kept in %s	%s requirement okundu, diğer %s satır (başlıklar, tanımlar) şurada duruyor: %s
not read as a requirement, row %s: ID='%s' text='%s'	requirement olarak okunmadı, satır %s: ID='%s' metin='%s'
... and %s more rows like this	... ve bunun gibi %s satır daha
%s replaces %s (most of the requirements are the same)	%s, %s listesinin yerine geçti (requirement'ların çoğu aynı)
a definition row of the RS that is quoted in a test case has changed. Affected test cases:%s	bir test case'in kullandığı RS tanım satırı değişti. Etkilenen test case'ler:%s
Next: %s	Sıradaki: %s
the RS comes first, the VP is compared with it: %s	önce RS okunmalı, VP onunla karşılaştırılıyor: %s
no requirement of the RS was found in the column '%s'. Compare the IDs above with the names of the files below req/	'%s' sütununda RS'teki hiçbir requirement yok. Yukarıdaki ID'leri req/ altındaki dosya adlarıyla karşılaştır
%s replaces %s (most of the tests are the same)	%s, %s listesinin yerine geçti (testlerin çoğu aynı)
no VP was read yet: %s	henüz VP okunmadı: %s
the comparison did not run to its end	karşılaştırma sonuna kadar gitmedi
RS: %s requirements. VP: %s tests with %s of these requirements	RS: %s requirement. VP: %s test, bu requirement'lardan %s tanesi geçiyor
In the RS but not in the VP: %s:%s	RS'te var, VP'de yok: %s:%s
In the VP but not in the RS: %s:%s	VP'de var, RS'te yok: %s:%s
The requirement text in the VP is not the same as in the RS: %s:%s	VP'deki requirement metni RS ile aynı değil: %s:%s
Cells of the VP that could not be read completely: %s:%s	VP'de tam okunamayan hücre: %s:%s
Tests in the VP without a requirement: %s	VP'de requirement'ı olmayan test: %s
IDs that were completed or corrected while reading, look at them once: %s	Okurken tamamlanan ya da düzeltilen ID, bir kez göz at: %s
All of them with their row: %s	Hepsi satır numarasıyla burada: %s
VIP_DIRS is empty in settings.sh. Write the folders of the VIP there: documents, sources, examples	settings.sh içinde VIP_DIRS boş. VIP klasörlerini oraya yaz: dokümanlar, kaynaklar, örnekler
VIP_DIRS must not contain the RTL: %s	VIP_DIRS içinde RTL olamaz: %s
there is no file below %s	%s altında dosya yok
no text in it (scanned pages, or copying is not allowed): %s	içinden metin çıkmadı (taranmış sayfa ya da kopyalama yasak): %s
no text in the HTML files, a browser loads it with JavaScript. Use the PDF of this document: %s	HTML dosyalarında metin yok, tarayıcı JavaScript ile yüklüyor. Bu dokümanın PDF'ini kullan: %s
[%s/%s] %s: %s pages	[%s/%s] %s: %s sayfa
%s PDF file(s) were not read: pdftotext is missing (package poppler-utils)	%s PDF okunamadı: pdftotext yok (paket adı poppler-utils)
Documents: %s, not readable: %s. Source files: %s, names in them: %s	Doküman: %s, okunamayan: %s. Kaynak dosya: %s, içindeki isim: %s
Try it: %s	Dene: %s
NOT READ, save them as PDF: %s	OKUNMADI, PDF olarak kaydet: %s
VIP folders open for reading: %s	Okumaya açılan VIP klasörleri: %s
WARNING: %s does not exist	UYARI: %s yok
WARNING: VIP_DIRS must not contain the RTL: %s	UYARI: VIP_DIRS içinde RTL olamaz: %s
Note: pdftotext is missing (package poppler-utils). The PDF documents of the VIP cannot be read without it	Not: pdftotext yok (paket adı poppler-utils). O olmadan VIP'nin PDF dokümanları okunamaz
NOTE: %s has changed, so the lock of %s in it is gone. Lock it again, too	NOT: %s değişmiş, içindeki %s kilidi düştü. Onu da yeniden kilitle
unknown class '%s'. One of: %s	bilinmeyen sınıf '%s'. Biri olmalı: %s
there is no group or test '%s' in %s	'%s' diye bir grup ya da test yok, bakılan yer: %s
Stored for %s (%s test(s)): %s, %s	%s için saklandı (%s test): %s, %s
No test in tc/fail or tc/not_compiled	tc/fail ve tc/not_compiled boş
%s failing test(s) in %s group(s)	%s kalan test, %s grup
%s log(s): %s without an error, %s with an error in %s group(s)	%s log: %s tanesi hatasız, %s tanesi hatalı, %s grup
    earlier decision on this error, %s: %s, %s	    bu hataya daha önce verdiğin karar, %s: %s, %s
    earlier decision on the same message at another address, %s: %s, %s	    aynı mesaj başka adreste görülmüştü, karar %s: %s, %s
    earlier decision on the same message in another component or project (%s), %s: %s, %s	    aynı mesaj başka component ya da projede görülmüştü (%s), karar %s: %s, %s
%s: %s test(s), %s run(s)%s	%s: %s test, %s koşu%s
    different places in the message: %s	    mesajdaki farklı yerler: %s
    tests: %s	    testler: %s
    look at this one: %s, %s	    buna bak: %s, %s
When you know the cause: %s	Sebebi bulunca: %s
there is no list of cases for this checker. In OpenCode: %s	bu checker için vaka listesi yok. OpenCode'da: %s
the list goes into the records, write it in English: %s	liste kayda girer, İngilizce yaz: %s
ERROR: the list has no case	HATA: listede vaka yok
ERROR: line %s cannot be read: %s	HATA: satır %s okunamadı: %s
ERROR: line %s: a packet is written as "A5 01 | after 2 us | lasts 0.1 us": %s	HATA: satır %s: paket şöyle yazılır: "A5 01 | after 2 us | lasts 0.1 us": %s
ERROR: line %s: no time with a unit (ns, us, ms, s): %s	HATA: satır %s: birimli süre yok (ns, us, ms, s): %s
ERROR: line %s: an access is written as "read: 0x10 = 0x12", with "| error" for an error response: %s	HATA: satır %s: erişim şöyle yazılır: "read: 0x10 = 0x12", hata cevabı için "| error": %s
ERROR: line %s (%s): the packet starts before the one before it has ended	HATA: satır %s (%s): paket, öncekisi bitmeden başlıyor
ERROR: case "%s": %s is not one of the requirements of the list	HATA: "%s" vakası: %s listenin requirement'larından biri değil
ERROR: case "%s": expect has to be quiet or error	HATA: "%s" vakası: expect ya quiet ya error olmalı
ERROR: case "%s" has no step	HATA: "%s" vakasının adımı yok
ERROR: the cases "%s" and "%s" send the same, but one expects an error and the other does not	HATA: "%s" ve "%s" aynı şeyi gönderiyor ama biri hata bekliyor, öbürü beklemiyor
ERROR: %s has no quiet case: a checker that always reports an error would pass	HATA: %s için quiet vaka yok: hep hata veren bir checker da geçerdi
ERROR: %s has no error case: a checker that never reports an error would pass	HATA: %s için error vaka yok: hiç hata vermeyen bir checker da geçerdi
WARNING: the cases "%s" and "%s" are the same	UYARI: "%s" ve "%s" vakaları aynı
WARNING: limit %s us (%s, "%s"): no quiet case just inside it	UYARI: %s us sınırı (%s, "%s"): hemen içinde kalan quiet vaka yok
WARNING: limit %s us (%s, "%s"): no error case just outside it	UYARI: %s us sınırı (%s, "%s"): hemen dışında kalan error vaka yok
WARNING: case "%s": more than one thing is different from the nearest quiet case (%s). An error does not show which check found it	UYARI: "%s" vakası en yakın quiet vakadan birden çok yerde farklı (%s). Hatayı hangi kontrolün bulduğu anlaşılmaz
WARNING: no case in which a packet stops coming (wait)	UYARI: paketin gelmediği bir vaka yok (wait)
WARNING: %s relies on this checker for %s, but the list has no case for it	UYARI: %s, %s için bu checker'a güveniyor ama listede onun vakası yok
no error   %s  %s	hata YOK   %s  %s
ERROR      %s  %s	HATA       %s  %s
like %s, but: %s	%s gibi, farkı: %s
The list was approved by %s on %s	Listeyi onaylayan: %s, %s
Does the requirement say so for every line: no error there, an error there? [y/n]	Her satır requirement'a uyuyor mu: hata YOK yazanda hata olmamalı, HATA yazanda olmalı? [e/h]
Not approved. To correct it: %s	Onaylanmadı. Düzeltmek için: %s
more than one class is created with the name %s: %s. Give one: --class <class>	%s adıyla birden çok sınıf yaratılıyor: %s. Birini ver: --class <sınıf>
there is no create("%s") in %s. Is the checker connected in the environment? If its name is put together there, give the class: --class <class>	create("%s") şurada yok: %s. Checker env'e bağlı mı? Adı orada birleştirilerek oluşuyorsa sınıfını ver: --class <sınıf>
the class %s was not found below %s	%s sınıfı %s altında bulunamadı
Compiling and running %s cases with %s	%s vaka derlenip koşuluyor, sınıf: %s
The test did not get to its end: %s	Test sonuna gelemedi: %s
Log: %s	Log: %s
ok         %s	tamam      %s
MISSED     %s: the checker reported no error	KAÇIRDI    %s: checker hata vermedi
FALSE ALARM %s: the checker reported an error for a sequence that is right	YANLIŞ ALARM %s: checker doğru diziye hata verdi
NOT PROVEN %s: the error is for another requirement than %s	KANIT DEĞİL %s: gelen hata %s için değil
NO RESULT  %s	SONUÇ YOK  %s
Result: %s of %s cases as expected, %s	Sonuç: %s/%s vaka beklendiği gibi, %s
The checker can be locked: %s	Checker kilitlenebilir: %s
Look at the requirement: either the checker is wrong or the line of the list. A wrong line is corrected in %s, then this script asks for your approval again	Requirement'a bak: ya checker yanlış ya listenin o satırı. Yanlış satırı %s içinde düzelt, script onayını yeniden ister
there is no passed test of this checker. First: %s. If it cannot be tested on its own: %s	bu checker'ın geçmiş bir testi yok. Önce: %s. Tek başına denenemiyorsa: %s
%s has changed since the checker was tested. Test it again: %s	%s, checker denendikten sonra değişmiş. Yeniden dene: %s
the class that was tested is not in %s, see the end of %s	denenen sınıf şu dosyalarda değil: %s, bak: %s dosyasının sonu
only for a scoreboard or a subscriber: %s	yalnız scoreboard ya da subscriber için: %s
  '%s' is not locked yet. When it is written, test it on its own: %s, then %s	  '%s' henüz kilitli değil. Yazınca tek başına dene: önce OpenCode'da %s, sonra %s
Stored for %s: %s	%s için saklandı: %s
    checkers stored for %s: %s	    %s için saklanan checker'lar: %s
there is no version '%s'. The names: %s	'%s' diye bir versiyon yok. İsimler: %s
LIBRARY is empty in settings.sh. Write a folder there that all your projects can reach	settings.sh içinde LIBRARY boş. Bütün projelerinin erişebildiği bir klasör yaz
%s cannot be written	%s yazılamıyor
the library is locked by another run: %s	kütüphaneyi şu an başka bir çalışma kullanıyor: %s
The library is empty: %s. accept.sh fills it; for a finished project: %s	Kütüphane boş: %s. accept.sh doldurur; bitmiş bir proje için: %s
%s: %s requirement text(s), %s with an accepted test	%s: %s requirement metni, %s tanesinin kabul edilmiş testi var
there is no interface '%s' in the library. The names: %s	kütüphanede '%s' arayüzü yok. Olanlar: %s
there is no interface '%s' in this project. The names: %s	bu projede '%s' arayüzü yok. Olanlar: %s
there is no version '%s'	'%s' versiyonu yok
%s is now %s	%s artık %s
Compared with the library: %s requirement(s)	Kütüphaneyle karşılaştırıldı: %s requirement
  %s: %s, this interface was not seen before (same: %s, other values: %s, similar: %s, new: %s)	  %s: %s, bu arayüz daha önce görülmedi (aynı: %s, değeri farklı: %s, benzer: %s, yeni: %s)
  %s: %s, this is version %s (seen in %s). Same: %s, other values: %s, similar: %s, new: %s	  %s: %s, bu %s versiyonu (%s içinde görüldü). Aynı: %s, değeri farklı: %s, benzer: %s, yeni: %s
  %s: %s, closest version %s (seen in %s). Same: %s, other values: %s, similar: %s, new: %s	  %s: %s, en yakın versiyon %s (%s içinde görüldü). Aynı: %s, değeri farklı: %s, benzer: %s, yeni: %s
NEW, not like any requirement seen before: %s	YENİ, daha önce görülenlerin hiçbirine benzemiyor: %s
Stored in the library: %s as %s (seen in %s project(s), accepted tests in %s place(s))	Kütüphaneye eklendi: %s, kaydı %s (%s projede görüldü, %s yerde kabul edilmiş testi var)
Taken out of the library: %s	Kütüphaneden çıkarıldı: %s
Remembered: %s requirement(s), %s accepted test(s), VP text or old test for %s more	Hafızaya alındı: %s requirement, %s kabul edilmiş test, %s tanesi için VP metni ya da eski test
%s: the test cases come from the library (%s), without the model	%s: test case'ler kütüphaneden geldi (%s), modele sorulmadı
%s: %s	%s: %s
  %s: the test of the library does not fit into this project, the model writes it	  %s: kütüphanedeki test bu projeye uymadı, testi model yazacak
  %s: NEW, nothing like this requirement was seen before. Read this test more closely	  %s: YENİ, buna benzer bir requirement daha önce görülmedi. Bu testi daha dikkatli oku
NEW: nothing like this requirement was seen before (library). Read the test case more closely than the others	YENİ: buna benzer bir requirement daha önce görülmedi (kütüphane). Bu test case'i diğerlerinden daha dikkatli oku
value(s) of the library template that are not in this requirement: %s. Do they belong here?	kütüphanedeki şablondan kalan ama bu requirement'ta olmayan değer: %s. Buraya ait mi?
KNOWN FROM EARLIER PROJECTS	ÖNCEKİ PROJELERDEN BİLİNEN
WARNING: %s was not stored in the library. Try it again: %s	UYARI: %s kütüphaneye eklenemedi. Yeniden dene: %s
%s is missing. Copy opencode.example.json to it and write the address of the model server inside the company	%s yok. opencode.example.json dosyasını bu adla kopyala ve içerideki model sunucusunun adresini yaz
models on the internet are not closed in %s. Add the "policies" lines of opencode.example.json	%s içinde internetteki modeller kapalı değil. opencode.example.json'daki "policies" satırlarını ekle
sharing of sessions is not closed in %s. Add this line: "share": "disabled"	%s içinde oturum paylaşımı kapalı değil. Şu satırı ekle: "share": "disabled"
no model is allowed in %s, see the "policies" lines of opencode.example.json	%s içinde hiçbir modele izin yok, opencode.example.json'daki "policies" satırlarına bak
the provider '%s' is allowed in %s but has no baseURL there, so it is a model on the internet	'%s' sağlayıcısına %s içinde izin var ama baseURL yok, yani internetteki bir model
the address of the model, '%s', is not a private one. If it is the server inside the company write it into MODEL_HOST in settings.sh	modelin adresi '%s' iç ağ adresi değil. İçerideki sunucuysa settings.sh içinde MODEL_HOST'a yaz
new: %s, changed: %s, no longer in the list: %s	yeni: %s, değişen: %s, listeden çıkan: %s
%s changed. Affected test cases:%s	%s değişti. Etkilenen test case'ler:%s
%s is no longer in the list. Affected test cases:%s	%s artık listede yok. Etkilenen test case'ler:%s
To rework the affected ones: %s	Etkilenenleri yeniden işlemek için: %s
NOTE: %s line(s) of the requirement texts are not in English. They are copied as they are into test cases and review packets.	NOT: requirement metinlerinin %s satırı İngilizce değil. Test case'lere ve inceleme paketlerine olduğu gibi kopyalanır.
invalid Req ID: '%s'	geçersiz Req ID: '%s'
%s does not exist. First run: %s	%s yok. Önce çalıştır: %s
%s: req_text written from the list	%s: req_text listeden yazıldı
there is no test '%s' in the VP, see %s	VP'de '%s' diye bir test yok, bak: %s
%s: no valid answer for%s, it will be asked again next time (%s)	%s: şunlar için geçerli cevap yok:%s. Bir dahaki sefere yeniden sorulacak (%s)
The list: %s	Liste: %s
the folder req/ is empty. First run: %s	req/ klasörü boş. Önce çalıştır: %s
limit reached (%s), run it again for the rest	sınıra gelindi (%s), kalanı için yeniden çalıştır
%s: no valid answer, it will be tried again next time (%s)	%s: geçerli cevap yok, bir dahaki sefere yeniden denenecek (%s)
%s: %s problem(s)	%s: %s sorun
%s: the request could not be built	%s: istek hazırlanamadı
%s: a protected file changed during the AI call, stopped: %s	%s: AI çalışırken korunan bir dosya değişti, durduruldu: %s
%s: no draft (rc=%s), see %s	%s: taslak çıkmadı (rc=%s), bak: %s
Requirements: %s, with all test cases done: %s, without a test case: %s	Requirement: %s, bütün test case'leri biten: %s, test case'i olmayan: %s
Without a test case:%s	Test case'i olmayan:%s
Requirement that is not in the list: %s (%s)	Listede olmayan requirement: %s (%s)
Test without a test case: %s	Test case'i olmayan test: %s
Matrix: %s	Matris: %s
Not verified by a test (NO_TEST in settings.sh): %s	Testle doğrulanmayan (settings.sh, NO_TEST): %s
Not verified by a test (NO_TEST in settings.sh), not looked for in the VP: %s	Testle doğrulanmayan (settings.sh, NO_TEST), VP'de aranmadı: %s
Requirements that are not in the VP: %s. Rows to add to the VP: %s (%s)	VP'de olmayan requirement: %s. VP'ye eklenecek satır: %s (%s)
the file name must start with tc_ and have only small letters, digits and _	dosya adı tc_ ile başlamalı; sadece küçük harf, rakam ve _ olabilir
the same name is in more than one tc folder	aynı ad birden fazla tc klasöründe var
there is a tab in the file, YAML uses spaces	dosyada sekme (tab) var, YAML boşluk ister
field '%s' is there %s times, it must be there once	'%s' alanı %s kez var, bir kez olmalı
unknown field: %s	bilinmeyen alan: %s
field '%s' is empty	'%s' alanı boş
there is no valid Req ID in the req field (REQ_PATTERN: %s)	req alanında geçerli bir Req ID yok (REQ_PATTERN: %s)
%s is not in the requirement list	%s requirement listesinde yok
req_text is not the same as the text of %s in the list. To write the text of the list: %s	req_text, listedeki %s metniyle aynı değil. Listedeki metni yazmak için: %s
the text of '%s' in req_text is no longer in the RS	req_text içindeki '%s' metni artık RS'te yok
'%s' is named but its text is not in req_text. To write it: %s	'%s' geçiyor ama metni req_text içinde yok. Yazmak için: %s
there is no '%s'	'%s' diye bir satır yok
field 'vp_test' is empty: under which test of the VP does it belong	'vp_test' alanı boş: VP'deki hangi testin altına giriyor
the VP has no test '%s'. Use a name from vp/tests.tsv, or 'NEW <name>'	VP'de '%s' diye bir test yok. vp/tests.tsv içinden bir ad ya da 'NEW <ad>' yaz
the test is new in the VP, it goes into vp/update.csv (tools/trace.sh)	bu test VP'de yeni, vp/update.csv listesine girer (tools/trace.sh)
the VP does not list%s under '%s', it goes into vp/update.csv (tools/trace.sh)	VP%s requirement'ını '%s' altında göstermiyor, vp/update.csv listesine girer (tools/trace.sh)
checker '%s' has no name, e.g. 'scoreboard timer_sb'	'%s' checker'ının adı yok, ör. 'scoreboard timer_sb'
invalid checker '%s'. Use: in_test, scoreboard <name>, sva <name>, subscriber <name>	geçersiz checker '%s'. Şunlardan biri olmalı: in_test, scoreboard <ad>, sva <ad>, subscriber <ad>
there is no example test %s	örnek test yok: %s
field 'example' is empty, the model will write without an example	'example' alanı boş, model örneksiz yazacak
the expected result is vague: write a value, signal or time that can be measured	beklenen sonuç belirsiz: ölçülebilen bir değer, sinyal ya da süre yaz
field '%s' is not in English, line %s	'%s' alanı İngilizce değil, satır %s
a comment is not in English, line %s	bir yorum İngilizce değil, satır %s
the approval fields are filled in a draft. A person approves (./approve.sh)	taslakta onay alanları dolu. Onayı insan verir (./approve.sh)
%s file(s): %s error(s), %s warning(s)	%s dosya: %s hata, %s uyarı
%s is not in any tc folder	%s hiçbir tc klasöründe yok
%s is in more than one tc folder, delete the extra one	%s birden fazla tc klasöründe var, fazlasını sil
the common layer has the IDs already: %s	ortak katmanda ID'ler zaten var: %s
there is no UVM message inside a class in %s. An assertion in a module uses dv_counter::sva_fail, see tb/dv_common/dv_counter.svh	%s içinde, class içinde duran bir UVM mesajı yok. Modüldeki assertion dv_counter::sva_fail kullanır, bkz. tb/dv_common/dv_counter.svh
there is no list for this file. In OpenCode: %s	bu dosya için liste yok. OpenCode'da: %s
%s was made for another state of the file. Delete it and make it again: %s	%s, dosyanın eski hali için yapılmış. Sil ve yeniden yap: %s
no message in %s has a requirement ID	%s içinde Req ID verilmiş mesaj yok
ERROR: there is no message in line %s of %s	HATA: %s. satırda mesaj yok (%s)
ERROR: line %s: '%s' is not a requirement ID	HATA: satır %s: '%s' bir Req ID değil
ERROR: line %s: %s does not exist	HATA: satır %s: %s yok
    %s passed	    %s geçti mesajı
    %s warning, gets the ID but is not counted	    %s warning, ID'yi alır ama sayılmaz
    %s error, without a condition around it	    %s hata, çevresinde koşul yok
    %s error if %s	    %s hata verir, eğer %s
counted only when it fails. By hand, where the code goes on if it passes: %s	sadece kaldığında sayılır. Geçtiğinde kodun devam ettiği yere elle ekle: %s
Errors that stay without a requirement, lines: %s	Req ID'siz kalan hata mesajları, satır: %s
Not decided yet (? in the list), lines: %s	Karar verilmemiş (listede ?), satır: %s
Does each check belong to the requirement above it? [y/n]	Her kontrol, üstünde yazan requirement'a mı ait? [e/h]
Nothing was changed. To correct it: %s	Hiçbir şey değişmedi. Düzeltmek için: %s
%s could not be changed	%s değiştirilemedi
%s: %s message(s) name their requirement now. The file before it: %s	%s: %s mesajda artık Req ID var. Dosyanın önceki hali: %s
Compile it: %s. To see the changes: %s	Derle: %s. Değişiklikleri görmek için: %s
It was locked, lock it again after a look at the changes: %s	Bu dosya kilitliydi, değişikliklere baktıktan sonra yeniden kilitle: %s
One line is missing in report_phase of your own base test, then the numbers of each requirement are at the end of every log: %s	Kendi base test'inin report_phase'ine tek satır ekle, her requirement'ın sayıları her log'un sonunda çıksın: %s
%s: no log checks it	%s: bunu kontrol eden log yok
not the subject of this test case	bu test case'in konusu değil
  %s  %s:%s  %s check(s) by %s, %s failed, log: %s	  %s  %s:%s  %s kontrol, yapan %s, kalan %s, log: %s
%s log(s) of tests, %s requirement(s) were checked in them	%s test log'u, içlerinde %s requirement kontrol edilmiş
Requirements that no log checks: %s: %s	Hiçbir log'da kontrol edilmeyen requirement: %s: %s
Logs that do not name any requirement: %s, for example:%s. To put the IDs into the messages of a checker, in OpenCode: %s	İçinde hiç Req ID geçmeyen log: %s, örnek:%s. Checker'ın mesajlarına ID eklemek için OpenCode'da: %s
Failed check of %s: %s	%s için kalan kontrol: %s
a person decides this, not a model. Run it in your own terminal	buna model değil insan karar verir. Kendi terminalinde çalıştır
  its tasks are not in this project yet. In OpenCode: %s	  gereken task'lar bu projede henüz yok. OpenCode'da: %s
%s is there already	%s zaten var
%s: used in %s accepted test(s), %s rejected	%s: kabul edilen %s testte kullanıldı, %s test reddedildi
A test needs tasks for it that are not in prompt/tasks.svh yet: %s. In OpenCode: %s	Testin bunun için ihtiyaç duyduğu task'lar prompt/tasks.svh içinde henüz yok: %s. OpenCode'da: %s
Change it, then: %s	Düzelt, sonra: %s
Does your team do it this way? The AI will use it from now on. [y/n]	Siz bunu böyle mi yapıyorsunuz? AI bundan sonra bunu kullanacak. [e/h]
ERROR: 'name: %s' is not the name of the file	HATA: 'name: %s' dosyanın adıyla aynı değil
ERROR: 'use when' and 'words' together are longer than 1000 characters	HATA: 'use when' ile 'words' birlikte 1000 karakterden uzun
ERROR: 'use when' has to describe the situation in one sentence	HATA: 'use when' hangi durumda gerektiğini bir cümleyle anlatmalı
ERROR: 'words' is empty: other words for the same situation, with commas	HATA: 'words' boş: aynı durumu anlatan başka kelimeler, virgülle
ERROR: a test only calls tasks. Put this into a task of the base test, with an upper limit for the wait: %s	HATA: test sadece task çağırır. Bunu base test'te bir task'a koy, beklemenin üst sınırı olsun: %s
ERROR: the code has a character that is not ASCII	HATA: kodda ASCII olmayan bir karakter var
ERROR: the name has only small letters, digits and "-", at most 40: %s	HATA: adda sadece küçük harf, rakam ve "-" olur, en fazla 40 karakter: %s
ERROR: the section '%s' is missing	HATA: '%s' bölümü yok
ERROR: this is forbidden in a generated test, put it into a task of the base test: %s	HATA: bu, üretilen testte yasak. Base test'te bir task'a koy: %s
ERROR: write it in English, line %s	HATA: İngilizce yaz, satır %s
It replaces the one that is there. The difference:	Var olanın yerine geçecek. Farkı:
Not stored, correct these first: %s	Kaydedilmedi, önce bunları düzelt: %s
Not stored. To correct it: %s	Kaydedilmedi. Düzeltmek için: %s
Note: the library cannot be reached: %s. The AI works with the copies in .opencode/skills	Not: kütüphaneye ulaşılamıyor: %s. AI, .opencode/skills içindeki kopyalarla çalışıyor
Note: the library has another technique with this name, not taken over: %s	Not: kütüphanede aynı adda başka bir teknik var, bu alınmadı: %s
Note: there is no technique with this name, taken out of %s: %s	Not: bu adda teknik yok, %s içinden çıkarıldı: %s
Stored: %s. Every OpenCode session that is started from now on knows it	Kaydedildi: %s. Bundan sonra açılan her OpenCode oturumu bunu biliyor
TECHNIQUE	TEKNİK
The AI does not use %s any more. It was kept: %s	AI artık %s tekniğini kullanmıyor. Kartı saklandı: %s
The AI has written down %s technique(s), they wait for your approval: %s	AI'ın yazdığı %s teknik onayını bekliyor: %s
The AI knows no technique yet. In OpenCode: %s	AI'ın bildiği teknik yok. OpenCode'da: %s
Use when: %s	Ne zaman: %s
WARNING: %s characters. Keep it short, the model reads all of it	UYARI: %s karakter. Kısa tut, model hepsini okuyor
WARNING: 'use when' and 'words' have %s characters together. The AI reads them in every session: one sentence and a few words are enough	UYARI: 'use when' ile 'words' birlikte %s karakter. AI bunu her oturumda okuyor: bir cümle ve birkaç kelime yeter
WARNING: Req IDs of one project do not belong into a technique: %s	UYARI: tek projenin Req ID'si tekniğe yazılmaz: %s
WARNING: names in the code that are not in the files named as source. New, or made up? %s	UYARI: kodda, kaynak gösterilen dosyalarda geçmeyen adlar var. Yeni mi, uydurma mı? %s
WARNING: no source is named (// source: file:line). Was this seen in a file, or only described?	UYARI: kaynak yazılmamış (// source: dosya:satır). Dosyada mı görüldü, yoksa sadece anlatıldı mı?
WARNING: there is no code. A technique without an example is hard to follow	UYARI: kod yok. Örneği olmayan tekniği uygulamak zor
WARNING: this is close to a technique that is there already: %s. If it is the same, change that one: %s	UYARI: var olan bir tekniğe çok benziyor: %s. Aynısıysa onu düzelt: %s
WARNING: this source does not exist here: %s	UYARI: kaynak gösterilen dosya burada yok: %s
Waits for your approval: %s	Onayını bekliyor: %s
Words: %s	Kelimeler: %s
You wrote or corrected this test by hand. If there is a technique in it that the AI should know: %s	Bu testi elle yazdın ya da düzelttin. İçinde AI'ın bilmesi gereken bir teknik varsa: %s
there is no technique '%s'. The names: %s	'%s' adında teknik yok. Var olanlar: %s
there is nothing to approve: %s does not exist. The AI writes it with %s	onaylanacak bir şey yok: %s bulunamadı. AI bunu şununla yazar: %s
there is no .sv or .svh file below %s	%s altında .sv ya da .svh dosyası yok
the folder %s does not exist or is not visible from this machine	%s klasörü yok ya da bu makineden görünmüyor
there is no SystemVerilog file below %s	%s altında SystemVerilog dosyası yok
no class definition below %s. The files may be fully encrypted or a compiled library	%s altında class tanımı bulunamadı. Dosyalar tamamen şifreli ya da derlenmiş kütüphane olabilir
give either files or class names, not both:%s	dosya ve sınıf adını aynı anda verme:%s
no class that is defined below %s is used in %s. If the transaction type is defined in another file, add that file	%s altında tanımlı hiçbir sınıf şurada geçmiyor: %s. Transaction tipi başka dosyada tanımlıysa onu da ekle
RTL folders closed to the agents: %s	Agent'lara kapatılan RTL klasörleri: %s
All tools are there	Araçlar tamam
MISSING TOOLS:%s	EKSİK ARAÇ:%s
MISSING: find does not know -printf (GNU find is needed)	EKSİK: find -printf desteklemiyor (GNU find gerekir)
Note: tmux is missing. Install it for the nightly run, or use 'nohup ./nightly.sh &'	Not: tmux yok. Gece koşusu için kur ya da 'nohup ./nightly.sh &' kullan
WARNING: %s. The permission files are in V2 format, V1 ignores them	UYARI: %s. İzin dosyaları V2 biçiminde, V1 onları yok sayar
OpenCode: %s	OpenCode: %s
Note: opencode is not on this machine or does not start	Not: opencode bu makinede yok ya da açılmıyor
the target cannot be the package itself	hedef, paketin kendisi olamaz
already there, put next to it: %s	zaten vardı, yanına konan dosya: %s
%s files installed: %s	%s dosya kuruldu: %s
Next: cd %s, then run: %s. It asks for the settings	Sıradaki: cd %s, sonra çalıştır: %s. Ayarları sana sorar
%s files updated	%s dosya güncellendi
The permissions of the agents were out of date (RTL_DIRS, VIP_DIRS or a link to the RTL). They are corrected	Agent izinleri eskiydi (RTL_DIRS, VIP_DIRS ya da RTL'e giden bir link). Düzeltildi
closed as well, because they lead there:%s	oraya giden şu linkler de kapatıldı:%s
As they are, that copy would be compiled and not this one. Shall they lead to this one? [Enter: yes, n: no]	Böyle kalırsa bu klasör değil o kopya derlenir. Bu klasörü göstersinler mi? [Enter: evet, h: hayır]
Commands that are not known in this terminal: %s	Bu terminalde bulunmayan komutlar: %s
Variables that the Makefile uses and that are not set in this terminal: %s	Makefile'ın kullandığı ama bu terminalde tanımlı olmayan değişkenler: %s
Start this in the terminal in which your tests run, after the command that fetches the project	Bunu testlerinin çalıştığı terminalde başlat, projeyi çeken komuttan sonra
The variables of this terminal are kept in .dv_env, so it compiles in another terminal and in OpenChamber, too	Bu terminalin değişkenleri .dv_env dosyasında saklandı, artık başka terminalde ve OpenChamber'da da derlenir
new setting in settings.sh: %s	settings.sh'e yeni ayar eklendi: %s
STOPPED: only %s MB are free on the disk (settings.sh: MIN_FREE_MB)	DURDU: diskte sadece %s MB boş yer var (settings.sh: MIN_FREE_MB)
With %s it runs without the window	%s ile penceresiz koşuyor
Files are missing, for example those of a VIP. In which folder are they (several: with a space between them)? The paths are looked for there. Enter: go on without	Bazı dosyalar eksik, örneğin VIP'lerinki. Hangi klasördeler? Yolunu yaz, gerisini ben ararım. Birden fazlaysa aralarına boşluk koy. Atlamak için Enter
Variables that lead to another copy of the project:	Projenin başka bir kopyasını gösteren değişkenler:
These files set variables that are missing (%s in all):	Şu dosyalar eksik değişkenleri tanımlıyor (toplam %s eksik var):
variables	değişken
Which one belongs to this project? Type its number, or 0 for none of them. A copy of it is used	Hangisi bu projeye ait? Numarasını yaz, hiçbiri değilse 0. Dosyanın bir kopyası kullanılır
WARNING: Questa (vsim) is not known in this terminal. Your tests run only in a terminal that knows it	UYARI: bu terminal Questa'yı (vsim) tanımıyor. Testlerin sadece onu tanıyan terminalde koşar
Targets of the Makefile:	Makefile'daki hedefler:
only compiles	sadece derler
runs without a window	penceresiz koşar
opens the window of the simulator, the scripts cannot use it	simülatörün penceresini açar, script'ler kullanamaz
None of the targets runs a test without the window. Look at the lines with vsim in the Makefile: is there a variable for its options? Then -c belongs there, for example make %s VSIM_OPTS=-c	Hedeflerin hiçbiri testi penceresiz koşmuyor. Makefile'da vsim geçen satırlara bak: seçenekleri için bir değişken var mı? Varsa -c oraya yazılır, örnek: make %s VSIM_OPTS=-c
The command opens the window of the simulator. The scripts need one that runs without it	Komut simülatörün penceresini açıyor. Script'lere penceresiz çalışan bir komut lazım
the automation is not in %s. Put DV_DIR=<its folder> in front of the command	otomasyon %s içinde yok. Komutun önüne DV_DIR=<klasörü> yaz
damaged on the way:%s. Nothing was changed. Download the file again, do not copy its text	yolda bozulmuş:%s. Hiçbir şey değiştirilmedi. Dosyayı yeniden indir, içini kopyala-yapıştır yapma
Looking for the missing paths...	Eksik yollar aranıyor...
%s: several places fit. What the Makefile expects in it:	%s: birden fazla yer uyuyor. Makefile bu klasörün içinde şunları arıyor:
The places:	Uyan yerler:
Which one? Type its number, another path, or 0 if none of them is right	Hangisi? Numarasını ya da başka bir yol yaz. Hiçbiri değilse 0
Not found there (not every one of them has to be needed):	Orada bulunamayanlar (hepsi gerekli olmayabilir):
Projects on this machine:	Bu makinedeki projeler:
Which one? Type its number, or the path of another project: its top folder, with the design and the tests in it	Hangisi? Numarasını yaz. Başka bir projeyse yolunu yaz: en üst klasör, tasarım da testler de içinde olmalı
Path of your project: its top folder, with the design and the tests in it	Projenin yolunu yaz: en üst klasör, tasarım da testler de içinde olmalı
%s is this package and not your project	%s bu paketin kendisi, senin projen değil
n no	h hayır hayir n no
1/4 Model server	1/4 Model sunucusu
2/4 Folders of the design and the testbench	2/4 Tasarım ve testbench klasörleri
3/4 Commands for compile and simulation	3/4 Derleme ve simülasyon komutları
4/4 Trial: model, permissions, compile	4/4 Prova: model, izinler, derleme
The model servers in the settings of OpenCode on this machine:	Bu makinedeki OpenCode ayarlarında bulunan model sunucuları:
Which one? Type its number, or 0 to type another one	Hangisi? Numarasını yaz. Başka bir sunucu yazacaksan 0
Which one? Type its number	Hangisi? Numarasını yaz
Address of the model server, e.g. http://10.1.2.3:8000/v1	Model sunucusunun adresi, örnek: http://10.1.2.3:8000/v1
Key of the server (apiKey). Enter if it has none	Sunucunun anahtarı (apiKey). Yoksa Enter'a bas
The server answers. Its models:	Sunucu cevap verdi. İçindeki modeller:
Name of the model on the server (modelID)	Modelin sunucudaki adı (modelID)
The old opencode.json is kept: %s	Eski opencode.json saklandı: %s
opencode.json has to be written again: %s	opencode.json yeniden yazılacak: %s
opencode.json is filled in: %s. Keep it? [Enter: yes, n: no]	opencode.json dolu: %s. Böyle kalsın mı? [Enter: evet, h: hayır]
WARNING: 'opencode --version' gives no answer in this terminal	UYARI: bu terminalde 'opencode --version' cevap vermiyor
The address %s does not look like one of an internal network. Is this server inside your company? [Enter: yes, n: no]	%s adresi iç ağ adresine benzemiyor. Bu sunucu şirketin içinde mi? [Enter: evet, h: hayır]
Asking the model for one word...	Modele tek kelime soruluyor...
The model answers	Model cevap veriyor
It does not work: %s	Olmadı: %s
Enter other values? [Enter: yes, n: go on without the model]	Başka değer girmek ister misin? [Enter: evet, h: modelsiz devam et]
Design, the AI will not be able to read it:	Tasarım, AI bunları okuyamayacak:
Testbench and tests, the AI will read it:	Testbench ve testler, AI bunları okuyacak:
looks like design, is it?	tasarıma benziyor, öyle mi?
files	dosya
Is this right? Enter: yes. If not: type the numbers of ALL design folders, e.g. 1 3	Doğru mu? Doğruysa Enter. Değilse BÜTÜN tasarım klasörlerinin numarasını yaz, örnek: 1 3
no folder of the design is known, so nothing would be closed to the AI. Start again and type the numbers of the design folders	hiç tasarım klasörü seçilmedi, AI'a kapatılacak bir şey yok. Yeniden başlat, tasarım klasörlerinin numarasını yaz
files of the design are directly in %s, not in a folder of their own, so they cannot be closed to the AI. Start setup.sh one folder higher	tasarım dosyaları kendi klasöründe değil, doğrudan %s içinde. Bu yüzden AI'a kapatılamaz. setup.sh'i bir üst klasörde başlat
there is no Verilog, SystemVerilog or VHDL file below %s. This has to be the top folder of the project, with the design and the tests in it	%s altında hiç Verilog, SystemVerilog ya da VHDL dosyası yok. Burası projenin en üst klasörü olmalı, tasarım da testler de içinde olmalı
WARNING: a folder or file with a space in its name cannot be used: %s	UYARI: adında boşluk olan klasör ya da dosya kullanılamaz: %s
There is a Makefile in these folders:	Şu klasörlerde Makefile var:
In which one do you start a test? Type its number	Testi hangisinde başlatıyorsun? Numarasını yaz
There is no Makefile here. In which folder do you start a test?	Makefile bulunamadı. Testi hangi klasörde başlatıyorsun?
Command that compiles, as you type it in %s	Derleme komutu, %s içindeyken yazdığın gibi
Command that runs one test. @TEST@ stands for the name of the test, @SEED@ for the seed	Tek test koşturan komut. Test adının yerine @TEST@, seed'in yerine @SEED@ yaz
A command cannot have a single quote in it, take double quotes instead	Komutta tek tırnak olamaz, yerine çift tırnak kullan
WARNING: without @TEST@ every run would start the same test	UYARI: @TEST@ olmazsa her koşu aynı testi başlatır
Note: no -sv_seed was found in the Makefiles. If the seed does not reach vsim, all runs of a test are the same. /find-settings looks at it more closely	Not: Makefile'larda -sv_seed bulunamadı. Seed vsim'e ulaşmazsa bir testin bütün koşuları aynı olur. /find-settings buna daha yakından bakar
It compiles your project once and takes as long as that takes. Start? [Enter: yes, n: no]	Projeni bir kez derler, normal derleme kadar sürer. Başlasın mı? [Enter: evet, h: hayır]
Done. Next: open this folder as a project in OpenCode or OpenChamber and type %s. It finds the remaining values. Then here: %s	Tamam. Sırada: bu klasörü OpenCode ya da OpenChamber'da proje olarak aç, %s yaz. Kalan değerleri o bulur. Sonra burada: %s
To repeat the trial: %s. To answer the questions again: %s	Provayı tekrarlamak için: %s. Soruları yeniden cevaplamak için: %s
stopped, nothing more was changed	durduruldu, başka bir şey değişmedi
The automation is already installed in %s. Go on there? [Enter: yes, n: no]	Otomasyon zaten şurada kurulu: %s. Orada devam edeyim mi? [Enter: evet, h: hayır]
settings.sh of the project could not be read, a quote is missing in it. It is settings.sh.broken now, a new one comes in its place	projedeki settings.sh okunamıyor, içinde bir tırnak eksik. Adı settings.sh.broken oldu, yerine yenisi geliyor
settings.sh cannot be read, a quote is missing in it (the line is above). To answer the questions again: %s	settings.sh okunamıyor, içinde bir tırnak eksik (satırı yukarıda). Soruları yeniden cevaplamak için: %s
there is no %s yet. In OpenCode: %s	%s henüz yok. OpenCode'da: %s
  now: %s	  şimdi: %s
  new: %s	  yeni:  %s
Take it over? [Enter: yes, n: no]	Yazayım mı? [Enter: evet, h: hayır]
%s value(s) taken over	%s değer yazıldı
DV_END_OF_FILE
if [ -n "$bad" ]; then for f in $list; do rm -f "$D/$f.part"; done; printf 'HATA: yolda bozulmuş:%s. Hiçbir şey değiştirilmedi. Dosyayı yeniden indir, içini kopyala-yapıştır yapma\n' "$bad" >&2; exit 1; fi
for f in $list; do mv "$D/$f.part" "$D/$f"; done
printf '%s dosya güncellendi\n' "$n"; exec bash "$D/tools/setup.sh" "$@"
