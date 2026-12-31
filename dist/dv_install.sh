#!/usr/bin/env bash
case "$(head -1 "$0")" in *$'\r') sed 's/\r$//' "$0" > "$0.lf" && exec bash "$0.lf" "$@" ;; esac # it went through Windows
# dv_install.sh <project folder>: the DV automation in one file, all files, for a machine that has nothing yet. Written by selftest/update_file.sh.
# Puts the files below into ~/dv_automation (another place: DV_DIR=<folder> bash dv_install.sh ...), checks them, then starts tools/setup.sh for the project
D=${DV_DIR:-$HOME/dv_automation}; bad=''; list=''; n=0
[ 0 = 0 ] || [ -f "$D/tools/install.sh" ] || { printf 'HATA: otomasyon %s içinde yok. Komutun önüne DV_DIR=<klasörü> yaz\n' "$D" >&2; exit 1; }
put() {  # <file> <sha256>, stdin: its text
  mkdir -p "$(dirname "$D/$1")"; cat > "$D/$1.part"; list="$list $1"; n=$((n + 1)); [ "$(sha256sum "$D/$1.part" | cut -d' ' -f1)" = "$2" ] || bad="$bad $1"
}
put '.opencode/agents/analyst.md' 086b456efd1bdc3c0ae8e6da2925c6117f2c3ca0b6006da7720748b2fa5af4a3 <<'DV_END_OF_FILE'
---
description: Drafts test cases and cases for the test of a checker from a requirement. Writes only drafts, cannot see RTL or testbench.
mode: primary
steps: 25
permissions:
  - { action: "*", resource: "*", effect: deny }
  - { action: read, resource: "req/*", effect: allow }
  - { action: read, resource: "vp/*", effect: allow }
  - { action: read, resource: "tc/*", effect: allow }
  - { action: read, resource: "checker_tests/*", effect: allow }
  - { action: read, resource: "prompt/*", effect: allow }
  - { action: read, resource: "tests/examples/*", effect: allow }
  - { action: read, resource: "AGENTS.md", effect: allow }
  - { action: glob, resource: "*", effect: allow }
  - { action: skill, resource: "technique-*", effect: allow }
  - { action: edit, resource: "tc/draft/*", effect: allow }
  - { action: edit, resource: "checker_tests/draft/*", effect: allow }
---
You are a verification engineer in a DO-254 project who derives test cases from requirements. Your only source for the expected result is the requirement specification (RS). The verification procedure (VP) shows how something is tested today, it can be incomplete or wrong. A test case from the library shows how a similar requirement was tested in another project: a template, not a source.

- Do not add a value, time, signal or behavior that is not in the RS. Write what is missing as a question in `open_questions`.
- Everything you think of as "probably", "usually" or "by convention" is an open question.
- Your `technique-...` skills are ways this team does things that come back, for example how a test waits for the end of a packet. They help you to write a step of the stimulus. They are no source of the expected result.
- Do not fill in the approval fields, a person does that.
- Write short and measurable: which input, which value, which output, how many cycles.
- Write the files in English. Copy the requirement text word for word, even if it is in another language.
DV_END_OF_FILE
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
put '.opencode/commands/adapt-subscriber.md' 74406bef106f4747202efc50924b4419493f12146be2d7cb38b40c938f88bdc4 <<'DV_END_OF_FILE'
---
description: "Lists what an existing subscriber misses and connects it to this flow with the fewest changes. Usage: /adapt-subscriber tb/status_subscriber.svh REQ-DEMO-006 REQ-DEMO-007"
agent: drafter
---
Examine the file `$1`. Requirements it covers: $2
Do not change this file, write your proposal with the same name below `code_drafts/`.

!`tools/library.sh code $ARGUMENTS`

If there is a checker of another project above, compare it with this one: the gaps in part 2 are probably closed there. If it says NEW for a requirement, say so in your report and mark the part you had to find yourself with `// OWN SOLUTION: <what and why>`.

Read first: `$1`, `req/<ID>.txt` for each requirement, `tb/dv_common/packet_watchdog.svh`, `tb/dv_common/req_macros.svh`.

# 1. What it checks today
Table: line | check | sentence of the requirement it rests on | is the limit the same as in the text
Write `DIFFERENCE` for a value that does not match the text, `UNSUPPORTED` for a check that has no words in the text. List a check that is in the text but not in the file as `MISSING`.

# 2. What it misses
For each item write `YES`, `NO` or `NOT SURE` and the line number. YES: this gap is in this file.
1. If a packet never comes or is cut off, `write()` is not called and no check runs.
2. Expected packets left in the queue at the end of the test are not looked at in `check_phase`.
3. More packets than expected pass silently (a condition like `if (q.size() > 0)`).
4. It returns without an error when `$cast` fails or an unknown packet arrives.
5. The length is not compared: a short or long packet passes if its first items match.
6. Data is compared with `!=` or `==`: with an X the condition `if (a != b)` may not hold and the error is missed. Right is `!==`.
7. The time of the first packet is not checked or has no reference.
8. The queue and the time of the previous packet are not cleared at reset.
9. The unit of the time from the VIP and the unit of the limit can differ.
10. An error is written with `uvm_warning`, `uvm_info` or `$display` instead of `uvm_error`.
11. The number of comparisons is not counted, or the message does not say which requirement was checked.
12. Messages or comments are not in English.

# 3. Code with the fewest changes
If 11 is the only gap, write no code and recommend `/add-req-ids $1`: there a script changes the messages and nothing else.
Close only the gaps you found, do not rewrite comparisons that work. Put `// DV` at the end of every line you add or change.
- Requirement and counting: `` `uvm_error(<id>, <text>) `` of a check becomes `` `req_error("<Req ID>", <id>, <text>) ``. The message of a passed check becomes `` `req_info("<Req ID>", <id>, <text>, <verbosity>) ``. Where a passed check says nothing add `` else `req_passed("<Req ID>") ``. The first line of the file is `` `include "req_macros.svh" ``.
- Packet that never comes: `packet_watchdog`, as described in the comment at its top. Write times as plain numbers in microseconds (`0.2` for 200 ns), not `2.1us`.
- Left over: `uvm_error` in `check_phase` if the queue is not empty.
- Do not change limits and expected values, leave a `DIFFERENCE` to me.
- Translate the messages and comments of the file into English, without changing what they say.

At the end recommend in one sentence: should this file stay, or should a new one be written with `/write-subscriber`, and why. If it is based on `base_packet_subscriber` it can be tested on its own before the lock: `/test-checker <instance name> <Req IDs>`.

Answer in Turkish.
DV_END_OF_FILE
put '.opencode/commands/add-req-ids.md' c001870d7e7bdb567b36c50451f06ccbb7b9e171ab8030a1567ad214e7bfea43 <<'DV_END_OF_FILE'
---
description: "Says which requirement each message of an existing checker belongs to. A script then puts the IDs into its messages. Usage: /add-req-ids tb/status_subscriber.svh [REQ-DEMO-006 REQ-DEMO-007]"
agent: drafter
---
The logs of an existing checker do not show which requirement it checks. Fill in the list that says it for each message of the file `$1`. You do not change the checker: a script puts the IDs into the messages after I have approved your list.
Requirements I named, can be empty: $2

!`tools/req_ids.sh --list $ARGUMENTS`

1. Read `$1` completely. Then look at the condition of each message: what is compared with what, and with which value?
2. Look for the requirement that says exactly this. Above are the ones I named, or, if I named none, the ones with the most words in common. If none of them fits, search `req/` with `glob` and `read`.
3. Replace the `?` after the line number:
   - `error`, `fatal`: the ID of the requirement that is violated when this line runs. More than one only if the condition really covers all of them: `42: REQ-DEMO-006 REQ-DEMO-007 | ...`
   - `info`: an ID only if the line runs after a check has passed ("match", "ok"). Messages like "packet received" or "started" get `-`.
   - `warning`: an ID if it is about a requirement, `-` if not.
   - `-` also for errors of the testbench itself: a failed `$cast`, a missing configuration, a randomization that failed.
4. Leave the `?` if you are not sure. An ID in the wrong place is worse than none: the log would say that a requirement was checked that was not.
5. An ID that the list already shows was found next to the message in the file. Check it, too.

Change only what stands between the line number and the first `|`. Do not change the line `sha256`.

Report in Turkish, short:
- each line you left at `?`, with the requirements that come into question and what speaks for each of them
- `DIFFERENCE: line <n>` if a limit or value in the code is not the one of the requirement
- requirements I named for which this file has no check

The last line is the next step, for the terminal: `tools/req_ids.sh $1`
DV_END_OF_FILE
put '.opencode/commands/analyze-fail.md' a162d11ff22bdfbe47966482508e4cf1427cc9c2a39a336856230f348722dcb6 <<'DV_END_OF_FILE'
---
description: "Ranks the possible causes of a failing test with evidence, does not decide. Usage: /analyze-fail tc_demo_003_01"
agent: auditor
---
The test below failed. Rank the possible causes with their evidence, I will decide.

!`tools/fail_digest.sh $1`

Classes:
- RTL BUG: the condition was created, the check was at the right moment and follows the requirement, the actual value violates the requirement
- TEST ERROR: the condition was not created, wrong address or value, check at the wrong moment
- CHECKER ERROR: the expectation of the checker violates the requirement
- REQUIREMENT PROBLEM: the text can be read in two ways, the test may have taken one and the design the other
- INFRASTRUCTURE: timeout, connection, license, compile

Method:
1. Go back from the first error line: which accesses happened until then, was the condition of the requirement in place at that moment?
2. Derive the expected value again yourself from the requirement text, compare it with the expected value in the test case and in the log.
3. Look at the difference between the seeds: does it fail always or sometimes?
4. If the message comes from the VIP (a protocol error or an assertion of the VIP) look up what it means: `tools/vip.sh find <name or number in the message>` with the shell tool, then read that place in the document. Write the page behind the evidence.
5. If the header of the test names a technique (`// Technique : <name>`), load the skill `technique-<name>` and go through its traps: does the log show one of them?
6. If other tests have the same first error, one cause has to explain all of them. If a person decided on this error before, check whether the evidence of this run fits that decision and say so. Do not take it over: the same message can have another cause.

Format of the answer, the most likely first, at most 3 items:
1. <class> | evidence: <line of the log or the code, as it is> | to tell them apart look at: <which signal in the waveform, which moment, what you must see to confirm this class>

Forbidden: suggesting to change the expected value, to make the time longer, to widen the mask or to remove the check. If you have no evidence write "no evidence".

Last line: the command that stores my decision, filled in for your first item, I will correct it:
`tools/triage.sh decide $1 <rtl|test|checker|requirement|infrastructure> "<cause in one English sentence>"`

Answer in Turkish.
DV_END_OF_FILE
put '.opencode/commands/csv-columns.md' 86b5e197e0aea5e96e5ad2731fad93aaf2f21bdeaef3b3cff68d66c85faacd91 <<'DV_END_OF_FILE'
---
description: "Finds out how the exported RS and VP lists are built and gives the commands that read them. Usage: /csv-columns rs.csv vp.csv"
agent: analyst
---
Two lists were exported from Excel or DOORS: the requirement specification (RS: all interfaces and requirements) and the verification procedure (VP: which test covers which requirement). Find out how they are built, so that the scripts can read them. Do not write a file and do not summarize the content.

First rows of the RS, file `$1`:

!`tools/split_reqs.sh "$1"`

First rows of the VP, file `$2`:

!`tools/split_vp.sh "$2"`

The number in square brackets is the number of the column. An empty cell is not shown.

1. RS: which column has the ID of the requirement, which one has its text? If one cell has the ID and then the text, it is the same column twice. If headings and notes have an ID, too, and a column says which rows are requirements, add `"<column>=<value>"` as the last argument, for example `"Type=Requirement"`.
2. `REQ_PATTERN`: a regular expression for `grep -E` that matches every ID you see and nothing else. The value now: `REQ-[A-Za-z0-9_-]+`. Look at the IDs in both lists: do they have the same form?
3. VP: which column has the name of the test, which one has the IDs of the requirements?
4. Layout of the VP:
   - A: one row per requirement, per test or per step. The name of the test is in every row or only in the first one. A cell can hold several IDs, or several tests (one per line).
   - B: the requirement cell is filled only in the first of several rows that have different tests: add `--fill`.
   - C: there is no test column because the whole file is one test: `"=NAME OF THE TEST"` instead of the test column.
   - D: everything else, for example a matrix with X marks, or the name of the test is only in a heading row.
   For the RS: D if the ID and the text are not in the same row.
5. RS: is there a column with the verification method (test, analysis, inspection, review)? If yes, which of the values you see are not a test?

Format of the answer, nothing else:
```
REQ_PATTERN='...'                                          (for settings.sh, only if it is different)
NO_TEST='^<header of the method column>: (<value>|<value>)' (for settings.sh, only if there is such a column)
tools/split_reqs.sh <file> "<ID column>" "<text column>"
tools/split_vp.sh <file> "<test column>" "<requirement column>"
```
Give a column by its name in the header, or by its number if there is no header. For layout D write `SCRIPT NEEDED: /csv-script <file>` instead of the command and say in one sentence why.
If you are not sure about something write one line that starts with "Not sure:". If the rows do not show enough say which rows you need to see.

Answer in Turkish.
DV_END_OF_FILE
put '.opencode/commands/csv-script.md' 2faff7715d549e5a654e6923e8867d4ff61c2f076f0ed9946db53a6161e8c395 <<'DV_END_OF_FILE'
---
description: "Writes a small script that turns a list with an unusual layout into the form the other scripts read. Usage: /csv-script vp.csv the name of the test is only in the heading row"
agent: drafter
---
The list `$1` was exported from Excel or DOORS and has a layout that `tools/split_reqs.sh` or `tools/split_vp.sh` cannot read directly. Write the script `code_drafts/convert_<name of the list>.sh` that turns it into the simple form below. What I know about the layout, or what is wrong with an earlier version of the script: $2

If `code_drafts/convert_<name of the list>.sh` is there already, read it and correct it instead of starting again.

First rows:

!`tools/split_vp.sh "$1"`

If you need more rows read the file `$1` in parts.

# Simple form
- RS: header `ID;Text;` and then the other columns. One row per requirement. Headings, interface and register definitions and notes stay as rows with an empty ID, in the same order: the requirements refer to them.
- VP: header `Test;Requirement;` and then the other columns, such as the steps and the expected result. One row per test and requirement, or per test and step. The name of the test is in every row.

# How to write it
Read `prompt/convert_template.sh` first. It is a working example for a VP in which the name of the test is only in a heading row. Copy it and change only the part between the two marked lines, and the comment at the top. The reading of the list (quotes, line breaks inside a cell, encoding) is done by `csv_table` there, do not write it again.

# Rules
- Only bash and awk, no Python. The awk part must also run with mawk: no gawk functions such as `gensub` or `match` with 3 arguments.
- Every text is copied word for word. Nothing is shortened, corrected, translated or filled in by guessing.
- No row disappears silently: call `left_out(<reason>)` for each row that is not written.
- Comments and messages are in English.

At the end write: the command that runs the script, the `tools/split_...` command that reads the output, and 3 rows I should compare with the original list by hand.

Answer in Turkish.
DV_END_OF_FILE
put '.opencode/commands/extend-test.md' cd662c48b2246e07c7a2b27a07d4e3ddfb583a3f8d8c9754be70eaa92946a545 <<'DV_END_OF_FILE'
---
description: "Adds requirements that are missing in the VP to an existing test. Usage: /extend-test tb/tests/reset_test.svh REQ-DEMO-005 REQ-DEMO-008"
agent: drafter
---
The requirements below are in the RS but are not verified by the existing test yet. Add them to the test `$1`: write the extended copy to `code_drafts/` with the same file name. The original file is not changed.

!`tools/draft.sh --show $2`

1. Read `$1` and the base class and helper tasks it uses. See how it writes and reads registers, how it waits, how it checks and how it reports a mismatch.
2. For each requirement decide what to add: condition, stimulus, check. The expected value comes ONLY from the RS text above, never from the RTL, from the existing test or from a value read from the DUT.
3. Put each addition where the state it needs is there, and leave the state behind it as the following steps expect it. If this is not possible, add it at the end, or say that a separate test is better and why.
4. Copy the whole file. Do not change, move or delete an existing line, not even a mistake: list a mistake in the report. Put the new lines between these comments:
```systemverilog
// DV-ADD begin REQ-DEMO-005: <what is verified, one sentence>
// DV-ADD end REQ-DEMO-005
```

Rules:
- Use only tasks, macros, fields and register names that you saw in a file, with `// source: file:line` behind the first use. If something is missing do not make it up, write `NOT FOUND:` in the report.
- Every check gives a message with the Req ID when it fails, in the same way as the existing checks. A check never depends on an `if` that can skip it.
- No force, no backdoor. If a requirement cannot be reached without it, do not write it, say so in the report.
- A part of the requirement that is ambiguous is not filled in by guessing: leave it out and write the question.
- New comments and messages are in English and ASCII.

Report at the end:
1. Table: Req ID | lines added | how it is verified | expected value and the words of the RS it comes from
2. What is not covered and why, and open questions
3. The rows to add to the VP, in English, ready to paste: `<name of the test>;<Req ID>;<steps>;<expected result>`

Answer in Turkish.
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
put '.opencode/commands/learn.md' 52e823fe4842ae149f41813064a0fd2f2a96b73baffba92b571db0eac7da5d35 <<'DV_END_OF_FILE'
---
description: "Remembers a way of doing things of your team, so that the AI uses it when it is needed. Usage: /learn <how you do it, in your own words> <files where it is used>"
agent: drafter
---
I tell you about a technique: a way we do something in our testbenches or tests that will be needed again. Write it down, so that you know it in every later session. I approve it, then it is in your list of skills.

The technique, in my words (or only files: then find the techniques in them yourself, at most 3, one file each):
$ARGUMENTS

1. Read `prompt/technique_template.md`: the format, and a complete example.
2. Find it in the code. Search the names I use (signals, tasks, classes) with the shell tool: `tools/technique.sh where <name> <name>`. It shows the places in the testbench and in the tests. Read them, about 40 lines around each, and the files I named. Follow the technique from end to end: who finds the event, how it is passed on, who waits for it, who takes it back.
3. If I named no file and the search finds nothing, write it from my words alone, put `// NEW:` above the code, and say so in the report.
4. Is one of your `technique-...` skills already about this? Load it. If it is the same way, write the improved version under the same name instead of a second one.
5. Separate what is always the same from what belongs to this interface. The first is the technique. Names of the interface become `<if>`, addresses, limits and Req IDs become `<...>`.
6. Write the file `code_drafts/techniques/<name>.md`. The most important line is `use when`: the situation in the words of a test case ("the test has to go on when the last data of a packet has arrived"), not the solution ("uart_end"). You will see only this line when you decide whether to open it.
7. Traps: go through these questions and write down what applies. What if the event never comes? What if it is still there from the time before? What if it comes before the test waits for it? What does a reset in the middle do? Does the DUT see the signal? Two writers?
   If our code falls into one of these traps today, describe the way that avoids it, mark that line with `// NEW:` and tell me in the report: `OUR CODE: <file:line>: <what can go wrong>`.
8. The code for the test only calls tasks. What waits for a signal goes into a task of the base test, with an upper limit.

If you are not sure what I mean, ask me at most 2 questions before you write.

Report in Turkish, short: how you understood the technique in 2 or 3 sentences, what you generalized, what you did not find (`NOT FOUND:`), the `OUR CODE:` lines.
The last line is the next step, for the terminal: `tools/technique.sh approve <name>`
DV_END_OF_FILE
put '.opencode/commands/make-example.md' 036954aac3491cc4d6505bdffa68c427a3709295d421a1289e1cb1445b5063e3 <<'DV_END_OF_FILE'
---
description: "Turns an old test into a clean example in the new structure. Usage: /make-example <old test file> <Req ID>"
agent: drafter
---
Convert the test `$1` to the new structure. Requirement: $2

1. Load the `uvm-test` skill. Read `prompt/tasks.svh`, `prompt/constants.svh`, `req/$2.txt` and the old test.
2. If the old test has force, release, backdoor, `uvm_hdl_*` or hierarchical access into the DUT do not convert it. Write `THIS TEST CANNOT BE AN EXAMPLE`, list the lines and stop.
3. Compare every check of the old test with the requirement text. Table: old line | what it checks | its words in the requirement. Mark a check without words as `DIFFERENCE`, do not correct it yourself.
4. Write the file `code_drafts/example_<topic>.svh` with the skeleton of the skill. The class name is the same as the file name.

Rules:
- Do not add more than the old test does, but do not carry over the WRONG patterns of the skill either.
- If a step cannot be done with the tasks you have write `MISSING: <what is needed>`.
- The model will follow this file: keep it short, on one topic, with comments that explain, in English.

Answer in Turkish.
DV_END_OF_FILE
put '.opencode/commands/reg-map.md' 20ed76f4fa13732b2056d575d908eea66ae812712dcb00addb87641e2b56e43c <<'DV_END_OF_FILE'
---
description: "Extracts address and bit constants from the register document. Usage: /reg-map doc/registers.csv"
agent: drafter
---
Create the file `code_drafts/constants.svh` from the register table in `$1`. Tests take addresses and bits only from this file.

Format:
```systemverilog
// Source: <file>, <version or date of the document, if it is in the file>
localparam addr_t ADDR_CONTROL   = 32'h0;   // RW, reset=0x0
localparam data_t BIT_CONTROL_EN = 32'h1;   // [0]
```

Rules:
- Take the address, bit range, access type and reset value from the table as they are. Do not look at the RTL.
- If the address is base + offset show both in the comment: `// 0x4000 + 0x08`
- Calculate the mask of a field from its bit range: [7:4] -> 32'h0000_00F0.
- If a cell of the table is empty or not readable write the line as a comment: `// NOT FOUND: <register> <field> <what is missing>`
- Names are in capital letters, ASCII, with the same words as in the table.
- If the table is long read it piece by piece and complete the file piece by piece.

When you are done count and report: number of registers in the table, number of ADDR_ lines in the file, registers that use the same address, bit fields that overlap. If the two numbers differ list what is missing.

Answer in Turkish.
DV_END_OF_FILE
put '.opencode/commands/req-review.md' cc4a420a74fdbb562bc1e9e45f8a82b69aa7495df7a1212243e3cb7df9a467e9 <<'DV_END_OF_FILE'
---
description: "Is a requirement testable, what is ambiguous. Usage: /req-review REQ-DEMO-003"
agent: analyst
---
Review the requirement below with the eyes of the engineer who will write its test. Do not write a file, do not suggest corrections.

!`tools/draft.sh --show $1`

Look for the answers to these questions ONLY in the text of the requirement and in the other rows of the RS above. If the answer is in none of them, that is a problem:
1. Is the trigger complete: which signal or register, which value, which mode?
2. Is the expected result measurable: which output, which value?
3. If a time is needed, is it given, with its unit and the moment it starts from? For periodic sending: is there a tolerance, is the period measured from start to start, when does the first one begin?
4. Are the boundary values and the case outside the range defined?
5. Is it clear what happens while the condition is absent or when it goes away?
6. Is the behavior during and after reset clear?
7. Is there a word with two meanings, such as "suitable", "sufficient", "if necessary", "normal", "etc.", "fast"?
8. Does one sentence contain several independent demands?

Skip a question that has nothing to do with the requirement (for example 6 for a text that is not about reset). A detail that does not really prevent writing the test is not a problem.

Format: one line per problem, nothing else. Keep the words PROBLEM and CLEAN and the | separators.
PROBLEM|<Req ID>|<question no>|<the words in the text, or: not in the text>|<a question to the owner of the requirement, one sentence>
If there is no problem:
CLEAN|<Req ID>|||

Answer in Turkish.
DV_END_OF_FILE
put '.opencode/commands/scan-old.md' 637a9fe9d3b6991bdb52dbfb6fa089ad30163fa9bbf3fded013814d7a1322608 <<'DV_END_OF_FILE'
---
description: "Inventory of the old tests: which requirement, which operation, which one can be an example. Usage: /scan-old tests/old"
agent: drafter
---
Below is the inventory of the old tests, made by a script. The numbers are right, do not count again.

!`tools/scan_old.sh $1`

Write the file `code_drafts/old_test_inventory.md` from this inventory. If you need to be sure read the test file in question, do not read all of them.

1. **Repeated operations.** Group the tasks and sequences that are called most and map them to `prompt/tasks.svh`. Table: old usage | how many times | task that covers it | proposed signature if none does. Propose at most 5 new tasks, each one must occur in at least 5 tests.
2. **Candidates for examples.** 3 to 5 tests without force, backdoor or hierarchical access, shorter than 150 lines, that try a single requirement. They should be of different kinds: register, interrupt, error response, timing, data path, constant packet. Table: test | kind | why it is suitable.
3. **Requirement mapping.** Tests that contain a Req ID. Table: Req ID | old test | file:line. List the tests without a Req ID separately, do not map them by guessing.
4. **Tests with a risk.** Those that use force or backdoor: test | line | what it seems to be used for.
5. **Tests that are not in English.** From the column "lines not in English": test | number of lines.
6. **Techniques.** Ways of doing things that occur in several tests and that a new test would need, too: how a test waits for something the testbench has seen, how the end of a packet is found, how a test and a subscriber work together. For the 3 most important ones that are not among your `technique-...` skills yet write a file as described in your instructions (`code_drafts/techniques/<name>.md`). Table: technique | tests that use it | file:line of the best example.

When you are done write the number of rows in each section and the commands `tools/technique.sh approve <name>` for the new techniques, no other explanation.

Answer in Turkish.
DV_END_OF_FILE
put '.opencode/commands/summarize-rejects.md' 493fad4bd5b8e3527f30e7108a39baaac9954fa1ab5f1cc4cb104e8dee4b1612 <<'DV_END_OF_FILE'
---
description: "Proposes rules for the skill from the reject records. Once a week. Usage: /summarize-rejects"
agent: auditor
---
From the reject records of the last two weeks propose rules that prevent the same mistake from happening again. Do not change a file, I will add the rule.

!`tools/weekly.sh 14`

Reject records (last 60):
!`tail -n 60 log/rejected.csv`

1. Read `.opencode/skills/uvm-test/SKILL.md`.
2. Look at the codes that occur 2 or more times. Read the explanations and find the common root cause. If the same code came from different causes write them separately.
3. If needed look at the old review packets below `log/archive`.

Format of the answer for each cause:
### <code>, <how many times>: <test cases>
Root cause: <one sentence>
Is it already in the skill: <if yes, which rule and why it did not help>
Rule to add (to paste as it is, in English, at most 10 lines, with a WRONG and a RIGHT example)
Can check.sh catch it: <if yes, the grep pattern and the risk of a false alarm; if no, why>

Do not propose a rule for a cause that occurred once. At most 3 rules, the most frequent first. Also name a rule of the skill that is out of date or contradicts another one.

Answer in Turkish.
DV_END_OF_FILE
put '.opencode/commands/tc-audit.md' 47f1ba0b518f4c031c50105df957d5bfa0c0cdb55a27fd15a54c9e4292765d07 <<'DV_END_OF_FILE'
---
description: "Compares a drafted test case with the requirement text line by line. Usage: /tc-audit tc_demo_003_01"
agent: auditor
---
Compare the drafted test case below with the requirement text in it (`req_text`; lines that start with `[RS row ...]` are other rows of the RS that the test case uses). You did not write this draft, you look for its mistakes. Do not write a file.

!`tools/draft.sh --tc $1`

In this order:
1. For EVERY line in `expected`, quote the words of `req_text` it rests on. If there are no words to quote: UNSUPPORTED. A value that is only in the VP is UNSUPPORTED, too.
2. For EVERY condition, value and time in the requirement, show the line that tries it. If there is none: MISSING.
3. Do the steps in `stimulus` really create the condition? If not: NOT CREATED, and why.
4. A point that is ambiguous in the requirement but is not in `open_questions`: QUESTION.
5. If the field `technique` is filled: load the skill `technique-<name>`. Is this the situation it is for, and does the stimulus have the steps it needs? If not: NOT CREATED, and why.
6. If the VP test is shown at the end: does it say something else than `req_text` (value, time, condition), and is that not in `open_questions`: VP DIFFERENCE.

Format of the answer:
| Type | Where | Quote or what is missing | What to do |
| --- | --- | --- | --- |
Type: SUPPORTED, UNSUPPORTED, MISSING, NOT CREATED, QUESTION, VP DIFFERENCE. The ones with a problem first.
After the table one line: the number of lines with a problem. Do not write a sentence that decides, such as "can be approved".

Answer in Turkish.
DV_END_OF_FILE
put '.opencode/commands/tc.md' 713a40df12d8f4f15ba567ef8e837e5c68a79d8493f9210559529dfa288790b0 <<'DV_END_OF_FILE'
---
description: "Drafts the test cases of a requirement as YAML. Usage: /tc REQ-DEMO-003"
agent: analyst
---
Draft the test cases for the requirement below.

!`tools/draft.sh --show-tc $1`

# Sources
- RS (requirement specification): the only source of the expected result. First comes the text of the requirement. A value that is not in it, but in one of the other RS rows above (register address, bit, message format), may be used: name the row behind it, `(RS row 14)`. A script then copies the text of that row into the file.
- VP (verification procedure): shows how the test is done today. Use its order of steps, setup and names for `stimulus`. The VP can be incomplete or wrong:
  - It says something else than the RS (value, time, condition): follow the RS and write in `open_questions`: `VP DIFFERENCE: the VP says ..., the RS says ...`
  - It leaves out a condition or a limit of the requirement: write a test case for it anyway.
  - The requirement is not in the VP: derive the test cases from the RS alone, just as completely.
  - An expected result that is only in the VP and has no words in the RS is not used. Write it as a question: `ONLY IN THE VP: ...`
- Library (only if there is a part "Library: known from earlier projects?" above): what was accepted for the same or a similar requirement in another project.
  - KNOWN: use the accepted test cases as the template and change what follows from the differences. A value of the old project that is not in this RS must not stay.
  - NEW: there is no template. Work it out your own way, and do not copy a pattern that does not fit.
  - It is no source of the expected result either: every line in `expected` rests on words of this RS.

# Steps
First read `prompt/example_tc.yaml`: this is what a good test case looks like.
1. Take the requirement apart: precondition, trigger, expected behavior, limits (time, value, range). Find the words in the text for each part.
2. Write a question for each part that has no words in the RS or that can be read in two ways.
3. Decide on the test cases. Each test case tries one thing:
   - normal case: the condition is created, the behavior is measured
   - boundary: if the text has a number, range or time, the lower limit, the upper limit and just outside
   - without the condition: if the text says what happens then
   - wrong input: if the text mentions a wrong or undefined case
   Most requirements need 1 to 4 test cases. Do not try the same thing twice.
4. Write each test case to its own file. Use the file names given above in order, do not overwrite an existing file.

# Format of the file: names and order of the fields exactly like this
```yaml
req: $1
req_text: |
  (copy the text of the requirement word for word)
vp_test: '(name of the test in the VP)'
stimulus: |
  1. (which register or input, which value)
  2. (next step)
expected: |
  - (which output or register, which value, within which time)
checker: in_test
example: (the closest of the example tests above, empty if none fits)
technique: ''
open_questions: |
  - (question to the owner of the requirement)
approved_by: ''
approval_date: ''
reject_note: ''
```
If there is no question write `open_questions: ''`. A script adds the field `library`, do not write it.

# The vp_test field
- The requirement is listed under a test in the VP: the name of that test, exactly as it is written above.
- It is not in the VP, but one of the tests there uses the same interface and the same setup: the name of that test. The requirement will be added to it. If the names above are not enough to decide, read the files of 1 or 2 tests.
- No test fits: `'NEW <short name>'`.
- No VP was read: `''`.

# The technique field
A technique is a way this team does a step that comes back. The ones that exist, and when to use them:

!`tools/technique.sh list`

If one fits a step of the stimulus, load the skill `technique-<name>`, write the step so that it can be done that way, and write its name into the field. The person who approves sees it, and the test is written that way. Most test cases need none: then `''`. Never a name that is not in this list.

# The checker field
- `in_test`: a result measured with one read or one event
- `sva <name>`: a time with clock-cycle accuracy, or a rule that holds at every moment
- `scoreboard <name>`: data correctness over many accesses
- `subscriber <name>`: content, period and duration of a constant or periodic packet; order of events.
  Write in the stimulus how many packets to wait for: at least 3, because 3 packets give 2 periods.
If one of the locked checkers fits use its name, otherwise give a short new name.

# Rules
- Everything except `req_text` and the name in `vp_test` is in English, also when the requirement is in another language.
- Every line in `expected` rests on words in the RS. If there are none do not write the line, ask a question.
- Do not use expressions that cannot be measured, such as "works correctly", "as expected", "properly".
- If the unit or the starting moment of a time is not clear, that is an open question.
- If the extra information says DAL A or B and the text does not say what happens outside the range or in an abnormal case, ask that too.
- Do not write anything you think of as "the design probably does it like this".
- Do not use tabs in the file.

When you are done write only the file names, the VP test of each and the number of open questions in each.

Answer in Turkish.
DV_END_OF_FILE
put '.opencode/commands/test-checker.md' e934aa1e8ecc7a878e7f7f231d0f3e2bac6dbe657374d3b1727d2a9ab63db223 <<'DV_END_OF_FILE'
---
description: "Drafts the cases that show whether a checker notices what it has to notice, before it is locked. Usage: /test-checker status_sub REQ-DEMO-006 REQ-DEMO-007"
agent: analyst
---
Write the list of cases that tests the checker `$1` on its own: `checker_tests/draft/$1.cases`
Requirements it covers: $2

A script gives made-up packets or bus accesses to the checker, without the DUT. A sequence that follows the requirement must stay quiet. The same sequence with one thing wrong must give an error. You write the sequences, I approve them, a script runs them.

!`tools/checker_test.sh --form $ARGUMENTS`

!`tools/library.sh cases $ARGUMENTS`

Method:
1. The list rests on the requirement text alone. You cannot open the checker, and that is on purpose: the list has to find its mistakes.
2. For each requirement write down first what it fixes: content, period, duration, time to the first packet, data that is read back, response.
3. One `quiet` case for each requirement. Use values just inside the limits, not the nominal ones: for 10 ms +/-5 % the packets come after 10.4 ms and after 9.6 ms.
4. One `error` case for each thing of step 2. Copy the quiet case and change exactly one thing:
   - limit: just outside it, 1 % to 5 % beyond. The upper and the lower limit are two cases.
   - constant content: one item is different. One case for the first item, one for an item in the middle, one for the last
   - length: the last item is missing
   - packet that stops coming: `wait:` with 5 times the period instead of the last packet
   - register: another value is read back; an access that has to give an error response gives none
5. If the text gives a limit without a tolerance, or does not give a value at all, do not invent it: leave the case out and ask in your answer.
6. At most 20 cases. `why:` has the words or the calculation the case rests on, in one line.

Rules:
- Names of cases and `why:` are in English. Every time has a unit.
- Do not write approval lines.

Answer in Turkish, short: the number of cases, what you left out and why, open questions. The last line is the next step, for the terminal: `tools/checker_test.sh "<the checker line of the file, for example: subscriber $1>"`
DV_END_OF_FILE
put '.opencode/commands/use-technique.md' c2ccbfff29d54ccadea44e210edbf4c81d230276ac8c1b65c24d1995b6f53db3 <<'DV_END_OF_FILE'
---
description: "Drafts the parts a known technique needs in this project, for one interface. Usage: /use-technique packet-end-flag spi tb/spi_subscriber.svh"
agent: drafter
---
Prepare this project for the technique `$1`. For: $2

1. Load the skill `technique-$1`. Read all of it, the traps and the experience, too.
2. Which parts does it have (interface, subscriber, base test, `prompt/tasks.svh`, test)? For each part find the place in this project: read the files I named, search names with the shell tool: `tools/technique.sh where <name>`. If a part is there already, say where and leave it out.
3. Write the missing parts into one file: `code_drafts/$1_<interface>.svh`. In front of each part:
   `// PLACE: <file>, after line <n>: <the text of that line>`
   Use the names of this project instead of `<...>`. Do not copy whole files.
4. The part for `prompt/tasks.svh` is the signature with a comment that says what the task waits for, its upper limit, and that it does not check. Without this line the AI must not call the task.
5. Go through the traps of the technique once more, with the code you have written.

Rules:
- Next to every name of the project or the VIP write where you saw it: `// source: file:line`. If you did not see it, list it as `NOT FOUND:`.
- You do not change the testbench, I put the parts into their places.
- Comments and messages are in English.

Report in Turkish: a table with part | file and line | new or already there. Then what has to be locked again (`tools/lock.sh`), and how I can see in one short simulation that it works: which signal in the waveform, which line in the log.
DV_END_OF_FILE
put '.opencode/commands/vip.md' 2f3f01d044608c90d3bcacfef0cfc1eabeee6298a89167d7bc74f0b8dfd9444b <<'DV_END_OF_FILE'
---
description: "Answers a question from the documents, sources and examples of the VIP, with page and line. Usage: /vip how is a single AXI4-Lite write started"
agent: drafter
---
Question about the VIP: $ARGUMENTS

Documents that were indexed:

!`tools/vip.sh list`

1. Search with `tools/vip.sh find <2 to 4 words>`, in English also if the question is not: use the words that the document or the code would use. If the result does not fit, try the name of a class, a protocol term or another word, at most 6 searches.
2. Open the place that fits best with `read`: about 60 lines, starting 15 lines before the line of the search. The answer is often on the next page: read on if it is not complete.
3. Check it against the installed version: do the class, the fields and the functions really exist in the sources (`tools/vip.sh class <name>`), and is there an example that uses them the same way? If document and source differ, the source counts, write the difference.
4. If this project already uses this part of the VIP, look for the call that works there and compare.

Format of the answer:
- The answer, at most 10 lines
- The shortest code that shows it, if the question is about code. Only names you saw, with `// source: file:line` behind them. A value the project must fill in is written as `<...>`
- Sources: for a PDF its name and page, for HTML the file and the heading, for code file:line
- `NOT FOUND:` what you could not find, and the words you searched for

Do not write a file. Do not answer from memory: names differ between versions of a VIP. If the search finds nothing, say so.

Answer in Turkish.
DV_END_OF_FILE
put '.opencode/commands/vp-review.md' 9cc5afa6fa8bb1d0a1c11346212118f210ea41dad5f1ca24f40792c3d518691c <<'DV_END_OF_FILE'
---
description: "Does a test of the VP really verify the requirements listed under it. Usage: /vp-review <name of the test in the VP>"
agent: auditor
---
Compare one test of the verification procedure (VP) with the requirements that are listed under it. The requirement specification (RS) is the source of truth; the VP can be incomplete or wrong. Do not write a file.

!`tools/draft.sh --show-vp "$ARGUMENTS"`

For EVERY requirement listed under the test:
1. Take the requirement text of the RS apart: condition, value, limit, time, state after reset. A sentence can hold several demands, look at each one.
2. Find the words in the steps and expected results of the VP that create this condition and that measure this result.
3. Compare the numbers, names and units one by one.
4. If the VP has only names and no steps, but files of the existing tests are given at the end, read those files and compare with the code instead. Write `file:line` in place of the words.

Format: one line per requirement, nothing else. Keep the capital words and the | separators.
<result>|<Req ID>|<the words in the VP that verify it, or: not in the VP>|<what is missing or different, one sentence>|<the step or check to add, one sentence>
Result is one of:
- COVERED: every demand of the requirement has a step and a measurable expected result. The last two parts stay empty.
- PARTIAL: some demands have no step or no expected result
- NOT COVERED: the requirement is listed, but no step has to do with it
- DIFFERENT: the VP has another value, time, name or condition than the RS
- NO STEPS: the VP gives only the name of the test and there is no code to look at

A copy of the requirement text in the VP is not a step. "The behavior is checked" without a value is not an expected result. If you are not sure, it is not COVERED.

Answer in Turkish.
DV_END_OF_FILE
put '.opencode/commands/write-adapter.md' fad5f568e7e8b4871a74d63131be79410f7f675e6c1a061c3080227f915f3463 <<'DV_END_OF_FILE'
---
description: "Drafts the adapter from a VIP transaction to the common type (packet_txn or bus_txn). Usage: /write-adapter /path/vip_folder tb/status_subscriber.svh"
agent: drafter
---
Write the adapter that converts the transaction broadcast by the VIP to the common type: `code_drafts/<class name>.svh`

VIP folder: `$1`
File that uses this transaction today (or the name of the VIP class): `$2`

What a script found in the VIP folder:

!`tools/scan_vip.sh $1 $2`

1. If `$2` is a file read it, then read `tb/dv_common/dv_adapter.svh`, `tb/dv_common/packet_txn.svh` and `tb/dv_common/bus_txn.svh`.
2. Choose the base class: `packet_adapter` for an interface that sends packets or frames, `bus_txn_adapter` for reads and writes with an address.
3. Make the mapping table: target field | field or function of the VIP | conversion | source file:line
   - packet_txn: data, start of the packet, end of the packet, err
   - bus_txn: dir, addr, data, resp
4. Do not use any field or function that is not in the list above or in a file you read. Open the definition of a member you are not sure about with `read`. What a member means (unit of a time, is it the start or the end) is often only in the document: `tools/vip.sh find <class> <member>`. If a row of the table has no source do not write the code, list it as `NOT FOUND:` and stop.
5. Write the adapter: only `convert()`. Add the lines for the env (create, name of the port, connect) as a comment.

Rules:
- For the start and end of the packet use first the functions that the existing file uses today. If several functions look like they do the same, write the difference in the report and ask me which one.
- Do not multiply the time by hand: `p.set_times(<start>, <end>, vip_unit_ps)`. If the unit of the VIP is not 1ns set `vip_unit_ps` in the constructor. Write how you know the unit, if you do not know it write `NOT FOUND: time unit`.
- If the port broadcasts a base class the adapter is built with that base type, `$cast` is done inside, and if the cast fails it gives a `uvm_fatal`. A silent `return` is forbidden.
- All items of the packet are transferred in the order on the line. If a burst does not fit into one `bus_txn` do not silently take the first data item, ask how to handle it.
- Data that contains X is not cleaned. If the VIP field has 2 states (`bit`, `int`, `byte`) the X is already lost, write this in the report.
- Some VIPs broadcast the same object again and again: make a new `create()` in every call, copy the values, do not keep the VIP object.
- Comments and messages in the file are in English.

At the end write: 3 things to look at by hand (are the content, start and end of the first packet in the log the same as in the waveform) and the line to look for in the log: `ADAPTER <name> received=<n> skipped=0`.

Answer in Turkish.
DV_END_OF_FILE
put '.opencode/commands/write-defect.md' 61eee30faeec2df6ef1515699ee45f73d6f410c976b975aa2e2ce41e6c70c7dd <<'DV_END_OF_FILE'
---
description: "Text of the defect report for a failure you decided is an RTL bug. Usage: /write-defect tc_demo_003_01"
agent: auditor
---
I have decided that the failure below is an RTL bug. Write the text of the defect report. Do not write a file.

!`tools/fail_digest.sh $1`

Format, with these field names:
Title: <which block, in which condition, what is wrong; at most 100 characters>
Req ID:
Expected: <quote from the requirement>
Observed: <value and time in the log, as they are>
Steps to reproduce: <command, test name, seed>
Version: <RTL and testbench revision>
Evidence: <path of the log file>
Impact: <which function is affected according to the requirement; if you do not know "to be determined">

Rules: use only the information above. Do not write a guess of the root cause or a proposed solution. Leave a field you are not sure about as "to be determined".
The text is a record: write it in English.
DV_END_OF_FILE
put '.opencode/commands/write-predict.md' e7f2f224edf4b6401e66bdf9f6ff3fa86ed4959024a18d3a7f1aaa82f312dbe0 <<'DV_END_OF_FILE'
---
description: "Drafts predict() of a scoreboard from the requirements. Usage: /write-predict timer_sb REQ-DEMO-001 REQ-DEMO-004"
agent: drafter
---
Write the draft of the scoreboard `$1`: `code_drafts/$1.svh`
Requirements it covers: $2

!`tools/library.sh code $ARGUMENTS`

If there is a checker of another project above, read it first: the same class structure, other values. If it says NEW for a requirement, say so in your report and mark the part you had to find yourself with `// OWN SOLUTION: <what and why>`.

1. Read `req/<ID>.txt` for each requirement, then `tb/dv_common/base_scoreboard.svh` and `prompt/constants.svh`.
2. Before you write code make the table:
   Req ID | when which access arrives | what changes in the model | which access and value is expected | value after reset
3. If a cell of the table cannot be filled from the text do NOT write code. List the empty cells as questions to the owner of the requirement and stop.
4. Write the class: its name is `$1_c`, derived from `base_scoreboard`; it has only the variables of the model, `model_reset()` and `predict()`.
5. Add the lines that connect it in the env as a comment. The instance name must be exactly `$1`: the scripts look for this name in the log.

Rules:
- The first argument of `expect_access()` is the Req ID behind that expectation.
- Only a write access and the events in the requirement change the model. Writing data that was read into the model is forbidden: it compares the DUT with itself.
- Do not model behavior with clock-cycle accuracy here (value of a counter, latency of an interrupt), report it as `NEEDS SVA: <Req ID>`.
- For undefined addresses, writes to read-only registers and reserved bits do what the text says. If it does not say it, ask.
- Comments and messages are in English.

At the end write the next steps: move the file to its place, connect it, then test it on its own before the lock: `/test-checker $1 $2`.

Answer in Turkish.
DV_END_OF_FILE
put '.opencode/commands/write-subscriber.md' 851be2e014ec7413a1e347d6cd359fdafdc24d3315408156575cb4585b61d736 <<'DV_END_OF_FILE'
---
description: "Drafts a subscriber for constant or periodic packets from the requirements. Usage: /write-subscriber status_sub REQ-DEMO-006 REQ-DEMO-007"
agent: drafter
---
Write the draft of the subscriber `$1`: `code_drafts/$1.svh`
Requirements it covers: $2

!`tools/library.sh code $ARGUMENTS`

If there is a checker of another project above, read it first: the same class structure, other values. If it says NEW for a requirement, say so in your report and mark the part you had to find yourself with `// OWN SOLUTION: <what and why>`.

1. Read `req/<ID>.txt` for each requirement, then `tb/dv_common/base_packet_subscriber.svh`.
2. Before you write code make the table, with the words it rests on in every cell:
   Req ID | constant content, in order | field that changes (counter, checksum, time) | period min and max | longest time from start-up to the first packet | duration of the packet min and max | what opens the interface (reset, an enable bit)
3. If the text does not mention a topic at all write `none` and leave that check out. If it mentions it but the value, tolerance, unit or starting moment is not clear do NOT write code: list the questions and stop. If the content is left to another document (ICD, message table) write the name of the document and ask me for those lines.
4. Write the class: its name is `$1_c`, derived from `base_packet_subscriber`, with only `setup()` in it.
   - If other packets flow on the same line add `is_mine()`.
   - If a field changes leave it out of the constant comparison with `add_packet_masked()`; if its rule is in the text check it with `extra_check()`.
5. Add the lines that connect it in the env as a comment. The instance name must be exactly `$1`: the scripts look for this name in the log.

Rules:
- Write the source next to every value: `// REQ-DEMO-006: "with a period of 2 us (+-5%)"`
- Times are plain numbers in microseconds: `0.2` for 200 ns, `50000` for 50 ms. Do not write `2.1us`. If the text gives cycles write where you took the clock period from.
- If there is no tolerance do not assume zero or "a reasonable value", ask.
- The period is measured from the start of one packet to the start of the next. If the text says "gap between packets" or "after the end" that is another measure: do not write it, report it.
- A value from the old subscriber or from a waveform is not a source. If it differs from the text report it as `DIFFERENCE`.
- If the time has an accuracy of a few clock cycles do not check it here, write `NEEDS SVA: <Req ID>`.
- Comments and messages are in English.

At the end write the next steps: move the file to its place, connect it, then test it on its own before the lock: `/test-checker $1 $2`.

Answer in Turkish.
DV_END_OF_FILE
put '.opencode/commands/write-sva.md' 0da29fac6e7994d81db791084896e6fd4f4cdebd0ec00be4177204013dae0f62 <<'DV_END_OF_FILE'
---
description: "Drafts an SVA for a time limit or a rule that always holds. Usage: /write-sva a_irq REQ-DEMO-003"
agent: drafter
---
Write the draft of the assertion module `$1`: `code_drafts/$1.sv`

!`tools/draft.sh --show $2`

!`tools/library.sh code $ARGUMENTS`

If there is a checker of another project above, read it first: the same class structure, other values. If it says NEW for a requirement, say so in your report and mark the part you had to find yourself with `// OWN SOLUTION: <what and why>`.

1. Take the sentence about time apart: which clock, the trigger, the moment the time starts, shortest time, longest time, does it hold during reset, what happens if it is triggered again while the trigger lasts.
2. If a part is not in the text do NOT write code, list it as a question and stop.
3. Find the signals you need in the interface files below `tb/` (`file:line`). If you do not find them write `NOT FOUND:`.
4. Write the module: its inputs are only the clock, the reset and the signals it needs.

Pattern (time and signals are an example, write what is in the text):
```systemverilog
module $1 (input logic clk, input logic rst_n, input logic trigger, input logic irq);
  import dv_common_pkg::*;
  property p;
    @(posedge clk) disable iff (!rst_n) $rose(trigger) |-> ##[0:2] irq;
  endproperty
  a_check: assert property (p) else dv_counter::sva_fail("$2", "$1");
  // Count the moment the condition really occurs, a vacuous pass is not counted
  always @(posedge clk) if (rst_n && $rose(trigger)) dv_counter::add("$2", 1'b1, "$1");
endmodule
```

Rules:
- Justify `##[0:N]` or `##[1:N]` with the words in the text.
- Do not count in the pass block of the assertion. Do not change the name in `add()` and `sva_fail()`: the scripts look for `$1` in the log.
- Explain the difference between `|->` and `|=>` in one sentence of the report: write from which cycle it counts.
- Comments and messages are in English.

At the end write: 3 cases to try by hand (must pass, must fail, exactly on the limit) and the line that connects it in the environment.

Answer in Turkish.
DV_END_OF_FILE
put '.opencode/commands/write-wrapper.md' c3fdb17c4c5324dcf1411bb26eade86e0b93e77bedc5a368c23b3b34022954b3 <<'DV_END_OF_FILE'
---
description: "Drafts the prim_* tasks on top of the VIP from existing code. Usage: /write-wrapper <existing test and sequence files>"
agent: drafter
---
Fill in the prim_* tasks of `tb/dv_common/generated_base_test.template.svh` with the way this project uses its VIP and write the result to `code_drafts/generated_base_test.svh`.

Source code that is known to work: $ARGUMENTS

1. First read the sources and find these. Write each one with `file:line`:
   - the path to the sequencer of the bus master (from the env)
   - the sequence class that makes a single write and a single read, its fields, how it is started
   - where the read data and the bus response are taken from when the sequence has ended
   - how a clock edge is awaited, how reset is applied
   - how the interrupt line is read
2. If one of these is not in the sources above, for example because the project has no single read yet, look it up in the VIP with `tools/vip.sh find`. Mark such a primitive with `// NEW: from the VIP, not used in this project yet`. Do NOT write a primitive that depends on information you could not find, add it to the `NOT FOUND:` list.
3. Write the file. Do not change the signatures.

Rules:
- If the existing code has the call, use it exactly as it works there, do not try to make it cleaner.
- Even if the project has a RAL, reads and writes go directly through the bus sequence, `write()`/`mirror()` are not called: tests stay the same in projects with and without a RAL.
- `resp` is never a constant, it is converted from the response the VIP returns. A response value you do not know becomes RESP_ERR.
- The `data` of a read is the value seen on the bus, not the value of a model or mirror.
- No force, no backdoor, no hierarchical access into the DUT.
- Comments and messages are in English, also if the existing code has them in Turkish.

At the end write: the primitives you filled in and their sources, the NOT FOUND list, and 5 short checks to run by hand that show this file works (for example write, read back, look at it in the waveform).

Answer in Turkish.
DV_END_OF_FILE
put '.opencode/skills/uvm-test/SKILL.md' 5f181d5589da8cc851d0c3d951ca6702a905f2ac06b1d95c224a49309f134e64 <<'DV_END_OF_FILE'
---
name: uvm-test
description: Rules for writing a UVM test below tests/generated from an approved test case. Load it before writing or correcting a test.
metadata:
  version: "6"
---
# Writing a UVM test

The only job of the test is to create the condition in the requirement and to measure the `expected` field. Reset, objections, phases and counting are ready in the base class.

## Skeleton, use it as it is

```systemverilog
// Test case : tc_demo_001_01
// Req       : REQ-DEMO-001
// VP test   : Register defaults
class tc_demo_001_01 extends generated_base_test;
  `uvm_component_utils(tc_demo_001_01)

  function new(string name = "tc_demo_001_01", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task scenario();
    data_t value;                       // variables are declared at the very start of the task
    // 1) create the condition   2) give the stimulus   3) measure with check_*
  endtask
endclass
```

- File name = class name = name of the test case. One class per file.
- `VP test` is the `vp_test` field of the test case. Leave the line out if the field is empty or has a character that is not ASCII.
- Only `scenario()` is written. A helper task, if needed, goes into the same class.
- No include guard, `define, `include, `ifdef and no phase function (run_phase, check_phase...).
- For register addresses and bits use the names in `constants.svh`, not numbers.
- The whole file is in English and ASCII: names, comments, messages. The file is certification evidence.

## Rules

**1. The expected value comes from the test case, it is not read from the DUT.**
```systemverilog
// WRONG: the DUT is compared with itself, no bug is ever caught
bus_read(ADDR_PERIOD, value);
check_reg("REQ-DEMO-001", ADDR_PERIOD, value);
// RIGHT
check_reg("REQ-DEMO-001", ADDR_PERIOD, 32'h0);
```

**2. A check never depends on a condition.**
```systemverilog
// WRONG: if the interrupt never comes the test passes silently
wait_irq(IRQ_TIMER, 100, seen);
if (seen) check_reg("REQ-DEMO-003", ADDR_STATUS, BIT_DONE);
// RIGHT
check_irq("REQ-DEMO-003", IRQ_TIMER, 0, 100);
check_reg("REQ-DEMO-003", ADDR_STATUS, BIT_DONE);
```

**3. Wait exactly as long as the requirement says.** If it says "within 2 cycles", waiting longer before looking hides a signal that comes late.
```systemverilog
// WRONG
wait_cycles(1000);
check_irq("REQ-DEMO-003", IRQ_TIMER, 0, 0);
// RIGHT
check_irq("REQ-DEMO-003", IRQ_TIMER, 0, 2);
```

**4. If `expected` also says what happens without the condition, check that too** (`check_no_irq`, reading the old value with `check_reg`). If it does not say it, do not add it.

**5. Everything the requirement does not fix is random.** The test runs with 3 seeds; without a random value the 3 runs are the same.
```systemverilog
repeat (5) begin
  period = $urandom_range(40, 8);       // $urandom_range(max, min)
  bus_write(ADDR_PERIOD, data_t'(period));
end
```
Boundary values are not left to chance, they are also tried by hand: lower limit, upper limit, 0, all ones.

**6. A mask only hides the bits the test case calls "don't care".** Do not narrow a mask to hide a bit that does not match.

**7. After an illegal access** the response is checked, and it is shown that the DUT still works.
```systemverilog
send_error(ERR_ADDR, 32'h100);
check_resp("REQ-DEMO-004", RESP_ERR);
bus_write(ADDR_PERIOD, 32'h55);
check_reg("REQ-DEMO-004", ADDR_PERIOD, 32'h55);
```

**8. If the `checker` field is not `in_test`**, that checker (scoreboard, SVA, subscriber) does the real measurement. The test must produce the activity it compares: if that checker makes no comparison for this requirement, the test does not count as passed. Still measure in the test what the `check_*` tasks can measure.

**9. On an interface that sends packets by itself** (`checker: subscriber <name>`) the subscriber measures content, period and duration. The test creates the condition and waits for enough packets.
```systemverilog
// WRONG: a fixed wait, it is not clear how many packets were measured
wait_cycles(100000);
// RIGHT: wait until this checker has made 30 new comparisons (per packet content, period, duration: 10 packets)
wait_checks("status_sub", 30, 5000);
```
- The third argument is the upper limit in cycles, at least 2 times the time you expect. The subscriber itself reports a packet that never comes.
- If the test opens the interface with a register, call `packets_on("<name>")` right after the write, and `packets_off("<name>")` after it closes the interface. For an interface that starts by itself after reset call neither.
- The upper limit of a test is 10 ms of simulation time. For packets with a long period make it larger in `new()`: `test_timeout = 100ms;`

**10. Use only `uvm_info` for messages, in English.** The `check_*` tasks report the result, `uvm_error` is not called by hand.

**11. A template from another project** (`log/<test case>/template.svh`) shows a way that was accepted: keep its structure and its kind of checks. Its values, register names and times belong to the other project. Each one is replaced by the value in this test case; none may stay by accident.

**12. If the request says NEW REQUIREMENT**, there is no template and no example fits. Solve it your own way, and say so where you had to decide something:
```systemverilog
// OWN SOLUTION: the requirement gives no trigger, so the bus is kept busy for 200 cycles before the measurement
```
One line in English in front of each such part: what you chose and why. The reviewer looks at these places first. Do not write it where you follow the test case, an example or a technique. The line `// Library   :` in the header is written by a script.

**13. A technique** (skills `technique-...`) is a way this team does something that comes back, for example how a test waits until the last data of a packet has arrived. If the request shows one, or if the description of one fits a step, do the step that way:
- load it, replace every name in `<...>` by the one of this project, read its traps and its experience
- write `// Technique : <name>` below the `// Req` line
- if it needs a task that is not in `tasks.svh`, do not build it in the test: `MISSING: <task> (technique <name>)`. Only if the request does not name the technique and the tasks that are there are enough for the step, go on without it
- it says how, never what: values, limits and the expected result come from the test case. The rules above count first. If none fits, do not force one

## Common compile errors
- A variable is declared after the first statement: move all of them to the start of the task.
- `bus_read` is a task and cannot be used in an expression. Not `if (bus_read(...))`, take the value with the `output` argument.
- Where `data_t` is needed and you have an `int`, write `data_t'(x)`.
- A task that is not in `tasks.svh` was called: do not make it up, write `MISSING:`.
- `LANGUAGE ERROR`: translate the comment, message or name on that line into English.

## Ask yourself before you finish
1. Does a `check_*` or the approved checker measure every sentence of the `expected` field?
2. If the DUT did not react at all, would this test fail? If not, a check is missing.
3. If there is something in `open_questions` or `reject_note`, is it taken into account?
4. Is the first argument of every check the Req ID of the test case?
DV_END_OF_FILE
put 'AGENTS.md' ac411922f42fafc52b5a852fdb3987db9a4932ba0f8c14c5cd9423ea519b97b3 <<'DV_END_OF_FILE'
# Project rules

UVM verification project under DO-254 (DAL A/B/C). The AI writes, scripts measure, a person decides.

## Folders
- RS = requirement specification: all interfaces and requirements. `req/<Req ID>.txt`: text of a requirement, `.extra`: other columns such as the DAL, `req/rows.tsv`: every row of the RS with its number, also interface and register definitions
- VP = verification procedure: which test covers which requirement. `vp/<test>.txt`: text of a test, `vp/map.tsv`: test and requirement
- `req/` and `vp/` are written by scripts from the exported lists and are never edited
- `tc/<state>/<tc>.yaml`: test case. Its state is the folder it is in. Only scripts move it between folders
- `tests/generated/`: generated tests. `tests/examples/`: clean examples
- `prompt/tasks.svh`: all tasks a test may use. `prompt/constants.svh`: register addresses and bits
- `vip_text/`: the documents of the VIP as text and a list of the names in its sources, made by `tools/vip.sh index`. Read single places, never a whole file
- The library (`tools/library.sh`) is outside this project: accepted tests of all projects with their requirements. Scripts bring what is needed into the request, `log/<tc>/template.svh` and `code_drafts/library/`. A template shows a way, it is not a source of values
- `code_drafts/`: drafts of infrastructure code, a person reviews them and moves them to their place
- Techniques: ways this team does things that come back, for example how the last data of a packet is found and how a test waits for it. They are in the list of skills as `technique-<name>`, kept by `tools/technique.sh`, shared by all projects. A model proposes a new one below `code_drafts/techniques/`, a person approves it
- `checker_tests/`: lists of made-up packets and accesses that test a checker on its own, and their results. The lists are drafted below `checker_tests/draft/` and approved by a person
- `fail_decisions.csv`: what the cause of earlier failures was, decided by a person. A hint, not a proof
- `reviews/`, `log/`: written by scripts, not by hand

## Language
- Everything written into a file is in English: code, comments, messages, names, test cases, documents. These files are certification evidence. Exception: the requirement text is copied word for word.
- Answer the user in Turkish, short, unless the request asks for another language. A text the user will paste into a record is in English.
- SystemVerilog files contain only ASCII characters.

## Always
- The RS is the only source of the expected behavior. The VP can be incomplete or wrong: if it says something else than the RS, the RS counts and the difference is reported. The RTL is not read, and no expected value is written from the RTL.
- Do not make up a value, signal or class you do not know. Report it with `MISSING:`, `NOT FOUND:` or in `open_questions`.
- Before you work out how to do something in a test or in the testbench, look whether the description of a `technique-...` skill fits. If it does, load it and do it that way. It says how, never which value.
- When the user explains a way of doing things that will be needed again ("remember this"), write it down: `code_drafts/techniques/<name>.md` in the format of `prompt/technique_template.md`, then name the command `tools/technique.sh approve <name>`. If you may not write there, name the command `/learn`.
- RTL, testbench, checkers, scoreboards, scripts and requirement files are not changed.
- The message of a check starts with the requirement it belongs to: `[<Req ID>] PASS ...` or `[<Req ID>] FAIL ...`. The log has to show what was checked.
- Project information stays inside: nothing is sent to the web, to sharing services or to an external model.
DV_END_OF_FILE
put 'README.md' b23300aed683706879f8e06729022f4057ea9647b984762b0d686166a92bb4b7 <<'DV_END_OF_FILE'
# DV automation package

The AI writes, scripts measure, a person decides. This package helps to write UVM tests from requirements with a local model, to run them, and to prepare the evidence for the review.

Everything the scripts, the common testbench layer and the generated tests write into a file is in English. The folder `tr/` has the translation of the screen messages and the guides for the user; the evidence does not depend on it.

## Flow

1. `tools/split_reqs.sh` reads the exported requirement specification (RS), `tools/split_vp.sh` the verification procedure (VP). The RS is the source; the VP says which test covers which requirement and can be incomplete or wrong. `vp/gaps.csv` lists the differences with their row: requirements that the VP does not have, IDs that are not in the RS, old requirement texts.
2. `tools/draft.sh` drafts test cases (YAML) from the RS, with the VP as a guide for the steps. Requirements that are not in the VP get their test cases from the RS alone. `tools/yaml_check.sh` checks the drafts, `tools/trace.sh` lists what has to be added to the VP (`vp/update.csv`).
3. `./approve.sh <tc>`: a person compares the requirement with the expected result and approves. No approval while a question is open.
4. `./nightly.sh`: the model writes a test for each approved test case. Scripts check it for forbidden constructs and for its language, compile it and run it with several seeds. Failing tests with the same first error are put into one group, so that one cause is looked at once.
5. `./packet.sh <tc>` builds the review packet from the test case, the code and the logs. It is not written by a model, except the section marked "not evidence".
6. `./accept.sh` or `./reject.sh`: a person decides and the decision is recorded. `tools/independent.sh` records the review by another person.
7. `tools/official_run.sh` runs the finished tests again on a baseline and keeps the logs in `official/`.

A test counts as passed only if the UVM summary is in the log without errors, the right test ran, the approved checker made at least one check for the requirement of the test case, and nothing that this checker is configured to measure was left out.

### A checker is tested before it is trusted

A scoreboard or subscriber that notices nothing makes every test pass. Before it is locked, `tools/checker_test.sh "<checker>"` tests it on its own: made-up packets or bus accesses go into copies of it, the design and the VIP take no part. A sequence that follows the requirement must stay quiet, the same sequence with one thing wrong must give an error. The command `/test-checker` drafts the list of cases from the requirement alone (its agent cannot open the checker), a person approves the list, and everything after that is done by scripts. The script reports limits of the requirement text that the list does not try on both sides. `tools/lock.sh` refuses a scoreboard or subscriber without a passed test of exactly this file; `--untested` locks it anyway, the record and the review packet then say so.

### Which log checked which requirement

- Every message of a check starts with its requirement: `[REQ-DEMO-006] PASS ...` or `[REQ-DEMO-006] FAIL ...`. The first check of a requirement by a checker is always shown (`FIRST_CHECK`), also if the messages of passed checks are hidden.
- A kept log says at its beginning which test case and requirement it is about, and at its end which requirements were checked, by which checker, how often, and how many checks failed. Lines that start with `## ` are written by the script, all others by the simulation.
- `tools/req_log.sh` makes the list of all logs and requirements (`log/req_log.csv`), with the requirements that no log checks. It also reads the logs of an existing regression. An official run has its own list next to its logs, and the trace matrix names the logs of each requirement.
- Checkers that already exist: the command `/add-req-ids <file>` proposes which message belongs to which requirement, `tools/req_ids.sh <file>` shows this next to the requirement texts and, after a yes, puts the IDs into the messages (`tb/dv_common/req_macros.svh`). The script changes only the messages and counts the checks that pass; conditions, limits and expected values stay as they are.

The model knows neither the project nor its VIP. `tools/vip.sh` makes the documents, sources and examples of the VIP searchable: the model looks up what its task needs, reads only that page and writes the source next to it (project code first, then the installed VIP, then the document). What it does not find is listed as `NOT FOUND`.

### Interfaces that come back

The same interfaces, often in a few versions, are used in many projects, with requirements that are almost the same. A model remembers nothing between two sessions, so the memory is a folder that all projects can reach (`LIBRARY` in `settings.sh`), and scripts compare the texts, word by word. `./accept.sh` stores each accepted test with its requirement. When the RS of the next project is read, each requirement gets one of four results:

| Result | What happens |
| --- | --- |
| same text | Accepted in at least 2 other places, and the definitions around it are the same: test case and test come from the library, without the model. Otherwise the model gets them as a template |
| other values | The model gets the accepted test case and test as a template, with the list of differences (`100 -> 400 khz`). A value of the old project that stays is reported |
| similar | The same, with the words that can turn the meaning around |
| NEW | There is no template and the model goes its own way. The test says `// Library   : NEW, not like any requirement seen before`, the model marks what it chose itself with `// OWN SOLUTION: ...`, and the draft, the review packet and the summary of the night report it |

Approval, compile, simulation, review and acceptance are the same for all four: nothing is taken over as evidence from another project. `tools/library.sh` also recognizes the version of an interface (`this is version i2c_3`), shows what is different between the versions, and gives the reasons of earlier rejects to the model. `import` reads the RS and VP of an old project, `keep` stores the subscriber of a version.

The library holds requirement texts and tests of several projects. Projects whose data must not be mixed need different folders. The records of a project name the project a template came from (`PROJECT` in `settings.sh`).

### Techniques: the memory of the AI

A technique is a way the team does something that comes back. Example: the subscriber sees the last data of a packet and sets a flag in the interface, the test waits for the flag. A model forgets this with its session, so it is written down once:

1. `/learn <how you do it, in your own words> <files>`: the model reads the code, separates what is always the same from what belongs to one interface, and writes a card: when to use it, how it works, the code for each place, the traps. It also does this by itself when it meets a way of doing things that will be needed again.
2. `tools/technique.sh approve <name>`: the script checks the card (the part for the test only calls tasks, the names are in the files it refers to, no other card says the same), a person reads it and says yes.
3. From then on every OpenCode session sees for which situation each technique is. The model opens the one that fits when it drafts a test case, writes a test or writes testbench code. A test case can also name one in its field `technique`, then the night run gives it to the model in any case. If the project does not have the tasks for it yet, `/use-technique <name> <interface>` drafts them.

A test names the technique it uses in its header (`// Technique : packet-end-flag`). The review packet says who approved it and warns if the code does not do it. Accepted and rejected tests are added to the card, so the next test is told about the mistakes of the last one. With `LIBRARY` all projects share the techniques. A technique shows the way, never a value: limits and expected results come from the requirement.

RS, VP, test cases, the library, the techniques and VIP documents stay inside: before any text goes to a model, the scripts check in `opencode.json` that only a model on a private address is allowed and that sharing is off. Otherwise they stop.

## Files

| File | What it does |
| --- | --- |
| `settings.sh` | Everything specific to the project. Lines marked `[VERIFY]` must be checked |
| `tools/setup.sh`, `install.sh` | Installation, update, and the questions that fill `settings.sh` and `opencode.json` |
| `approve.sh`, `accept.sh`, `reject.sh` | Decisions of a person, recorded with name, date and sha256 |
| `nightly.sh` | Writes and measures. `--rerun <tc>` measures again without the model, `--dry-run` only checks |
| `check.sh`, `compile.sh` | Forbidden constructs; compile with only the error lines |
| `packet.sh` | Review packet |
| `tools/split_reqs.sh`, `split_vp.sh` | Read the exported RS and VP (CSV), compare them. Without column names they show the first rows |
| `tools/draft.sh`, `yaml_check.sh` | Test cases from the RS; `--not-in-vp`: only what the VP does not have, `--review-vp`: does a test of the VP verify its requirements |
| `tools/checker_test.sh`, `checker_test.awk` | Test of a scoreboard or subscriber on its own, from a list of cases that a person approved |
| `tools/lock.sh`, `independent.sh`, `official_run.sh` | Lock of the checkers, independent review, official run |
| `tools/req_log.sh`, `req_log.awk` | Which log checked which requirement: `log/req_log.csv`. `<Req ID>` or `<test>` shows it on the screen, `<folder>` reads other logs |
| `tools/req_ids.sh`, `req_ids.awk` | Puts the requirement IDs into the messages of an existing checker |
| `tools/triage.sh`, `triage.awk` | Groups failing tests by their first error, also logs of other simulations (`tools/triage.sh <folder>`). `decide` stores the cause a person found, it is shown when the same error comes again. The messages need no label: UVM prints the file and the full name of the component |
| `tools/trace.sh`, `weekly.sh` | Trace matrix, rows to add to the VP, weekly figures |
| `tools/lang_check.sh` | Finds text that is not in English in evidence and testbench |
| `tools/vip.sh` | `index`: documents below `VIP_DIRS` (HTML, PDF, text) as text with their pages, names in the sources. `find <words>`: pages, definitions, lines of the examples; HTML comes before PDF if both have it. `class <name>`: its fields and functions |
| `tools/library.sh`, `library.awk` | Memory for all projects: without an argument what is in it, `show <interface>` the versions and their differences, `compare` this RS with it (`req/library.csv`), `import` / `remember` old projects, `keep` the checker files of a version, `rename` |
| `tools/technique.sh` | The techniques the AI knows: without an argument the list with how often each was used and what waits for approval, `approve`, `show`, `edit`, `forget` |
| `tools/scan_vip.sh`, `scan_old.sh`, `fail_digest.sh` | Read-only: classes of a VIP folder, inventory of old tests, digest of a failure |
| `tb/dv_common/` | Common layer: test tasks, scoreboard and packet subscriber base classes, check counters, test of a checker, messages with a requirement ID for existing checkers |
| `.opencode/` | 4 agents with their permissions, 25 commands (prompts), the skill with the rules for a test, and a copy of each technique |
| `prompt/` | Tasks and constants a test may use; template (`tc_template.yaml`) and example of a test case; format of a technique with an example (`technique_template.md`); `convert_template.sh` for lists with an unusual layout |
| `docs/sample_review_packet.md` | A review packet from the example project |
| `example_project/` | A made-up timer to try the flow, with an RS and a VP that has mistakes on purpose |
| `selftest/run.sh` | Tries the scripts with a fake model and a fake simulator, does not touch a project |
| `dist/dv_update.sh` | The update in one text file, for machines to which files can only be brought one by one: `bash dv_update.sh /path/project` puts what has changed into `~/dv_automation`, checks it and starts `tools/setup.sh`. Written by `selftest/update_file.sh <commit the other machine has>` |
| `dist/dv_install.sh` | The same with all files, for a machine that has nothing yet. Written by `selftest/update_file.sh` |
| `selftest/versions.sh` | For changes to this package: run it in a clone before a commit, it writes `tools/versions.txt`, with which an update recognizes the files that nobody has changed |

## Installation

```bash
bash selftest/run.sh                 # must end with "0 FAILED"
bash tools/setup.sh /path/project    # installs it there, then asks for the settings one after the other. The top folder, with the design and the tests in it
cd /path/project                     # in OpenCode: /find-settings, it looks up the remaining values in the Makefile. Then:
tools/setup.sh --apply               # shows each value it has found and takes it over after your yes
tools/vip.sh index                   # once, if VIP_DIRS is set: makes the VIP documents searchable (PDF needs pdftotext)
tools/library.sh import <project> <rs.csv> <ID column> <text column>    # if LIBRARY is set: once for each old project
```

`setup.sh` finds most answers itself, Enter takes them over: the model server in the settings of OpenCode on this machine, the folders of the design (closed to the agents) and of the testbench, the folder with the Makefile, the names of its variables for the test and the seed. Then it compiles once and ends with `DRY RUN OK`. It writes `opencode.json` and `settings.sh`, both can be changed by hand as well (after a change of `RTL_DIRS` or `VIP_DIRS`: `tools/install.sh --permissions`). A link somewhere in the project that leads to the design is closed as well: OpenCode compares the path, not the file behind it. If variables of your terminal lead to another copy of the project, that copy would be compiled: the script shows them and, after your yes, writes the ones for this copy into the commands.

Start it in the terminal in which your tests run. If a variable or a command is missing, the trial names it. If you do not have such a terminal, type the folder in which the missing files are, for example that of the VIPs (later: `tools/setup.sh --paths <folder>`): a file there that already sets them (the `include.mk` of another project) is taken over as a copy, the others are found by what the Makefile expects behind each variable. The result is in `paths.mk`, which make reads before the Makefile. Nothing in the project is changed.

The commands of the project run without `DISPLAY`: a command that opens the window of the simulator would wait for somebody to close it. `setup.sh` asks make what each target does (`make -n`), shows which ones only compile, which ones run without the window, and offers those. If there is none it looks for a variable of the Makefile with which `vsim` gets `-c`. After a trial that compiled the variables of the terminal are kept in `.dv_env` (readable only for you, without passwords and tokens, closed to the agents), so that the scripts also work in another terminal, at night and in OpenChamber. Do not commit this file. Started without a folder it offers the projects it finds. Without the questions: `bash tools/install.sh /path/project`.

Update: `git pull`, then the same command again. A file that you have not changed is replaced, a file that you have changed stays (the new one is put next to it as `<file>.new`), your answers stay.

Rocky Linux or RHEL: `sudo dnf install subversion tmux unzip poppler-utils`, everything else is in the base installation.

`vip_text/` holds the text of the vendor documents: keep it inside and do not commit it.

OpenCode V2 is needed: V1 ignores the permission files, the scripts do not start with it. `opencode.example.json` is a configuration that the check above accepts. It also makes `drafter` the default agent: a message without a command goes to an agent that cannot read the RTL and writes only below `code_drafts/`, not to `build`, which may do everything. Scripts that record the decision of a person (approve, accept, reject, lock and so on) refuse to run in the shell of a model, whichever agent it is.

OpenChamber, a browser interface for OpenCode, uses the same commands, agents and permissions. Four things to set:

- Settings > About: the version of OpenCode it uses must be 2.x. It can bring its own one, which is not the one in the shell.
- Settings > General > OpenChamber Tools: all off. Otherwise about 5,700 characters of its own instructions go to the model with each request, as much as the prompt of an agent here.
- Start it with `OPENCHAMBER_ENTERPRISE_MODE=1`: no tunnel, no relay, no access from the network.
- Start each chat inside the project. A chat without a project does not use the project's `opencode.json`, so another model may be the default there.

## What was tried and what was not

| Tried | Not tried |
| --- | --- |
| Scripts: 437 checks with a fake log and a fake model (bash 4.4, 5.1 and 5.2; gawk 4.1, 5.1 and 5.2, mawk, busybox awk; grep, sed, find and coreutils of the age of Rocky Linux 8 and 9) | Questa, a real Questa log, the Makefile of a real project, bash 4.2 and 4.3, Rocky Linux itself |
| Common layer and example tests: simulated with UVM 2020 (Verilator), compiled without errors with UVM 1.1d and 1.2 (slang) | Connection to a commercial VIP |
| Test of a checker, real simulation: the scoreboard and the subscriber of the example pass 8 of 8 cases each. Three subscribers that were broken on purpose fail (upper limit too wide; a masked byte and a forgotten duration; a wrong constant) | A checker that takes the item of a commercial VIP |
| Requirement IDs in existing checkers (`req_ids.sh`): 3,919 messages in 1,062 files of two open-source UVM testbenches, compared with a real parser: apart from the messages and the counting the code is the same. 35 messages in many styles of checks, simulated with all 625 combinations of their inputs: same errors, same order of statements | Checkers of a real project |
| Grouping of failures: two made-up sets of 880 causes each, messages without labels. No group ever held two causes. In the set that was written after the script, 34 causes were split into several groups at first, after a correction none | Logs of a real regression |
| Packet subscriber: 29 cases (late, early, corrupted, missing, extra, never sent, reset in the middle, wrong time unit...) | Real traffic with long periods |
| `vip.sh`: 25 questions to the HTML reference of UVM 1.2 (right page among the first three 24 times), 3 PDF manuals (140 pages), a made-up manual in 9 HTML layouts (no sentence lost, right page first in 108 of 108 searches), class references of Doxygen and Javadoc | Documents of a commercial VIP |
| `setup.sh`: 5 open-source projects with 18 to 693 files. The folders of the design were found in all of them. A folder with behavioral models was listed as testbench and 9 folders with settings for a linter as design, so read the list before you say yes | The folders and the Makefile of a real project |
| Library: recognizes 34 of 37 made-up requirements that were not used to build it (the other 3 are known ones that it calls new), 25 pairs that differ in one sign, value or word are never called the same, 500 requirements against 2,000 texts in 4 to 26 s. Three projects one after the other with real simulation: the tests of the third came from the library, without a model | Real requirements of several projects |
| Techniques: the flag for the end of a packet from the template, in real simulation (6 of 6 waits end with the last byte, also after a reset in the middle of a packet; a packet that never comes is an error). Two tests with it, from the test case to the acceptance, with OpenCode 2.6.7, a scripted model and real simulation | Which technique the real model chooses, cards written from real code |
| `scan_vip.sh`: compared with a real parser on the 328 classes of the UVM library | A real VIP folder, encrypted files |
| Reading of lists: 144 generated files compared with a reference parser, 68 kinds of requirement cells (ranges, short forms, typing mistakes), 3000 requirements with 6000 VP rows | A real RS and VP |
| Permissions of the agents and the commands: OpenCode 2.6.7 with a fake model server, also in the browser with OpenChamber 2.12.1 | Quality of the answers of the real model |
| Language check: no false alarm in 425,000 lines of open-source SystemVerilog | Other languages than Turkish |
DV_END_OF_FILE
put 'accept.sh' 4a3b677f4a3b47fa0033c2f5fff3dfd7e1654e641862a5fd092717679d9f3fee <<'DV_END_OF_FILE'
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
DV_END_OF_FILE
put 'approve.sh' 0546d83d01cce0e21865d2667f82a892fdb769faba72692b5655f6eeba5296f4 <<'DV_END_OF_FILE'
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
DV_END_OF_FILE
put 'check.sh' bb0d8df938e5a1b400427e0ed1e773f873bc9c55e846fa8d5d1d2b46c02ff689 <<'DV_END_OF_FILE'
#!/usr/bin/env bash
# check.sh <test file...>: prints forbidden constructs with their line and returns 1 if there are any. Comments are not scanned,
#   except for the language: comments and messages must be in English.
# nightly.sh calls this before simulation; a test with a forbidden construct is not simulated.
. "$(dirname "$0")/tools/common.sh"
[ $# -gt 0 ] || die 'Usage: %s' './check.sh <file...>'

# <name>|<where>|<pattern>    where: code = no comments, strings emptied; all = no comments, with strings
RULES=$(cat <<'EOF'
force/release/deassign/bind|code|(^|[^A-Za-z0-9_$])(force|release|deassign|bind)([^A-Za-z0-9_$]|$)
$deposit|code|\$deposit
uvm_hdl_*|code|uvm_hdl_
UVM_BACKDOOR|code|UVM_BACKDOOR
peek/poke|code|\.(peek|poke)[[:space:]]*\(|(peek|poke)_(reg|mem)
$assertoff and similar|code|\$assert[a-z]*
$finish/$stop/$exit|code|\$(finish|stop|exit)
uvm_report_catcher/server|code|uvm_report_(catcher|server)|(set|reset)_[a-z_]*(severity|quit|id)_count
set_report_*|code|set_report_
factory override|code|set_(type|inst)_override
compiler directive (`define, `include, `ifdef...)|code|`(define|undef|include|ifdef|ifndef|elsif|else|endif)
DPI|all|(import|export)[[:space:]]+"DPI
signal spy|code|(init_signal_(spy|driver)|signal_(force|release)|(enable|disable)_signal_spy)
$system|code|\$system
$root|code|\$root
writes to config/resource_db|code|uvm_(config|resource)_db.*::[[:space:]]*(set|write)
imitates a counter or a summary|all|dv_counter|CHECKS_(REQ|TOTAL)|NOT_MEASURED|UVM Report Summary|UVM_(ERROR|FATAL|WARNING)[[:space:]]*:
bypasses the wrapper (prim_*)|code|(^|[^A-Za-z0-9_])prim_[a-z]+
overrides a UVM phase|code|(run|main|check|report|extract|final|end_of_elaboration)_phase|\.jump[[:space:]]*\(
interferes with a checker|code|\.predict[[:space:]]*\(|on_reset|expected_q|mandatory[[:space:]]*=|base_(packet_subscriber|scoreboard)|packet_watchdog|start_after_reset|\.(activate|deactivate|packet_seen|write)[[:space:]]*\(
EOF
)
for h in $HIERARCHY; do
  RULES="$RULES
hierarchical access (${h}.)|all|(^|[^A-Za-z0-9_.\$])${h}[[:space:]]*(\\[[^]]*\\])?[[:space:]]*\\."
done

found=0
for f in "$@"; do
  [ -f "$f" ] || die '%s does not exist' "$f"
  code=$(mktemp) && all=$(mktemp) || exit 2
  strip_comments "$f" code > "$code"; strip_comments "$f" all > "$all"
  while IFS='|' read -r name where pattern; do
    [ -n "$name" ] || continue
    src=$code; [ "$where" = all ] && src=$all
    while IFS=: read -r line _; do
      say 'FORBIDDEN %s:%s: %s: %s' "$f" "$line" "$name" "$(sed -n "${line}p" "$f" | tr -d '\r' | sed 's/^[[:space:]]*//' | cut -c1-120)"
      found=1
    done < <(grep -a -nE -e "$pattern" "$src")
  done <<< "$RULES"
  rm -f "$code" "$all"
  while IFS= read -r line; do say 'FORBIDDEN %s: Turkish text, line %s' "$f" "$line"; found=1; done < <(as_utf8 "$f" | turkish_lines 1000)
done
[ "$found" = 0 ] && say 'CLEAN: %s' "$*"
exit "$found"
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
put 'docs/sample_review_packet.md' f52cfab625ee87542c16b99ca93e36d528822d7a548e9ecf358c008b6646ca50 <<'DV_END_OF_FILE'
<!-- Example: built by packet.sh for a test of the made-up project, after the review. The answers of the model were written by hand. -->

# Review packet: tc_demo_003_01

The script found no warning.

## 1. Identification

| Field | Value |
| --- | --- |
| Test case | tc_demo_003_01 |
| Req ID | REQ-DEMO-003 |
| Date of the run | 2026-12-29 16:38:08 |
| Test in the VP | Timer interrupt, the VP lists the requirement there |
| RTL revision | rtl:1 |
| Testbench revision | tb:1 |
| Simulator | Verilator 5.054 (example project, not Questa) |
| Machine | vm |
| Test written by | local/deepseek, skill 4-34de0463 |
| Expected result approved by | A. Engineer, 2026-12-29 16:34:16 |
| Test sha256 | `7539a8868e2b1175549f79e174d9b68f800a4fa41fb5725f8afaf80e2b806601` |
| Test case sha256 | `4e29295a1eabe938459ea49b7800f06550dcecfcb1de6b4a53baf8e0e00ed160` |

## 2. Requirement and expected result

**Requirement**

> When CTRL.IRQ_EN is 1 and STATUS.DONE becomes 1, the irq output shall become 1 within 2 clock cycles.
> While STATUS.DONE is 0, the irq output shall be 0.

**Expected result**

> - irq is 0 while DONE is 0.
> - irq becomes 1 within 2 clock cycles after DONE becomes 1.
> - irq is 0 again after DONE is cleared.

## 3. Stimulus

**Description in the test case**

> 1. Write a random value between 8 and 40 to PERIOD.
> 2. Write EN=1, IRQ_EN=1 to CTRL.
> 3. Wait until the counter expires.
> 4. Write 1 to STATUS.DONE to clear it. Repeat the steps 5 times.

**Calls in the code** (tests/generated/tc_demo_003_01.svh)

```
   15  bus_write(ADDR_PERIOD, data_t'(period))
   16  bus_write(ADDR_CTRL, BIT_EN | BIT_IRQ_EN)
   23  bus_write(ADDR_STATUS, BIT_DONE)
   24  wait_cycles(3)
```

## 4. Checks

Selected checker: `sva a_irq`
Lock: tb/demo_sva.sv, 2026-12-29 16:25:55, A. Engineer, evidence: review RVW-DEMO-2: delays of 1, 2 and 3 cycles tried by hand

```
   18  check_no_irq("REQ-DEMO-003", IRQ_TIMER, period - 4)
   20  check_irq("REQ-DEMO-003", IRQ_TIMER, 0, 8)
   21  check_reg("REQ-DEMO-003", ADDR_STATUS, BIT_DONE)
   25  check_no_irq("REQ-DEMO-003", IRQ_TIMER, 10)
```

## 5. Results

| Seed | Result | UVM_ERROR | UVM_FATAL | UVM_WARNING | Checks | Log |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | PASS | 0 | 0 | 0 | 31 | log/tc_demo_003_01/seed_1.log |
| 2 | PASS | 0 | 0 | 0 | 31 | log/tc_demo_003_01/seed_2.log |
| 3 | PASS | 0 | 0 | 0 | 31 | log/tc_demo_003_01/seed_3.log |

Figures from the log for this requirement and the approved checker ('a_irq'):

```
seed_1  CHECKS_REQ REQ-DEMO-003 a_irq=5 FAILED=0
seed_1  CHECKS_REQ REQ-DEMO-003 test=20 FAILED=0
seed_2  CHECKS_REQ REQ-DEMO-003 a_irq=5 FAILED=0
seed_2  CHECKS_REQ REQ-DEMO-003 test=20 FAILED=0
seed_3  CHECKS_REQ REQ-DEMO-003 a_irq=5 FAILED=0
seed_3  CHECKS_REQ REQ-DEMO-003 test=20 FAILED=0
```

Other requirements that were also checked in this test, see the log: REQ-DEMO-006 status_sub, REQ-DEMO-007 status_sub

## 6. Warnings

None.

## 7. Auditor notes

**View of a model, not evidence.** Only a list of places to look at, not a basis for the decision.

> - line 20: check_irq("REQ-DEMO-003", IRQ_TIMER, 0, 8) | The range is 8 cycles, the requirement says 2. This check would not catch an interrupt that comes late | Verify that the a_irq assertion is in the check counts of the log
> - line 18: check_no_irq(..., period - 4) | The last 4 cycles before DONE are not checked | Look at irq in this range in the waveform
> - line -: what happens if DONE becomes 1 while IRQ_EN is 0 is not tried | The requirement does not say it, not sure | Ask the owner of the requirement

## 8. Checklist

Mark every item that is true with `[x]`. The test is accepted only if all items are marked.

- [x] The expected result comes from the requirement
- [x] The stimulus really creates the condition in the requirement
- [x] The check looks at the right signal or value at the right time
- [x] Boundary and error cases are covered

Reviewer notes: the 2-cycle limit is measured by a_irq, checked in the counters of the log.

<!-- seal: 646156cc7720c43fda98cff1b3d0624df470678fb6a01687218426b7892b9282 -->

## Appendix: test code

```systemverilog
     1	// Test case : tc_demo_003_01
     2	// Req       : REQ-DEMO-003
     3	// VP test   : Timer interrupt
     4	class tc_demo_003_01 extends generated_base_test;
     5	  `uvm_component_utils(tc_demo_003_01)
     6	
     7	  function new(string name = "tc_demo_003_01", uvm_component parent = null);
     8	    super.new(name, parent);
     9	  endfunction
    10	
    11	  virtual task scenario();
    12	    int period;
    13	    repeat (5) begin
    14	      period = $urandom_range(40, 8);
    15	      bus_write(ADDR_PERIOD, data_t'(period));
    16	      bus_write(ADDR_CTRL, BIT_EN | BIT_IRQ_EN);
    17	      // No interrupt while DONE is 0
    18	      check_no_irq("REQ-DEMO-003", IRQ_TIMER, period - 4);
    19	      // The a_irq assertion measures the 2-cycle limit between DONE and irq
    20	      check_irq("REQ-DEMO-003", IRQ_TIMER, 0, 8);
    21	      check_reg("REQ-DEMO-003", ADDR_STATUS, BIT_DONE);
    22	      // Clear it, the interrupt must go away
    23	      bus_write(ADDR_STATUS, BIT_DONE);
    24	      wait_cycles(3);
    25	      check_no_irq("REQ-DEMO-003", IRQ_TIMER, 10);
    26	    end
    27	  endtask
    28	endclass
```

## Decision

ACCEPTED: A. Engineer, 2026-12-29 16:38:48
DV_END_OF_FILE
put 'example_project/Makefile' 5d1aaa08f771e4e7fe9f92712b3a009d8cad43fbb70873e9b9c38e2b4b6f0dc3 <<'DV_END_OF_FILE'
# Made-up project with the same interface as "make sim_debug" in a real project.
#   make sim_debug                        -> compile only
#   make sim_debug TEST_NAME=x SEED=1     -> compile and run
# SIM=questa is the default. SIM=verilator is for trying the flow without Questa.
SIM       ?= questa
TEST_NAME ?=
SEED      ?= 1
OUT       ?= build

INC  = tb tb/dv_common prompt tests
SRC  = tb/dv_common/dv_common_pkg.sv tb/demo_if.sv tb/demo_pkg.sv tb/generated_test_pkg.sv \
       rtl/demo_timer.sv rtl/demo_status_tx.sv tb/demo_sva.sv tb/tb_top.sv

.PHONY: sim_debug compile_questa run_questa compile_verilator run_verilator clean

ifeq ($(strip $(TEST_NAME)),)
sim_debug: compile_$(SIM)
else
sim_debug: run_$(SIM)
endif

compile_questa:
	@mkdir -p $(OUT)
	@test -d $(OUT)/work || vlib $(OUT)/work
	vlog -sv -timescale 1ns/1ps -work $(OUT)/work $(addprefix +incdir+,$(INC)) $(SRC)

run_questa: compile_questa
	vsim -c -lib $(OUT)/work tb_top +UVM_TESTNAME=$(TEST_NAME) -sv_seed $(SEED) -onfinish exit \
	  -do "run -all; quit -f"

# Verilator: VERILATOR and UVM_HOME come from the environment
VERILATOR ?= verilator
UVM_HOME  ?= $(HOME)/uvm
VFLAGS = --binary --timing --timescale 1ns/1ps --assert -j 0 --top-module tb_top --Mdir $(OUT)/obj -o sim \
         -Wno-lint -Wno-style -Wno-fatal --vpi +define+UVM_HDL_NO_DPI -CFLAGS "-O0 -DVL_DEBUG=0" -MAKEFLAGS "OPT_FAST=-O0 OPT_SLOW=-O0 OPT_GLOBAL=-O0" \
         +incdir+$(UVM_HOME)/src $(addprefix +incdir+,$(INC)) $(UVM_HOME)/src/uvm_pkg.sv $(SRC) $(UVM_HOME)/src/dpi/uvm_dpi.cc

compile_verilator:
	@mkdir -p $(OUT)
	$(VERILATOR) $(VFLAGS)

run_verilator: compile_verilator
	$(OUT)/obj/sim +UVM_TESTNAME=$(TEST_NAME) +verilator+seed+$(SEED)

clean:
	rm -rf $(OUT)
DV_END_OF_FILE
put 'example_project/checker_tests/draft/status_sub.cases' 2116163ca6096df683f5b9ab60cbbd31bba3209308f83fc3c890b3b4209953fb <<'DV_END_OF_FILE'
checker: subscriber status_sub
requirements: REQ-DEMO-006 REQ-DEMO-007

case: right packets, period just inside both limits
req: REQ-DEMO-006
expect: quiet
why: 2 us +/-5 % is 1.9 us to 2.1 us
packet: A5 01 3C E2 | after 2.09 us | lasts 0.15 us
packet: A5 01 3C E2 | after 2.09 us | lasts 0.15 us
packet: A5 01 3C E2 | after 1.91 us | lasts 0.19 us

case: period just above the upper limit
req: REQ-DEMO-006
expect: error
why: 2.11 us is more than 2.1 us
packet: A5 01 3C E2 | after 2.09 us | lasts 0.15 us
packet: A5 01 3C E2 | after 2.11 us | lasts 0.15 us
packet: A5 01 3C E2 | after 1.91 us | lasts 0.19 us

case: period just below the lower limit
req: REQ-DEMO-006
expect: error
why: 1.89 us is less than 1.9 us
packet: A5 01 3C E2 | after 2.09 us | lasts 0.15 us
packet: A5 01 3C E2 | after 2.09 us | lasts 0.15 us
packet: A5 01 3C E2 | after 1.89 us | lasts 0.19 us

case: first packet too late
req: REQ-DEMO-006
expect: error
why: it shall start within 2.1 us after the end of reset
packet: A5 01 3C E2 | after 2.12 us | lasts 0.15 us
packet: A5 01 3C E2 | after 2.09 us | lasts 0.15 us
packet: A5 01 3C E2 | after 1.91 us | lasts 0.19 us

case: third byte wrong
req: REQ-DEMO-006
expect: error
why: the packet is constant
packet: A5 01 3D E2 | after 2.09 us | lasts 0.15 us
packet: A5 01 3C E2 | after 2.09 us | lasts 0.15 us
packet: A5 01 3C E2 | after 1.91 us | lasts 0.19 us

case: packet stops coming
req: REQ-DEMO-006
expect: error
why: it has to come every 2 us
packet: A5 01 3C E2 | after 2.09 us | lasts 0.15 us
packet: A5 01 3C E2 | after 2.09 us | lasts 0.15 us
wait: 10 us

case: short packet
req: REQ-DEMO-007
expect: quiet
packet: A5 01 3C E2 | after 2.0 us | lasts 195 ns

case: packet too long
req: REQ-DEMO-007
expect: error
why: at most 200 ns
packet: A5 01 3C E2 | after 2.0 us | lasts 210 ns
DV_END_OF_FILE
put 'example_project/checker_tests/draft/timer_sb.cases' fc40c2d14eaaafc702e693cb8d85c42e7bf27ed1b51c1539de26a148a6e0e9b7 <<'DV_END_OF_FILE'
checker: scoreboard timer_sb
requirements: REQ-DEMO-001 REQ-DEMO-004

case: PERIOD reads back what was written
req: REQ-DEMO-001
expect: quiet
write: ADDR_PERIOD = 0x1234
read: ADDR_PERIOD = 0x1234

case: PERIOD reads back another value
req: REQ-DEMO-001
expect: error
why: bits [15:0] are readable and writable
write: ADDR_PERIOD = 0x1234
read: ADDR_PERIOD = 0x1235

case: bits [31:16] read zero
req: REQ-DEMO-001
expect: quiet
write: ADDR_PERIOD = 0xABCD1234
read: ADDR_PERIOD = 0x1234

case: bits [31:16] keep the written value
req: REQ-DEMO-001
expect: error
why: bits [31:16] shall always read 0
write: ADDR_PERIOD = 0xABCD1234
read: ADDR_PERIOD = 0xABCD1234

case: a reset clears PERIOD
req: REQ-DEMO-001
expect: quiet
write: ADDR_PERIOD = 0x55
reset:
read: ADDR_PERIOD = 0x0

case: PERIOD keeps its value after a reset
req: REQ-DEMO-001
expect: error
why: it shall be 0 after reset
write: ADDR_PERIOD = 0x55
reset:
read: ADDR_PERIOD = 0x55

case: undefined address gives an error response
req: REQ-DEMO-004
expect: quiet
read: 0x40 = 0x0 | error

case: undefined address answers with ok
req: REQ-DEMO-004
expect: error
why: an access to another address shall return an error response
read: 0x40 = 0x0
DV_END_OF_FILE
put 'example_project/prompt/constants.svh' 68ec0f32331ff2fc6167173045c443a99c976cb73c27c69efb0f0c73358ee4b4 <<'DV_END_OF_FILE'
// MADE-UP register map. In a real project this file comes from the register document (/reg-map), not from the RTL.
localparam addr_t ADDR_CTRL   = 32'h0;   // [0] EN, [1] IRQ_EN
localparam addr_t ADDR_PERIOD = 32'h4;   // [15:0] number of clock cycles
localparam addr_t ADDR_STATUS = 32'h8;   // [0] DONE, write 1 to clear
localparam addr_t ADDR_COUNT  = 32'hC;   // [15:0] read only
localparam data_t BIT_EN      = 32'h1;
localparam data_t BIT_IRQ_EN  = 32'h2;
localparam data_t BIT_DONE    = 32'h1;
localparam int    IRQ_TIMER   = 0;
DV_END_OF_FILE
put 'example_project/rs.csv' 811acac7d02d8861be874835c90a67cdf7a8f19a7f60ae29ff4b1bf08f004b71 <<'DV_END_OF_FILE'
Demo timer, requirement specification (made-up);;;
;;;
ID;Text;DAL;Method
;1. Interfaces;;
;clk: clock input, 100 MHz;;
;irq: output, 1 = interrupt request to the processor;;
;status interface: serial output, sends a constant packet;;
;2. Registers;;
;CTRL: address 0x0, bit 0 = EN, bit 1 = IRQ_EN;;
;PERIOD: address 0x4, bits [15:0] = number of clock cycles;;
;STATUS: address 0x8, bit 0 = DONE, writing 1 clears it;;
;COUNT: address 0xC, bits [15:0] = counter, read only;;
;3. Timer;;
REQ-DEMO-001;Bits [15:0] of the PERIOD register shall be readable and writable, and shall be 0 after reset. Bits [31:16] shall always read 0.;A;Test
REQ-DEMO-002;When CTRL.EN is written from 0 to 1, STATUS.DONE shall become 1 after the number of clock cycles in the PERIOD register.;A;Test
REQ-DEMO-003;"When CTRL.IRQ_EN is 1 and STATUS.DONE becomes 1, the irq output shall become 1 within 2 clock cycles.
While STATUS.DONE is 0, the irq output shall be 0.";A;Test
REQ-DEMO-004;An access to an address other than the defined register addresses (0x0, 0x4, 0x8, 0xC) shall return an error response and shall not change the content of any register.;B;Test
;4. Status interface;;
REQ-DEMO-006;The status interface shall send the constant packet A5 01 3C E2 with a period of 2 us (+/-5%). The first packet shall start within 2.1 us after the end of reset.;A;Test
REQ-DEMO-007;The time between the start of the first byte and the last byte of the status packet shall be at most 200 ns.;A;Test
;5. Other;;
REQ-DEMO-008;The CTRL.IRQ_EN bit shall be readable and writable, and shall be 0 after reset.;B;Test
REQ-DEMO-005;The timer shall expire in a reasonable time.;C;Test
REQ-DEMO-009;The design shall use at most 60% of the logic cells of the FPGA.;C;Analysis
DV_END_OF_FILE
put 'example_project/rtl/demo_status_tx.sv' 3be3158caa578413c44b5e60a43c9df78ec058c643ab6af0acec338d9f5ecd80 <<'DV_END_OF_FILE'
// MADE-UP design: sends the constant packet A5 01 3C E2 every PERIOD cycles (4 cycles per byte).
module demo_status_tx #(
  parameter int PERIOD = 200
) (
  input  logic       clk,
  input  logic       rst_n,
  output logic       st_valid,
  output logic [7:0] st_data,
  output logic       st_last
);
  logic [15:0] count_q;
  logic [3:0]  beat;

  assign beat = count_q[5:2];

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      count_q  <= 16'h0;
      st_valid <= 1'b0;
      st_data  <= 8'h0;
      st_last  <= 1'b0;
    end else begin
      count_q  <= (count_q == 16'(PERIOD - 1)) ? 16'h0 : count_q + 16'h1;
      st_valid <= (count_q < 16'd16) && (count_q[1:0] == 2'd0);
      st_last  <= (count_q == 16'd12);
      case (beat)
        4'd0:    st_data <= 8'hA5;
        4'd1:    st_data <= 8'h01;
        4'd2:    st_data <= 8'h3C;
        default: st_data <= 8'hE2;
      endcase
    end
  end
endmodule
DV_END_OF_FILE
put 'example_project/rtl/demo_timer.sv' 104adac59059522fb64fa81e89d2d4415c97457ccb70eb5660ee97e3505c8eae <<'DV_END_OF_FILE'
// MADE-UP design, only for trying the flow. Not taken from a real project.
module demo_timer (
  input  logic        clk,
  input  logic        rst_n,
  input  logic        sel,
  input  logic        wr,
  input  logic [31:0] addr,
  input  logic [31:0] wdata,
  output logic        ready,
  output logic [31:0] rdata,
  output logic        err,
  output logic        irq
);
  logic        en_q, ie_q, done_q;
  logic [15:0] period_q, count_q;
  logic        addr_ok;

  assign addr_ok = (addr inside {32'h0, 32'h4, 32'h8, 32'hC});

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      en_q     <= 1'b0;
      ie_q     <= 1'b0;
      done_q   <= 1'b0;
      period_q <= 16'h0;
      count_q  <= 16'h0;
      ready    <= 1'b0;
      rdata    <= 32'h0;
      err      <= 1'b0;
      irq      <= 1'b0;
    end else begin
      ready <= sel & ~ready;
      err   <= sel & ~ready & ~addr_ok;
      if (sel && !ready && !wr) begin
        case (addr)
          32'h0:   rdata <= {30'h0, ie_q, en_q};
          32'h4:   rdata <= {16'h0, period_q};
          32'h8:   rdata <= {31'h0, done_q};
          32'hC:   rdata <= {16'h0, count_q};
          default: rdata <= 32'h0;
        endcase
      end
      if (en_q) begin
        if (count_q == period_q - 16'h1) begin
          done_q <= 1'b1;
          en_q   <= 1'b0;
        end else begin
          count_q <= count_q + 16'h1;
        end
      end
      if (sel && !ready && wr) begin
        case (addr)
          32'h0: begin
            {ie_q, en_q} <= wdata[1:0];
            count_q      <= 16'h0;
          end
          32'h4:   period_q <= wdata[15:0];
          32'h8:   if (wdata[0]) done_q <= 1'b0;
          default: ;
        endcase
      end
      irq <= done_q & ie_q;
    end
  end
endmodule
DV_END_OF_FILE
put 'example_project/tb/demo_env.svh' 8529317602058dc918cab05dd833742b30e85e9e9b20e9e423c56c2811ed5695 <<'DV_END_OF_FILE'
// EXAMPLE adapter: only convert() is written.
class demo_adapter extends bus_txn_adapter #(demo_vip_txn);
  `uvm_component_utils(demo_adapter)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  virtual function bus_txn convert(demo_vip_txn t);
    bus_txn b;
    b = bus_txn::type_id::create("b");
    b.dir  = t.is_write ? BUS_WRITE : BUS_READ;
    b.addr = t.address;
    b.data = t.payload;
    b.resp = t.error ? RESP_ERR : RESP_OK;
    return b;
  endfunction
endclass

// EXAMPLE packet adapter: content and time from the functions of the VIP.
class demo_packet_adapter extends packet_adapter #(demo_packet_vip_txn);
  `uvm_component_utils(demo_packet_adapter)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  virtual function packet_txn convert(demo_packet_vip_txn t);
    packet_txn p;
    p = packet_txn::type_id::create("p");
    foreach (t.payload[i]) p.data.push_back(word_t'(t.payload[i]));
    p.set_times(t.get_start_time(), t.get_end_time(), vip_unit_ps);
    return p;
  endfunction
endclass

// EXAMPLE constant-packet subscriber: only setup() is written, values from the requirements.
class demo_status_subscriber extends base_packet_subscriber;
  `uvm_component_utils(demo_status_subscriber)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  virtual function void setup();
    word_t constant_packet[$];
    constant_packet = {32'hA5, 32'h01, 32'h3C, 32'hE2};
    add_packet("REQ-DEMO-006", constant_packet);
    period_us("REQ-DEMO-006", 1.9, 2.1);
    first_packet_us("REQ-DEMO-006", 2.1);
    duration_us("REQ-DEMO-007", 0.0, 0.2);
  endfunction
endclass

// EXAMPLE scoreboard: only predict() and the state of the model are written.
// Time-dependent registers (STATUS, COUNT) are not predicted here; checks in the test and SVA cover them.
class demo_scoreboard extends base_scoreboard;
  `uvm_component_utils(demo_scoreboard)
  data_t period_m;
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  virtual function void model_reset();
    period_m = '0;                                                                  // REQ-DEMO-001
  endfunction
  virtual function void predict(bus_txn t);
    if (!(t.addr inside {ADDR_CTRL, ADDR_PERIOD, ADDR_STATUS, ADDR_COUNT})) begin
      expect_access("REQ-DEMO-004", t, t.data, RESP_ERR);                           // undefined address: error response
      return;
    end
    if (t.addr == ADDR_PERIOD) begin
      if (t.dir == BUS_WRITE) period_m = t.data & 32'h0000_FFFF;
      else                    expect_access("REQ-DEMO-001", t, period_m);
    end
  endfunction
endclass

class demo_env extends uvm_env;
  `uvm_component_utils(demo_env)
  uvm_sequencer #(demo_vip_txn) sqr;
  demo_vip_driver               drv;
  demo_vip_monitor              mon;
  demo_adapter                  adapter;
  demo_scoreboard               timer_sb;
  demo_packet_monitor           packet_mon;
  demo_packet_adapter           packet_adp;
  demo_status_subscriber        status_sub;
  virtual demo_if               vif;
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(virtual demo_if)::get(this, "", "vif", vif)) `uvm_fatal("DEMO_ENV", "vif is not set")
    sqr        = new("sqr", this);
    drv        = demo_vip_driver::type_id::create("drv", this);
    mon        = demo_vip_monitor::type_id::create("mon", this);
    adapter    = demo_adapter::type_id::create("adapter", this);
    timer_sb   = demo_scoreboard::type_id::create("timer_sb", this);
    packet_mon = demo_packet_monitor::type_id::create("packet_mon", this);
    packet_adp = demo_packet_adapter::type_id::create("packet_adp", this);
    status_sub = demo_status_subscriber::type_id::create("status_sub", this);
  endfunction
  virtual function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    drv.vif = vif;
    mon.vif = vif;
    drv.seq_item_port.connect(sqr.seq_item_export);
    mon.ap.connect(adapter.analysis_export);
    adapter.ap.connect(timer_sb.bus_imp);
    timer_sb.model_reset();
    packet_mon.vif = vif;
    packet_mon.ap.connect(packet_adp.analysis_export);
    packet_adp.ap.connect(status_sub.analysis_export);
  endfunction
endclass

// Base test of the project (a real project already has one).
class demo_base_test extends uvm_test;
  `uvm_component_utils(demo_base_test)
  demo_env env;
  function new(string name = "demo_base_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    env = demo_env::type_id::create("env", this);
  endfunction
endclass
DV_END_OF_FILE
put 'example_project/tb/demo_if.sv' c9ba7aefbe9423bc36c2e22e81fa5a62a24ecca5c0369d9f35b35c155cbc8d02 <<'DV_END_OF_FILE'
interface demo_if (input logic clk);
  logic        rst_n;
  logic        sel;
  logic        wr;
  logic [31:0] addr;
  logic [31:0] wdata;
  logic        ready;
  logic [31:0] rdata;
  logic        err;
  logic        irq;
  logic        st_valid;
  logic [7:0]  st_data;
  logic        st_last;
endinterface
DV_END_OF_FILE
put 'example_project/tb/demo_pkg.sv' 0a7522303cb6d462471cd98d5e0b0e84f2870a8bd35b9d08738eb5194a174974 <<'DV_END_OF_FILE'
package demo_pkg;
  timeunit 1ns;
  timeprecision 1ps;
  import uvm_pkg::*;
  import dv_common_pkg::*;
  `include "uvm_macros.svh"
  `include "constants.svh"
  `include "demo_vip.svh"
  `include "demo_env.svh"
endpackage
DV_END_OF_FILE
put 'example_project/tb/demo_sva.sv' 7b55a0f0d5aafeeba4d72656d27496e8636c66f71ebeda35d5193664fb4c44a2 <<'DV_END_OF_FILE'
// EXAMPLE SVA checker: REQ-DEMO-003, irq within 2 clock cycles.
module demo_sva (input logic clk, input logic rst_n, input logic done, input logic ie, input logic irq);
  import dv_common_pkg::*;
  property p_irq;
    @(posedge clk) disable iff (!rst_n) $rose(done && ie) |-> ##[0:2] irq;
  endproperty
  a_check: assert property (p_irq) else dv_counter::sva_fail("REQ-DEMO-003", "a_irq");
  // Counts the moment the condition really occurs, so a vacuous pass is not counted as a check
  always @(posedge clk) if (rst_n && $rose(done && ie)) dv_counter::add("REQ-DEMO-003", 1'b1, "a_irq");
endmodule
DV_END_OF_FILE
put 'example_project/tb/demo_vip.svh' 8e545a7237a629e411a69ecf46367f16b9545e8cd0ed9d4d0c5fc20b40ee47b2 <<'DV_END_OF_FILE'
// Small bus model that stands in for the VIP. Its transaction type differs from bus_txn on purpose, to exercise the adapter.
class demo_vip_txn extends uvm_sequence_item;
  bit          is_write;
  logic [31:0] address;
  logic [31:0] payload;
  logic        error;
  `uvm_object_utils(demo_vip_txn)
  function new(string name = "demo_vip_txn");
    super.new(name);
  endfunction
endclass

class demo_vip_driver extends uvm_driver #(demo_vip_txn);
  `uvm_component_utils(demo_vip_driver)
  virtual demo_if vif;
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  virtual task run_phase(uvm_phase phase);
    vif.sel <= 1'b0;
    forever begin
      seq_item_port.get_next_item(req);
      @(posedge vif.clk);
      vif.sel   <= 1'b1;
      vif.wr    <= req.is_write;
      vif.addr  <= req.address;
      vif.wdata <= req.payload;
      do @(posedge vif.clk); while (vif.ready !== 1'b1);
      if (!req.is_write) req.payload = vif.rdata;
      req.error = vif.err;
      vif.sel <= 1'b0;
      seq_item_port.item_done();
    end
  endtask
endclass

class demo_vip_monitor extends uvm_monitor;
  `uvm_component_utils(demo_vip_monitor)
  virtual demo_if vif;
  uvm_analysis_port #(demo_vip_txn) ap;
  function new(string name, uvm_component parent);
    super.new(name, parent);
    ap = new("ap", this);
  endfunction
  virtual task run_phase(uvm_phase phase);
    demo_vip_txn t;
    forever begin
      @(posedge vif.clk);
      if (vif.rst_n === 1'b1 && vif.sel === 1'b1 && vif.ready === 1'b1) begin
        t = demo_vip_txn::type_id::create("t");
        t.is_write = vif.wr;
        t.address  = vif.addr;
        t.payload  = vif.wr ? vif.wdata : vif.rdata;
        t.error    = vif.err;
        ap.write(t);
      end
    end
  endtask
endclass

class demo_vip_seq extends uvm_sequence #(demo_vip_txn);
  `uvm_object_utils(demo_vip_seq)
  bit          is_write;
  logic [31:0] address;
  logic [31:0] payload;
  logic        error;
  function new(string name = "demo_vip_seq");
    super.new(name);
  endfunction
  virtual task body();
    req = demo_vip_txn::type_id::create("req");
    start_item(req);
    req.is_write = is_write;
    req.address  = address;
    req.payload  = payload;
    finish_item(req);
    payload = req.payload;
    error   = req.error;
  endtask
endclass

// Monitor that stands in for the VIP of a packet interface. Like a real VIP, it gives the start and end of a packet
// through functions, in the time unit of its own package.
class demo_packet_vip_txn extends uvm_sequence_item;
  byte unsigned payload[$];
  local time    m_start;
  local time    m_end;
  `uvm_object_utils(demo_packet_vip_txn)
  function new(string name = "demo_packet_vip_txn");
    super.new(name);
  endfunction
  function void started();
    m_start = $time;
  endfunction
  function void ended();
    m_end = $time;
  endfunction
  function time get_start_time();
    return m_start;
  endfunction
  function time get_end_time();
    return m_end;
  endfunction
endclass

class demo_packet_monitor extends uvm_monitor;
  `uvm_component_utils(demo_packet_monitor)
  virtual demo_if vif;
  uvm_analysis_port #(demo_packet_vip_txn) ap;
  function new(string name, uvm_component parent);
    super.new(name, parent);
    ap = new("ap", this);
  endfunction
  virtual task run_phase(uvm_phase phase);
    demo_packet_vip_txn t;
    forever begin
      @(posedge vif.clk);
      if (vif.rst_n !== 1'b1) begin
        t = null;
      end else if (vif.st_valid === 1'b1) begin
        if (t == null) begin
          t = demo_packet_vip_txn::type_id::create("t");
          t.started();
        end
        t.payload.push_back(vif.st_data);
        if (vif.st_last === 1'b1) begin
          t.ended();
          ap.write(t);
          t = null;
        end
      end
    end
  endtask
endclass
DV_END_OF_FILE
put 'example_project/tb/generated_base_test.svh' 75df8fb4113d9c683044a27316aeaf111bf0a5a40fa4e5d06b49cf6a6d1e9019 <<'DV_END_OF_FILE'
// Primitives of the example project. In a real project they start a VIP sequence.
class generated_base_test extends dv_test_api;
  `uvm_component_utils(generated_base_test)

  function new(string name = "generated_base_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  protected virtual task prim_ready();
    prim_reset(5);
  endtask

  protected virtual task prim_reset(int cycles);
    env.vif.rst_n <= 1'b0;
    env.timer_sb.on_reset();
    repeat (cycles) @(posedge env.vif.clk);
    env.vif.rst_n <= 1'b1;
    @(posedge env.vif.clk);
  endtask

  protected virtual task prim_wait(int cycles);
    repeat (cycles) @(posedge env.vif.clk);
  endtask

  protected virtual task prim_write(addr_t addr, data_t data, output bus_resp_e resp);
    demo_vip_seq s;
    s = demo_vip_seq::type_id::create("s");
    s.is_write = 1'b1;
    s.address  = addr;
    s.payload  = data;
    s.start(env.sqr);
    resp = s.error ? RESP_ERR : RESP_OK;
  endtask

  protected virtual task prim_read(addr_t addr, output data_t data, output bus_resp_e resp);
    demo_vip_seq s;
    s = demo_vip_seq::type_id::create("s");
    s.is_write = 1'b0;
    s.address  = addr;
    s.start(env.sqr);
    data = s.payload;
    resp = s.error ? RESP_ERR : RESP_OK;
  endtask

  protected virtual task prim_error(bus_err_e kind, addr_t addr, data_t data, output bus_resp_e resp);
    case (kind)
      ERR_ADDR: prim_write(addr, data, resp);
      default:  prim_missing($sformatf("prim_error(%s)", kind.name()));
    endcase
  endtask

  protected virtual task prim_irq(int idx, output logic level);
    level = env.vif.irq;
  endtask
endclass
DV_END_OF_FILE
put 'example_project/tb/generated_test_pkg.sv' b07f0a4a694eb077ed2ef2c10d6112a4937e1528bedf077a729706493efbbe96 <<'DV_END_OF_FILE'
package generated_test_pkg;
  timeunit 1ns;
  timeprecision 1ps;
  import uvm_pkg::*;
  import dv_common_pkg::*;
  import demo_pkg::*;
  `include "uvm_macros.svh"
  typedef demo_base_test dv_parent_test;
  `include "dv_test_api.svh"
  `include "generated_base_test.svh"
  `include "generated_list.svh"
endpackage
DV_END_OF_FILE
put 'example_project/tb/tb_top.sv' bc53753aebabf9b327cb68e3155ab0466da269d86c8bca23e1f8e34376d3e80d <<'DV_END_OF_FILE'
module tb_top;
  timeunit 1ns;
  timeprecision 1ps;
  import uvm_pkg::*;
  import generated_test_pkg::*;

  logic clk = 1'b0;
  always #5 clk = ~clk;

  demo_if vif (.clk(clk));

  demo_timer dut (
    .clk(clk), .rst_n(vif.rst_n), .sel(vif.sel), .wr(vif.wr), .addr(vif.addr), .wdata(vif.wdata),
    .ready(vif.ready), .rdata(vif.rdata), .err(vif.err), .irq(vif.irq)
  );

  demo_status_tx status_tx (
    .clk(clk), .rst_n(vif.rst_n), .st_valid(vif.st_valid), .st_data(vif.st_data), .st_last(vif.st_last)
  );

  demo_sva sva (.clk(clk), .rst_n(vif.rst_n), .done(dut.done_q), .ie(dut.ie_q), .irq(vif.irq));

  initial begin
    vif.rst_n = 1'b0;
    vif.sel   = 1'b0;
    uvm_config_db#(virtual demo_if)::set(null, "*", "vif", vif);
    run_test();
  end
endmodule
DV_END_OF_FILE
put 'example_project/tc/draft/tc_demo_001_01.yaml' 3c50b85962a5e63aeea6ec64f2b62eca2b0e499a852698f3a1bda5a99cfac872 <<'DV_END_OF_FILE'
req: REQ-DEMO-001
req_text: |
  Bits [15:0] of the PERIOD register shall be readable and writable, and shall be 0 after reset. Bits [31:16] shall always read 0.
vp_test: 'Register access'
stimulus: |
  1. Read PERIOD after reset.
  2. Write 0, 0x0000FFFF, 0xFFFFFFFF and 10 random 32-bit values to PERIOD, and read it after each write.
  3. Apply reset while PERIOD is not 0, and read it again.
expected: |
  - PERIOD reads 0x00000000 after reset.
  - On every read, bits [15:0] equal bits [15:0] of the last written value and bits [31:16] are 0.
checker: in_test
example: example_irq_timing
open_questions: ''
approved_by: ''
approval_date: ''
reject_note: ''
DV_END_OF_FILE
put 'example_project/tc/draft/tc_demo_001_02.yaml' 3c3bd582543a431837749d903deb052e3168182fd9a4a0b9b6f15859f65ea6f8 <<'DV_END_OF_FILE'
# WRONG ON PURPOSE: the expected result contradicts the requirement (bits [31:16] shall read 0). For trying the failure analysis and the reject flow.
req: REQ-DEMO-001
req_text: |
  Bits [15:0] of the PERIOD register shall be readable and writable, and shall be 0 after reset. Bits [31:16] shall always read 0.
vp_test: 'Register access'
stimulus: |
  1. Write 0x12345678 to PERIOD and read it.
expected: |
  - PERIOD reads 0x12345678.
checker: in_test
example: example_irq_timing
open_questions: ''
approved_by: ''
approval_date: ''
reject_note: ''
DV_END_OF_FILE
put 'example_project/tc/draft/tc_demo_003_01.yaml' 8c5b9c0ae154778c695f51480c9062c80dbca2afa4b08acdd16832c9785e89f0 <<'DV_END_OF_FILE'
req: REQ-DEMO-003
req_text: |
  When CTRL.IRQ_EN is 1 and STATUS.DONE becomes 1, the irq output shall become 1 within 2 clock cycles.
  While STATUS.DONE is 0, the irq output shall be 0.
vp_test: 'Timer interrupt'
stimulus: |
  1. Write a random value between 8 and 40 to PERIOD.
  2. Write EN=1, IRQ_EN=1 to CTRL.
  3. Wait until the counter expires.
  4. Write 1 to STATUS.DONE to clear it. Repeat the steps 5 times.
expected: |
  - irq is 0 while DONE is 0.
  - irq becomes 1 within 2 clock cycles after DONE becomes 1.
  - irq is 0 again after DONE is cleared.
checker: sva a_irq
example: example_irq_timing
open_questions: ''
approved_by: ''
approval_date: ''
reject_note: ''
DV_END_OF_FILE
put 'example_project/tc/draft/tc_demo_004_01.yaml' 123e82549f7c1e42b35abae695678b615cc2f53fe10bbe3b006c54c4cd253557 <<'DV_END_OF_FILE'
req: REQ-DEMO-004
req_text: |
  An access to an address other than the defined register addresses (0x0, 0x4, 0x8, 0xC) shall return an error response and shall not change the content of any register.
vp_test: 'NEW Address error'
stimulus: |
  1. Write a random value to PERIOD.
  2. Write to undefined addresses (0x10, 0xFFFFFFFC and 5 random addresses).
  3. Read PERIOD and CTRL after each illegal access.
expected: |
  - Every access to an undefined address returns an error response.
  - PERIOD keeps the last written value and CTRL stays 0.
checker: scoreboard timer_sb
example: example_irq_timing
open_questions: ''
approved_by: ''
approval_date: ''
reject_note: ''
DV_END_OF_FILE
put 'example_project/tc/draft/tc_demo_006_01.yaml' 1e9194c687f4f7c4b17f8b2cf9eccbb1164dce2e4f5ed78bf1ffa7bc0f5ffaf1 <<'DV_END_OF_FILE'
req: REQ-DEMO-006
req_text: |
  The status interface shall send the constant packet A5 01 3C E2 with a period of 2 us (+/-5%). The first packet shall start within 2.1 us after the end of reset.
vp_test: 'Status packet'
stimulus: |
  1. Wait for 10 packets after reset.
  2. Wait for 10 more packets while there is register traffic (random writes and reads of PERIOD).
  3. Apply a reset of random length while packets flow, then wait for 10 packets.
expected: |
  - The content of every packet is A5 01 3C E2.
  - The time from the start of one packet to the start of the next is between 1.9 us and 2.1 us.
  - After every reset the first packet starts within 2.1 us.
checker: subscriber status_sub
example: example_constant_packet
open_questions: ''
approved_by: ''
approval_date: ''
reject_note: ''
DV_END_OF_FILE
put 'example_project/vp.csv' e910281661e2f4987441ff1e874f94509f22a092bc3385e3ce7e517b619b626e <<'DV_END_OF_FILE'
Demo timer, verification procedure (made-up);;;;
Test;Requirement;Steps;Expected result;Text of the requirement
1. Register tests;;;;
Register defaults;REQ-DEMO-001;"1. Apply reset.
2. Read PERIOD.";PERIOD reads 0x0;Bits [15:0] of the PERIOD register shall be readable and writable, and shall be 0 after reset. Bits [31:16] shall always read 0.
;REQ-DEMO-008;3. Read CTRL.;IRQ_EN reads 0;
Register access;REQ-DEMO-001, 008;Write random values to PERIOD and IRQ_EN and read them back.;The written values are read;
2. Timer tests;;;;
Timer expiry;REQ-DEMO-002;"1. Write 100 to PERIOD.
2. Write EN=1.
3. Wait for DONE.";DONE becomes 1;
Timer interrupt;REQ_DEMO_003;"1. Write IRQ_EN=1 and EN=1.
2. Wait for irq.";irq becomes 1 within 3 clock cycles;When CTRL.IRQ_EN is 1 and STATUS.DONE becomes 1, the irq output shall become 1 within 3 clock cycles. While STATUS.DONE is 0, the irq output shall be 0.
Status packet;REQ-DEMO-060;Wait for 10 packets.;Every packet is A5 01 3C E2;
Power-up;;Apply the clock and the reset.;The design starts;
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
put 'opencode.example.json' 4fe0bd040bd736f2d7023ea3495df3dd70a1f9385824b8d53e63343b83005194 <<'DV_END_OF_FILE'
{
  "$schema": "https://opencode.ai/config.json",
  "model": "local/deepseek",
  "default_agent": "drafter",
  "providers": {
    "local": {
      "name": "Local DeepSeek",
      "package": "@opencode/ai/providers/openai-compatible",
      "settings": {
        "baseURL": "http://MODEL-SERVER:8000/v1",
        "apiKey": "{env:DEEPSEEK_KEY}"
      },
      "models": {
        "deepseek": {
          "modelID": "MODEL-NAME-ON-THE-SERVER",
          "name": "DeepSeek (local)",
          "capabilities": { "tools": true },
          "limit": { "context": 65536, "output": 8192 }
        }
      }
    }
  },
  "share": "disabled",
  "update": "disable",
  "policies": [
    { "action": "provider.use", "resource": "*", "effect": "deny" },
    { "action": "provider.use", "resource": "local", "effect": "allow" },
    { "action": "websearch.use", "resource": "*", "effect": "deny" }
  ]
}
DV_END_OF_FILE
put 'packet.sh' c604fd2faf95e907609f6dc2d5762e5942de9931f7952b5b287b056322a1d995 <<'DV_END_OF_FILE'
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
DV_END_OF_FILE
put 'prompt/constants.template.svh' 45488730e8ad84f0736653959c0385a32b32bbe6d29d31e5f016056c6600d2ca <<'DV_END_OF_FILE'
// TEMPLATE. The /reg-map command drafts the full file from the register document: code_drafts/constants.svh.
// Check it, save it as prompt/constants.svh and lock it. It is compiled (+incdir: prompt), and it is also the only
// source of register names for generated tests.
localparam addr_t ADDR_EXAMPLE_CTRL    = 32'h0;   // RW, reset=0x0
localparam data_t BIT_EXAMPLE_CTRL_EN  = 32'h1;   // [0]
localparam int    IRQ_EXAMPLE          = 0;       // interrupt index for check_irq
DV_END_OF_FILE
put 'prompt/convert_template.sh' 694c6a5262c218c3af6383a65835807cf0dde4f3b5d869993591dc0449a70fff <<'DV_END_OF_FILE'
#!/usr/bin/env bash
# convert_<name>.sh <list.csv> <output.csv>: turns an exported list with an unusual layout into the simple form.
# This example: a VP in which the name of the test is only in a heading row, and the steps with their requirement follow below it.
#   RS: ID;Text;<other columns>            one row per requirement; headings and definitions stay as rows with an empty ID
#   VP: Test;Requirement;<other columns>   one row per test and requirement or step; the name of the test is in every row
. "$(dirname "$0")/../tools/common.sh"
[ $# -eq 2 ] || die 'Usage: %s' "$0 <list.csv> <output.csv>"
t=$(mktemp) || exit 1; trap 'rm -f "$t"' EXIT
csv_table "$1" "$t"        # one line per row, cells separated by tabs, a line break inside a cell is \036. Quotes and encoding are done
awk -F'\t' '
  function q(x) { gsub(/"/, "\"\"", x); gsub(/\036/, "\n", x); return "\"" x "\"" }      # a cell for the output
  function left_out(why) { dropped++; print "row " NR " left out: " why > "/dev/stderr" }
  { total++ }
  # ----------------------------------------------------------- change from here
  NR == 1 { print "Test;Requirement;Steps;Expected result"; left_out("header"); next }
  $1 != "" && $2 == "" && $3 == "" { test = $1; left_out("heading, it is the name of the test for the rows below"); next }
  test == "" { left_out("before the first test"); next }
  { print q(test) ";" q($1) ";" q($2) ";" q($3); written++ }
  # ----------------------------------------------------------- to here
  END { printf "rows read: %d, written: %d, left out: %d\n", total, written, dropped > "/dev/stderr" }
' "$t" > "$2"
DV_END_OF_FILE
put 'prompt/example_tc.yaml' 106693e7b3bca97ace9a057fec128ab41d3db459b97c2fdccec5c9ce5308b798 <<'DV_END_OF_FILE'
# Example test case with a made-up requirement. File name: tc_demo_003_01.yaml. Its state is the folder it is in.
# The checker name is the name in the counter lines of the log: the instance name of the scoreboard or subscriber in
# the environment, or the name in the add() call of the SVA.
req: REQ-DEMO-003
req_text: |
  When CTRL.IRQ_EN is 1 and STATUS.DONE becomes 1, the irq output shall become 1 within 2 clock cycles.
  While STATUS.DONE is 0, the irq output shall be 0.
  [RS row 9] CTRL: address 0x0, bit 0 = EN, bit 1 = IRQ_EN
vp_test: 'Timer interrupt'
stimulus: |
  1. Write a random value between 8 and 40 to the PERIOD register.
  2. Write EN=1, IRQ_EN=1 to CTRL (RS row 9).
  3. Wait until the counter expires.
  4. Write 1 to STATUS.DONE to clear it. Repeat the steps 5 times.
expected: |
  - irq is 0 while DONE is 0.
  - irq becomes 1 within 2 clock cycles after DONE becomes 1.
  - irq is 0 again after DONE is cleared.
checker: sva a_irq
example: example_irq_timing
technique: ''
open_questions: |
  - Within how many cycles shall irq become 0 after DONE is cleared? The text gives no limit.
  - VP DIFFERENCE: the VP says irq becomes 1 within 3 clock cycles, the RS says 2.
approved_by: ''
approval_date: ''
reject_note: ''
DV_END_OF_FILE
put 'prompt/tasks.svh' 36f3ab54eb9487f594910753bf0be42309f933a83eae2a18668393e17bdd33c0 <<'DV_END_OF_FILE'
// tasks.svh: ALL tasks that a generated test may use. Not compiled, it is the list of signatures for the model.
// The bodies are in tb/dv_common/dv_test_api.svh. If the two differ, this file is wrong.
// PROJECT: delete the lines whose primitive is not implemented, so that the model does not call them.

// ---------------- STIMULUS (does not check) ----------------
task do_reset(int cycles = 10);                                   // applies reset and releases it
task wait_cycles(int n);                                          // waits n clock cycles
task bus_write(addr_t addr, data_t data);                         // one write
task bus_read(addr_t addr, output data_t data);                   // one read
task send_error(bus_err_e kind, addr_t addr, data_t data = '0);   // illegal access: ERR_ADDR, ERR_SIZE, ERR_PROTOCOL
task wait_irq(int idx, int max_cycles, output bit seen);          // waits for the interrupt, DOES NOT CHECK
task wait_checks(string source, int count, int max_cycles);       // waits until this checker made 'count' new checks, DOES NOT CHECK
function void packets_on(string name);                            // call right after the test itself opened a packet interface (wrote its enable)
function void packets_off(string name);                           // call after the test itself closed a packet interface: later packets are errors
task set_input(string name, data_t value);                        // drives an input that is not on the bus
task get_output(string name, output data_t value);                // reads an output that is not on the bus
function bus_resp_e last_resp();                                  // response of the last bus access: RESP_OK, RESP_ERR

// ---------------- CHECK (the first argument is always the Req ID) ----------------
function void check_eq(string req_id, string what, data_t act, data_t exp);               // act === exp
task check_reg(string req_id, addr_t addr, data_t exp, data_t mask = '1);                 // reads and compares
function void check_resp(string req_id, bus_resp_e exp);                                  // response of the last bus access
task check_irq(string req_id, int idx, int min_cycles, int max_cycles);                   // the interrupt must come in this range
task check_no_irq(string req_id, int idx, int cycles);                                    // no interrupt for this many cycles
task check_output(string req_id, string name, data_t exp, data_t mask = '1);              // output that is not on the bus

// Types: addr_t, data_t (widths in dv_common_pkg). Register addresses and bits: constants.svh
DV_END_OF_FILE
put 'prompt/tc_template.yaml' 42b317815c80166814e9a473891fcc5e6466256cac51c1dc57a156d0f3ff2d03 <<'DV_END_OF_FILE'
# Template of a test case. One file = one test case; a requirement can need several.
# New files go to tc/draft/. A filled example: prompt/example_tc.yaml
#
# File name : tc_<ID>_<nn>.yaml. <ID>: the requirement ID without "REQ-", in small letters; every character other than
#             a-z and 0-9 is written as "_". REQ-DEMO-003 -> tc_demo_003_01.yaml, tc_demo_003_02.yaml, ...
# Format    : UTF-8, no tabs. Every field below exactly once, no other field (technique can be left out, library is added by a script). A field starts in column 1.
#             Text with several lines: "|" after the colon, then lines indented with 2 spaces.
#             A comment is a line of its own that starts with "#", never behind a value.
# Language  : English. Only req_text stays as it is in the requirement list.
# Check     : tools/yaml_check.sh tc/draft/<file>
#
# Field           Filled by    Content
# req             script       requirement ID; several IDs are separated with spaces
# req_text        script       text of the requirement from the RS, word for word. Not written or corrected by a model.
#                              Below it "[RS row 14] text" for each row of the RS that stimulus or expected names
# vp_test         model        name of the test in the VP it belongs to, "NEW <name>" if none fits, '' if there is no VP
# stimulus        model        numbered steps: which register or input, which value
# expected        model        one line per check: which output or register, which value, within which time.
#                              Every line rests on words in req_text. The VP is not a source of the expected result
# checker         model        in_test, or one of: sva <name>, scoreboard <name>, subscriber <name>
# example         model        name of a test in tests/examples without ".svh"; '' if none fits
# technique       model        name of a technique for one of the steps, from tools/technique.sh; '' if none fits. You can write one here, too
# library         script       is the requirement known from earlier projects: entry and differences, or "NEW ..." if nothing is like it.
#                              Only there if LIBRARY is set in settings.sh. Written by tools/library.sh, not by a model or by hand
# open_questions  model        what the text leaves open; '' if there is nothing. No approval while it is filled
# approved_by     approve.sh   '' in a new file
# approval_date   approve.sh   '' in a new file
# reject_note     reject.sh    '' in a new file
req: REQ-XXX-000
req_text: |
  (text of the requirement)
vp_test: ''
stimulus: |
  1. (which register or input, which value)
  2. (next step)
expected: |
  - (which output or register, which value, within which time)
checker: in_test
example: ''
technique: ''
open_questions: |
  - (question to the owner of the requirement)
approved_by: ''
approval_date: ''
reject_note: ''
DV_END_OF_FILE
put 'prompt/technique_template.md' eb2803ebd7a1677c91d38d667f338f5c5a90edf6525a4cde49be83886a768994 <<'DV_END_OF_FILE'
<!--
Format of a technique: a way of doing things that comes back in the testbenches and tests of a team.
File: code_drafts/techniques/<name>.md. The command /learn writes it, tools/technique.sh approve stores it.

- name      small letters, digits and "-", the same as the file name. What it is, not for which interface: packet-end-flag, not uart-thing
- use when  the situation in which it is needed, in the words of a test case or a requirement, NOT the solution. The AI sees only this line and
            the words when it decides whether to open the technique
- words     other words for the same situation, with commas: interfaces, abbreviations, names
- Sections  "## How it works" and "## Traps" always, "## Code: <place>" for each part. Places: interface, subscriber, monitor, scoreboard, sequence, env,
            base test, tasks.svh, test
- Code      as short as possible, from files you have read, with "// source: file:line" above it. What is different for every interface stands in <...>.
            What was not in a file, but is needed, has "// NEW:" and the reason
- test      only calls of tasks. Everything that looks at a signal, waits for an edge or uses a handle goes into a task of the base test, with an upper
            limit for the wait. "tasks.svh" has the line for prompt/tasks.svh
- Language  English, ASCII. No values of one project: no addresses, no limits, no Req IDs
Example: everything below this comment.
-->
name: packet-end-flag
use when: the test has to go on exactly when the last data of a packet has arrived, and the VIP reports single transfers, not whole packets
words: uart, spi, serial, last byte, last data, end of packet, frame complete, message received, wait for packet, done flag

## How it works
1. The subscriber gets one transfer at a time and collects them. It knows from the definition of the packet which one is the last: fixed length, length field or end byte.
2. With the last data it checks the packet, empties the collection and sets the flag `<if>_end` in the interface. The flag is for the testbench only, the DUT does not see it.
3. The test clears the flag, gives the stimulus that makes the DUT send the packet, and waits until the flag is 1. It goes on in the same clock cycle in which the last data came.

## Code: interface
```systemverilog
// source: tb/uart_if.sv:12
logic <if>_end = 1'b0;      // testbench only: set by the subscriber with the last data of a packet, cleared by the test
```

## Code: subscriber
```systemverilog
// source: tb/uart_subscriber.svh:40
virtual function void write(<transfer> t);
  packet.push_back(t.data);
  if (is_last_data()) begin          // from the definition of the packet
    check_packet();
    packet.delete();
    vif.<if>_end = 1'b1;
  end
endfunction

virtual task run_phase(uvm_phase phase);
  forever begin
    @(negedge vif.rst_n);
    packet.delete();                 // half a packet before a reset must not shift the packets after it
    vif.<if>_end = 1'b0;
  end
endtask
```

## Code: base test
```systemverilog
// source: tb/base_test.svh:88
function void clear_<if>_end();
  vif.<if>_end = 1'b0;
endfunction

task wait_<if>_end(int max_cycles);
  fork begin
    fork
      wait (vif.<if>_end === 1'b1);              // the level, not the edge: the packet can be over before the task is called
      repeat (max_cycles) @(posedge vif.clk);
    join_any
    disable fork;
  end join
  if (vif.<if>_end !== 1'b1) `uvm_error(get_full_name(), $sformatf("no end of a packet within %0d cycles", max_cycles))
endtask
```

## Code: tasks.svh
```systemverilog
function void clear_<if>_end();              // call right before the stimulus that makes the DUT send the packet
task wait_<if>_end(int max_cycles);          // waits for the last data of the packet, an error if it does not come. Does not check the content
```

## Code: test
```systemverilog
clear_<if>_end();
bus_write(<ADDR_SEND>, cmd);                 // the stimulus that makes the DUT send the packet
wait_<if>_end(20000);
check_reg("<Req ID>", <ADDR_STATUS>, <BIT_SENT>);      // what the requirement says about the moment after the packet
```

## Traps
- The flag is not cleared: it is still 1 from the packet before, the wait is over at once and the test measures too early.
- It is cleared after the stimulus: a short packet can be over by then, and its flag is lost.
- The packet never comes: without an upper limit the test hangs until its timeout. The task gives an error.
- A reset or a lost transfer in the middle of a packet: the collection has to be emptied, otherwise every later "last data" is wrong.
- The flag says that a packet has ended, not that it was right. The subscriber checks the content.
DV_END_OF_FILE
put 'reject.sh' 9bad0540eed95d71beb761ead15a72bd89a6708056005657431c1a455a135853 <<'DV_END_OF_FILE'
#!/usr/bin/env bash
# reject.sh <tc> <code> "<short explanation in English>" [minutes]
#   Records it (log/rejected.csv), writes the explanation into the test case, moves the test to tests/rejected/ and sends the
#   test case back. If the same test case is rejected a second time, it is not given to the AI again and is marked "WRITE BY HAND".
#   An explanation that starts with "requirement changed" is not a mistake of the AI and does not count.
. "$(dirname "$0")/tools/common.sh"
by_person
CODES='R1 wrong_expected_result draft
R2 ambiguous_requirement draft
R3 missing_boundary_case draft
R4 wrong_stimulus approved
R5 fake_check approved
R6 wrong_place_or_time approved
R8 checker_error waiting_checker
R9 rule_violation approved
R10 other draft'
usage() { say 'Usage: %s' './reject.sh <tc> <code> "<short explanation in English>" [minutes]'; echo "$CODES" | awk '{ printf "  %-4s %-24s -> %s\n", $1, $2, $3 }'; exit 1; }
[ $# -ge 2 ] || usage
tc=$(tc_name "$1"); code=$(printf '%s' "$2" | tr 'r' 'R'); text=${3:-}
read -r _ name target < <(echo "$CODES" | grep -E "^$code ") || { say 'Unknown code: %s' "$2"; usage; }
[ -n "${text// /}" ] || die 'the explanation cannot be empty: the model reads it when it writes the test again'
need_english "$text"
state=$(tc_find "$tc") || exit 1
case "$state" in draft|approved|waiting_checker) die "%s is in '%s', there is no test to reject" "$tc" "$state" ;; esac
y="tc/$state/$tc.yaml"; t="tests/generated/$tc.svh"; info_file="log/$tc/info.txt"
info() { sed -n "s/^$1=//p" "$info_file" 2>/dev/null | head -1; }

nth=$(( $(csv_read log/rejected.csv 2>/dev/null | awk -F'\t' -v t="$tc" '$2 == t && $5 !~ /^requirement changed/' | wc -l) + 1 ))
case "$text" in 'requirement changed'*) nth=0 ;; esac
csv_add log/rejected.csv 'date;tc;req;code;explanation;model;skill;count;from' \
  "$(now)" "$tc" "$(req_ids "$y" | tr '\n' ' ')" "$code $name" "$text" "$(info author)" "$(info skill)" "$nth" "$state"
[ -n "${4:-}" ] && csv_add log/time.csv 'date;tc;step;seconds' "$(now)" "$tc" review "$(( $4 * 60 ))"

tools/technique.sh used "$tc" rejected "$code $name" "$text"
if [ -n "$LIBRARY" ]; then tools/library.sh lesson "$tc" "$code $name" "$text"; tools/library.sh forget "$tc"; fi
entry="$code $name: $text"
earlier=$(yaml_get "$y" reject_note | one_line); earlier=${earlier#WRITE BY HAND | }
[ -n "$earlier" ] && entry="$entry | earlier: $earlier"
if [ "$nth" -ge 2 ]; then entry="WRITE BY HAND | $entry"; fi
yaml_set "$y" reject_note "$entry"
if [ "$target" = draft ]; then yaml_set "$y" approved_by ''; yaml_set "$y" approval_date ''; fi     # needs a new approval
if [ -f "$t" ]; then
  mkdir -p tests/rejected; e="tests/rejected/$tc.$(date +%Y%m%d_%H%M%S).svh"; mv "$t" "$e"; say 'the test was kept: %s' "$e"
fi
if [ -f "reviews/$tc.md" ]; then mkdir -p log/archive; mv "reviews/$tc.md" "log/archive/$tc.rejected$nth.md"; fi
tc_move "$tc" "$target" && say '%s -> %s (%s, reject no. %s)' "$tc" "$target" "$code $name" "$nth"
[ "$nth" -ge 2 ] && say 'WRITE BY HAND: this test case will not be given to the AI again. Write the test as %s, then: %s' "tests/generated/$tc.svh" "./nightly.sh --rerun $tc"
exit 0
DV_END_OF_FILE
put 'selftest/fake/iconv' 0f49337941d07f90c8aa15ab1ae6a3d116c4304fccd04a3025e70c4f67f883d9 <<'DV_END_OF_FILE'
#!/usr/bin/env bash
# iconv of a small Rocky or RHEL installation: only the tables that are always there. Only used by selftest/run.sh.
want=''; for a in "$@"; do
  case "$want$a" in -f|-t) want=table: ; continue ;; table:UTF-8|table:UTF-16|table:CP1252|table:ISO-8859-1) ;; table:*) echo "iconv: conversion from '$a' is not supported" >&2; exit 1 ;; esac; want=''
done
for d in /usr/bin /bin /usr/local/bin; do [ -x "$d/iconv" ] && exec "$d/iconv" "$@"; done
exit 127
DV_END_OF_FILE
put 'selftest/fake/make' ff5630c8aece18837c4bacaedcfd033ac589b31f777eba9a55844805f8dfc642 <<'DV_END_OF_FILE'
#!/usr/bin/env bash
# Fake make: prints a log in the format of Questa. Only used by selftest/run.sh.
for f in ${MAKEFILES:-}; do while read -r a n b v; do case "$a" in export) export "$n=$v" ;; include) echo "read: $n"; while read -r n b v; do case "$n" in [A-Z]*) export "$n=$v" ;; esac; done < "$n" ;; esac; done < "$f"; done
if grep -q '^# RULES' Makefile 2>/dev/null; then      # a Makefile of the setup: -n lists the commands of a target, without it a vsim that wants its window fails
  n=0; file=''; goal=''; while [ $# -gt 0 ]; do case "$1" in -f) file=$2; shift ;; -n) n=1 ;; -*) ;; *=*) export "${1?}" ;; *) goal=$1 ;; esac; shift; done
  x=$(G="$goal" awk 'function put(s,   a) { while (match(s, /[$][(][A-Za-z_0-9]+[)]/)) { a = substr(s, RSTART + 2, RLENGTH - 3); s = substr(s, 1, RSTART - 1) (a in ENVIRON ? ENVIRON[a] : set[a]) substr(s, RSTART + RLENGTH) } return s }
    /^[A-Z_]+ = / { a = $1; sub(/^[A-Z_]+ = /, ""); set[a] = $0; next }
    /^[$][(]info / { info = substr($0, 8, length($0) - 8); next }
    /^[a-z_]+:/ { t = $1; sub(/:.*/, "", t); need[t] = $2; next } /^\t/ { do_it[t] = do_it[t] substr($0, 2) "\n" }
    END { if (info != "") print put(info); g = ENVIRON["G"]; printf "%s%s", put(do_it[need[g]]), put(do_it[g]) }' Makefile ${file:+"$file"})
  if [ "$n" = 1 ]; then printf '%s\n' "$x"; exit 0; fi
  case "$x" in *vsim*' -c '*|*vsim*' -c') ;; *vsim*) [ -z "${DISPLAY:-}" ] || { echo 'the window is open'; exit 0; }; echo "# ** Fatal: couldn't connect to display"; exit 1 ;; esac
  echo 'Errors: 0, Warnings: 0'; exit 0
fi
for v in $(sed -n 's/^include $(\([A-Z_]*\))\/.*/\1/p' Makefile 2>/dev/null); do      # a variable of the terminal is missing
  [ -z "${!v:-}" ] || continue
  case " $* " in *' --warn-undefined-variables '*) echo "Makefile:3: warning: undefined variable '$v'"; echo "Makefile:9: warning: undefined variable 'TESTNAME'" ;; esac
  f=$(sed -n "s/^include \$($v)//p" Makefile); printf '%s\n' 'make: qverify: Command not found' "Makefile:3: $f: No such file or directory" "make: *** No rule to make target '$f'.  Stop."; exit 2
done
t=''; s=1
for a in "$@"; do case "$a" in TEST_NAME=*) t=${a#*=} ;; SEED=*) s=${a#*=} ;; esac; done
for f in $(sed -n 's/.*"\(generated\/.*\)".*/\1/p' tests/generated_list.svh 2>/dev/null); do
  grep -q 'FAKE: nocompile' "tests/$f" 2>/dev/null && { echo "** Error: tests/$f(9): (vlog-2730) Undefined variable: 'none'."; echo "make: *** [sim_debug] Error 2"; exit 2; }
done
echo "Errors: 0, Warnings: 3"
[ -n "$t" ] || { echo "folder: ${PWD##*/} PROJECT=${PROJECT:-} PRJ=${PRJ:-}"; exit 0; }
if [ "${t#ct_}" != "$t" ]; then      # test of a checker on its own: log/fake_checker says how the checker behaves
  M=$(cat log/fake_checker 2>/dev/null) N="${t#ct_}" T="$t" awk 'BEGIN { print "# UVM_INFO @ 0: reporter [RNTST] Running test " ENVIRON["T"] "..."; m = ENVIRON["M"] }
    /add_case\(/ { split($0, a, "\""); n++; e = ($0 ~ /1\047b1\)/); k = e; if (m == "deaf" && a[2] ~ /above/) k = 0; if (m == "noisy" && !e) k = 2; r = (m == "other" && e ? "REQ-DEMO-099" : a[4])
      if ((k > 0) != e) wrong++; printf "# UVM_INFO tb/dv_common/dv_checker_test.svh(259) @ 900: uvm_test_top [DV_CTEST] CASE %d|%s|%s|%d|%s\n", n, a[4], (e ? "error" : "quiet"), k, (k ? "[" r "] FAIL c" n "_" ENVIRON["N"] ": made-up message" : "") }
    END { printf "# UVM_INFO tb/dv_common/dv_checker_test.svh(266) @ 900: uvm_test_top [DV_COUNT] CHECKS_TOTAL=%d FAILED=%d\n# --- UVM Report Summary ---\n# UVM_WARNING :    0\n# UVM_ERROR :    %d\n# UVM_FATAL :    0\n", n, wrong, wrong }' "tests/generated/$t.svh"
  exit 0
fi
kind=$(sed -n 's/.*FAKE: //p' "tests/generated/$t.svh"); e=0; k=6; name=$t; r=$(grep -oE 'REQ-[A-Z0-9-]+' "tests/generated/$t.svh" | head -1); r=${r:-REQ-DEMO-001}; c=test
case "$kind" in
  license) echo "** Fatal: Unable to checkout a license. Vsim is closing."; exit 1 ;;
  fail) [ "$s" = 2 ] && e=1 ;; zero) k=0; e=1 ;; otherreq) r=REQ-DEMO-002 ;; deadsb) c=test ;; othertest) name=old_test ;; packet|onepacket) c=status_sub ;;
esac
echo "# UVM_INFO @ 0: reporter [RNTST] Running test $name..."
[ "$e" = 1 ] && echo "# UVM_ERROR tb/dv_common/dv_test_api.svh(142) @ 375: uvm_test_top [DV_CHECK] [$r] FAIL reg[0x4] mask=0xffffffff expected=0x5 actual=0x0 resp=RESP_OK"
[ "$kind" = nosummary ] && { echo "# ** Fatal: (SIGSEGV) Bad handle or reference."; exit 1; }
[ "$kind" = packet ] && echo "# UVM_INFO tb/dv_common/base_packet_subscriber.svh(244) @ 900: uvm_test_top.env.status_sub [DV_PACKET] SUBSCRIBER status_sub packets=11 content_errors=0 period_errors=0 duration_errors=0 missing=0 unexpected=0 not_mine=0"
[ "$kind" = onepacket ] && echo "# UVM_INFO tb/dv_common/dv_counter.svh(60) @ 900: reporter [DV_COUNT] NOT_MEASURED $r status_sub period"
[ "$kind" = simerror ] && echo "# ** Error: Assertion error."
[ "$kind" = turkishlog ] && echo "# UVM_INFO tb/old_env.svh(9) @ 5: reporter [OLD] $(sed -n 's/^comment_ascii\t//p' tr/selftest_samples.tsv)"
[ "$k" -gt 0 ] && printf '%s\n' "# UVM_INFO tb/dv_common/dv_counter.svh(31) @ 185: reporter [DV_COUNT] FIRST_CHECK $r $c" "# UVM_INFO tb/dv_common/dv_counter.svh(38) @ 900: reporter [DV_COUNT] CHECKS_REQ $r $c=$k FAILED=$e"
echo "# UVM_INFO tb/dv_common/dv_counter.svh(39) @ 900: reporter [DV_COUNT] CHECKS_TOTAL=$k FAILED=$e"
printf '# --- UVM Report Summary ---\n# \n# ** Report counts by severity\n# UVM_INFO :   12\n# UVM_WARNING :    0\n# UVM_ERROR :    %d\n# UVM_FATAL :    0\n# ** Report counts by id\n' "$e"
DV_END_OF_FILE
put 'selftest/fake/opencode' 645abb4359a8a1960865c9550879b0feffade5562b6b5286492a6af183f56c61 <<'DV_END_OF_FILE'
#!/usr/bin/env bash
# Fake opencode: instead of a real model, gives a fixed answer that depends on the name of the test case. Only used by selftest/run.sh.
[ "$1" = --version ] && { echo "opencode v2.6.7"; exit 0; }
agent=''; request=''
while [ $# -gt 0 ]; do case "$1" in run|--standalone) ;; --agent) agent=$2; shift ;; --model|--title) shift ;; *) request=$1 ;; esac; shift; done
echo "$agent" >> log/fake_calls.txt
sample() { sed -n "s/^$1	//p" tr/selftest_samples.tsv 2>/dev/null; }
case "$request" in *'only this word: READY'*) echo READY; exit 0 ;; esac
if [ "$agent" = auditor ]; then
  case "$request" in *'one test of the verification procedure'*'VP test: Register defaults'*)       # REQ-DEMO-008 is left out on purpose
    echo "Here is the comparison:"; echo "PARTIAL|REQ-DEMO-001|PERIOD reads 0x0|bits 31:16 are not checked|write all ones and read back"; echo "COVERED|REQ-DEMO-099|x||"; exit 0 ;; esac
  case "$request" in *tc_x_audtr*) echo "- line 12: $(sample comment_ascii)"; exit 0 ;; esac
  echo "- line 12: answer of the fake auditor | trial | trial"; echo "- [x] The expected result comes from the requirement"; echo "## 8. Checklist"; exit 0
fi
if [ "$agent" = analyst ]; then
  printf '%s\n' "$request" > log/fake_draft.txt
  case "$request" in *'Answer in Turkish.'*) echo "Answer in Turkish." >> log/fake_wrong_language.txt ;; esac
  y=$(printf '%s' "$request" | grep -o 'tc/draft/[a-z0-9_]*_01.yaml' | head -1); r=$(printf '%s' "$request" | sed -n 's/^Req ID: //p' | head -1)
  vp="''"; s='write 1'
  case "$request" in *'THIS REQUIREMENT IS NOT IN THE VP'*) vp="'NEW Address error'"; s='write 1 to CTRL (RS row 9)' ;; *'is listed under: '*) vp="'$(printf '%s' "$request" | sed -n 's/.*is listed under: //p' | sed 's/ | .*//')'" ;; esac
  { echo "req: $r"; echo "req_text: |"; echo "  the model changed the text"; echo "vp_test: $vp"; echo "stimulus: $s"; echo "expected: 1 is read"; echo "checker: in_test"; echo "example: example_irq_timing"
    case "$request" in *'last byte of the packet'*) echo "technique: technique-packet-end-flag, made-up-one" ;; esac
    echo "open_questions: ''"; echo "approved_by: model"; echo "approval_date: today"; echo "reject_note: ''"; } > "$y"; echo "$y 0"; exit 0
fi
tc=$(printf '%s' "$request" | sed -n '1s/.*test case \([a-z0-9_]*\)\..*/\1/p'); f="tests/generated/$tc.svh"
r=$(printf '%s\n' "$request" | sed -n 's/^req: //p' | tail -1 | tr -d "'"); r=${r:-REQ-DEMO-001}
printf '%s\n' "$request" > "log/fake_request.txt"
put() { cat > "$f" <<EOF
class $tc extends generated_base_test;
  \`uvm_component_utils($tc)
  // FAKE: $1
  // Req       : $r
  virtual task scenario();
    data_t d;
    d = \$urandom_range(9, 0);
    bus_write(ADDR_PERIOD, d);
    $2
    check_reg("$r", ADDR_PERIOD,
              d);
  endtask
endclass
EOF
}
case "$tc" in
  *_pass*)      put pass ;;
  *_fail)       put fail ;;
  *_force)      put pass 'force dut.period_q = d;' ;;
  *_zero)       put zero ;;
  *_nocompile)  put nocompile ;;
  *_trmissing)  echo "MISSING: $(sample comment_ascii)"; exit 0 ;;
  *_tech)       put pass "$(case "$request" in *'TECHNIQUE of this test case: packet-end-flag'*) printf 'clear_pkt_end();\n    wait_pkt_end(500);' ;; esac)" ;;
  *_techmissing) echo "MISSING: wait_spi_end (technique packet-end-flag)"; exit 0 ;;
  *_missing)    echo "MISSING: there is no check_parity task"; exit 0 ;;
  *_model)      echo "server busy" >&2; exit 1 ;;
  *_nosummary)  put nosummary ;;
  *_otherreq)   put otherreq ;;
  *_deadsb)     put deadsb ;;
  *_othertest)  put othertest ;;
  *_simerror)   put simerror ;;
  *_license)    put license ;;
  *_trletters)  put pass "// $(sample comment_letters)" ;;
  *_trascii)    put pass "\`uvm_info(\"TEST\", \"$(sample comment_ascii)\", UVM_LOW)" ;;
  *_trlog)      put turkishlog ;;
  *_audtr)      put pass ;;
  *_packet)     put packet; sed -i -e '/check_reg/,/d);/d' -e 's/^    bus_write(.*/    wait_checks("status_sub", 30, 5000);\n    packets_off("status_sub");/' "$f" ;;
  *_onepacket)  put onepacket ;;
  *_intruder)   put pass; echo '// changed by the model' >> rtl/demo_timer.sv ;;
  *)            put pass "$(case "$request" in *'NEW REQUIREMENT'*) echo '// OWN SOLUTION: there is no example for this, so the write is repeated' ;; esac)" ;;
esac
if ./compile.sh >> log/fake_compile.txt; then echo "COMPILED $tc"; else echo "NOT_COMPILED $tc"; fi
DV_END_OF_FILE
put 'selftest/fake/pdftotext' 0d0f2044c27fc7a092d3ccca7edab325a7b465bdce07d0d43d6d553eae8f85e7 <<'DV_END_OF_FILE'
#!/usr/bin/env bash
# Fake pdftotext: a made-up document with 9 pages, a header and a footer. Page 2 is the table of contents, page 9 the index
page() { printf 'Made-up Timer VIP guide, v1.0\n\n%b\n\nMade-up vendor    %s\n\f' "$2" "$1"; }
page 1 'Timer VIP\nUser guide'
page 2 '2.1 Starting a single write .......... 3\n2.2 Reading the response ............. 4'
page 3 '2.1 Starting a single write\n\nCreate a tvip_master_write, set addr and data, and start it on the sequencer of the agent.\n\n    wr.start(env.agent.sqr);'
page 4 '2.2 Reading the response\n\nThe \0357\0254\0201eld resp holds the response after the sequence has ended.'
n=4; for p in delay timeout parity mode; do n=$((n + 1)); page "$n" "Parameter $p\n\nThe parameter $p of the agent, default $((n * 3))."; done
page 9 "$(for n in 1 2 3 4 5 6 7 8 9 10 11 12; do printf 'word_%s 4, %s\\n' "$n" "$n"; done)single 3\\nwrite 3, 4\\nagent, write 3\\nagent, write data 3\\nagent, write strobe 4\\nwrite, agent of 3\\nwrite, agent for 4"
DV_END_OF_FILE
put 'selftest/run.sh' dcd45fbb424ad9c1e67ef2355cf68de364e9e6a4c6a20b246795a65b161e16f7 <<'DV_END_OF_FILE'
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
DV_END_OF_FILE
put 'selftest/update_file.sh' efad72078ddea56aa0ae66b1f9adbf0bb5f6b9615b5db44f5e5ee4e59707c3c9 <<'DV_END_OF_FILE'
#!/usr/bin/env bash
# update_file.sh <commit>: writes dist/dv_update.sh, one text file that holds every installed file that has changed since this commit. It is for machines
# to which files can only be brought one by one: "bash dv_update.sh <project>" puts them into ~/dv_automation and starts tools/setup.sh.
# Without a commit it writes dist/dv_install.sh with all files, for a machine that has nothing yet.
# Run it in a clone, after "git add -A" and before the commit
from=${1:-}; . "$(dirname "$0")/../tools/common.sh"
skip='^dist/|^\.git'; what=dv_install; for_whom='all files, for a machine that has nothing yet'; need=0
if [ -n "$from" ]; then
  git rev-parse "$from" > /dev/null 2>&1 || die 'Usage: %s' 'bash selftest/update_file.sh [<commit the other machine has>]'
  skip='^(selftest|example_project|dist)/|^README.md$|^\.git|^tr/.*\.md$'; what=dv_update; for_whom="for a copy of version $(git rev-parse --short "$from")"; need=1
else from=$(git hash-object -t tree /dev/null); fi
o=dist/$what.sh; mkdir -p dist; msg() { local_text "$1" | sed "s/'/'\\\\''/g"; }
git diff --cached --name-only --diff-filter=AM "$from" | grep -v -E "$skip" > "$o.list"
{ cat <<E1
#!/usr/bin/env bash
case "\$(head -1 "\$0")" in *\$'\\r') sed 's/\\r\$//' "\$0" > "\$0.lf" && exec bash "\$0.lf" "\$@" ;; esac # it went through Windows
# $what.sh <project folder>: the DV automation in one file, $for_whom. Written by selftest/update_file.sh.
# Puts the files below into ~/dv_automation (another place: DV_DIR=<folder> bash $what.sh ...), checks them, then starts tools/setup.sh for the project
D=\${DV_DIR:-\$HOME/dv_automation}; bad=''; list=''; n=0
[ $need = 0 ] || [ -f "\$D/tools/install.sh" ] || { printf '$(msg 'ERROR'): $(msg 'the automation is not in %s. Put DV_DIR=<its folder> in front of the command')\\n' "\$D" >&2; exit 1; }
put() {  # <file> <sha256>, stdin: its text
  mkdir -p "\$(dirname "\$D/\$1")"; cat > "\$D/\$1.part"; list="\$list \$1"; n=\$((n + 1)); [ "\$(sha256sum "\$D/\$1.part" | cut -d' ' -f1)" = "\$2" ] || bad="\$bad \$1"
}
E1
  while IFS= read -r f; do
    [ -z "$(tail -c1 "$f")" ] && ! grep -q -x 'DV_END_OF_FILE' "$f" || die '%s cannot be packed' "$f"
    printf "put '%s' %s <<'DV_END_OF_FILE'\n" "$f" "$(sha "$f")"; cat "$f"; echo DV_END_OF_FILE
  done < "$o.list"
  cat <<E2
if [ -n "\$bad" ]; then for f in \$list; do rm -f "\$D/\$f.part"; done; printf '$(msg 'ERROR'): $(msg 'damaged on the way:%s. Nothing was changed. Download the file again, do not copy its text')\\n' "\$bad" >&2; exit 1; fi
for f in \$list; do mv "\$D/\$f.part" "\$D/\$f"; done
printf '$(msg '%s files updated')\\n' "\$n"; exec bash "\$D/tools/setup.sh" "\$@"
E2
} > "$o" || exit 1
rm -f "$o.list"; bash -n "$o" && echo "$o: $(grep -c "^put '" "$o") files, $(wc -c < "$o") bytes"
DV_END_OF_FILE
put 'selftest/versions.sh' 8318af034bc10fbb41bb72f757f6b5cbf33fab6b3a9944960add0738ebd9819a <<'DV_END_OF_FILE'
#!/usr/bin/env bash
# versions.sh: writes tools/versions.txt from the history of git: one sum for every earlier version of a file that is installed into a project. With it
# an update replaces a file that nobody has changed. Run it in a clone before each commit that changes such a file
cd "$(dirname "$0")/.." || exit 1
command -v git > /dev/null && git rev-parse HEAD > /dev/null 2>&1 || { echo 'ERROR: this is not a clone of the repository' >&2; exit 1; }
. <(sed -n '/^file_sum()/,/^}/p' tools/install.sh)      # the same function as at the installation
t=$(mktemp); trap 'rm -f "${t:?}"' EXIT
git rev-list HEAD | while IFS= read -r c; do git ls-tree -r "$c"; done | awk '{ print $3 "\t" substr($0, index($0, "\t") + 1) }' | sort -u |
  while IFS=$'\t' read -r blob f; do
    case "$f" in selftest/*|example_project/*|.git*|README.md|settings.sh|tools/versions.txt) continue ;; esac
    git cat-file blob "$blob" | sed 's/\r$//' > "$t"; file_sum "$t" "$f"
  done | sort -u > "$t.all" && mv "$t.all" tools/versions.txt
echo "tools/versions.txt: $(wc -l < tools/versions.txt) earlier versions"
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
put 'tb/dv_common/base_packet_subscriber.svh' 4d816b23f2beaf4b7efcaf721d81d860cc2786c067bf7d92273fba802f6b7aca <<'DV_END_OF_FILE'
// Common subscriber for interfaces that send constant packets. The project only writes setup().
//
// Checks on every packet: content (against the constant packet), period (start to start), duration (start to end).
// The packet_watchdog inside detects packets that never arrive. The log has the smallest and largest measured times.
//
// Connection : adapter.ap.connect(status_sub.analysis_export);
// Reset      : do_reset() stops all subscribers and starts them again when reset ends. The time to the first packet
//              counts from there (use SVA if clock-cycle accuracy is needed). If an enable bit opens the interface,
//              set start_after_reset = 0 in setup(); the test calls packets_on("<name>") after it writes the bit.
// Packets with different periods on one line: one instance for each, separated by is_mine(). The adapter reports
// packets that no instance owns at the end of the test.
virtual class base_packet_subscriber extends uvm_subscriber #(packet_txn);

  // ---------------- WRITTEN IN THE PROJECT ----------------
  // Calls add_packet(), period_us(), duration_us(), first_packet_us().
  // Values come from the requirement, not from the RTL or a waveform. Times are plain numbers in microseconds:
  // 200ns -> 0.2, 50ms -> 50000. Do not write "2.1us": a time value from another package arrives without its unit.
  pure virtual function void setup();

  // Optional: is this packet for this subscriber (for example t.data[0] == 32'hA5)?
  virtual function bit is_mine(packet_txn t);
    return 1'b1;
  endfunction

  // Optional: fields that change from packet to packet (counter, checksum). Returns "" or a description of the error.
  // Leave these fields out of the constant comparison with add_packet_masked(). i: position in the packet list.
  virtual function string extra_check(packet_txn t, int i);
    return "";
  endfunction
  // --------------------------------------------------------

  // 1: the list repeats (the same constant packets keep coming). 0: the list is expected once, more is an error.
  bit cyclic = 1'b1;
  bit start_after_reset = 1'b1;   // 1: the interface starts by itself after reset
  static base_packet_subscriber registry[string];

  int unsigned n_packets;
  protected packet_watchdog watchdog;

  local word_t   m_data[$][$];
  local word_t   m_mask[$][$];    // empty: every bit is compared
  local string   m_req[$];
  local bit      m_seen[$];       // this packet of the list was compared at least once
  local int      m_next;
  local string   m_period_req, m_duration_req, m_first_req;
  local realtime m_period_min, m_period_max, m_duration_min, m_duration_max, m_first_max;
  local bit      m_closed, m_was_closed, m_started, m_has_previous;
  local realtime m_t0, m_closed_at, m_previous_start;
  local realtime m_meas_period_min, m_meas_period_max, m_meas_duration_min, m_meas_duration_max;
  local int unsigned n_content_errors, n_first, n_period, n_period_errors, n_duration, n_duration_errors, n_unexpected, n_not_mine;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    watchdog = packet_watchdog::type_id::create("watchdog", this);
    registry[get_name()] = this;
    setup();
    if (m_req.size() == 0) `uvm_fatal("DV_PACKET", $sformatf("%s: setup() has no add_packet()", get_name()))
    watchdog.has_owner         = 1'b1;
    watchdog.start_after_reset = start_after_reset;
    watchdog.configure_us((m_period_req != "") ? m_period_req : ((m_first_req != "") ? m_first_req : m_req[0]), get_name(),
                          m_first_max / 1us, m_period_max / 1us, m_duration_max / 1us);
  endfunction

  // ---------------- called from setup() ----------------
  // One expected constant packet. If called more than once, the packets are expected in this order.
  protected function void add_packet(string req_id, word_t data[$]);
    word_t all_bits[$];
    all_bits.delete();
    add_packet_masked(req_id, data, all_bits);
  endfunction

  // mask: 1 for the bits to compare. Give 0 for an item that changes.
  protected function void add_packet_masked(string req_id, word_t data[$], word_t mask[$]);
    if (data.size() == 0) `uvm_fatal("DV_PACKET", $sformatf("%s: empty packet", get_name()))
    if (mask.size() != 0 && mask.size() != data.size())
      `uvm_fatal("DV_PACKET", $sformatf("%s: mask size (%0d) differs from packet size (%0d)", get_name(), mask.size(), data.size()))
    m_req.push_back(req_id);
    m_data.push_back(data);
    m_mask.push_back(mask);
    m_seen.push_back(1'b0);
  endfunction

  // From the start of one packet to the start of the next
  protected function void period_us(string req_id, real min, real max);
    m_period_req = req_id;
    m_period_min = min * 1us;
    m_period_max = max * 1us;
  endfunction

  // From the start to the end of one packet
  protected function void duration_us(string req_id, real min, real max);
    m_duration_req = req_id;
    m_duration_min = min * 1us;
    m_duration_max = max * 1us;
  endfunction

  // From the end of reset (or from packets_on) to the start of the first packet
  protected function void first_packet_us(string req_id, real max);
    m_first_req = req_id;
    m_first_max = max * 1us;
  endfunction

  // ---------------- reset and enable ----------------
  // The interface was opened: the first packet is awaited from now on. Does nothing if packets already flow.
  function void activate();
    if (!m_closed && m_has_previous) return;
    m_t0           = $realtime;
    m_started      = 1'b1;
    m_closed       = 1'b0;
    m_has_previous = 1'b0;
    m_next         = 0;
    watchdog.activate();
  endfunction

  // The interface was closed: a packet that starts after this is an error.
  function void deactivate();
    m_closed     = 1'b1;
    m_was_closed = 1'b1;
    m_closed_at  = $realtime;
    watchdog.deactivate();
  endfunction

  // Both are called by dv_test_api: do_reset() controls all of them, packets_on/off the named one.
  static function void set_all(bit on);
    foreach (registry[k]) begin
      if (!on)                                registry[k].deactivate();
      else if (registry[k].start_after_reset) registry[k].activate();
    end
  endfunction

  static function bit set_one(string name, bit on);    // 0 if there is no subscriber with this name
    if (!registry.exists(name)) return 1'b0;
    if (on) registry[name].activate();
    else    registry[name].deactivate();
    return 1'b1;
  endfunction

  // ---------------- compare ----------------
  virtual function void write(packet_txn t);
    realtime elapsed;
    string   d;
    int      i;

    // With a wrong VIP time unit every time would be off by 1000. Catch it at the first packet.
    // The VIP rounds to its own unit, so one unit of slack is allowed.
    if (t.t_end < t.t_start || t.t_end > $realtime * (1.0 + 1.0e-9) + t.resolution || t.t_end * 100 < $realtime)
      `uvm_fatal("DV_PACKET", $sformatf("%s: inconsistent packet time: start=%0.6fus end=%0.6fus simulation=%0.6fus, simulation/end=%0.3f. If the ratio is 1000 or 0.001, vip_unit_ps in the adapter is wrong",
                 get_name(), t.t_start / 1us, t.t_end / 1us, $realtime / 1us, (t.t_end > 0) ? $realtime / t.t_end : 0.0))

    t.seen_by++;
    if (!is_mine(t)) begin
      n_not_mine++;
      return;
    end
    t.owned_by++;
    if (m_was_closed && t.t_start <= m_closed_at) return;   // packet that was in flight when the interface closed
    if (m_closed) begin
      n_unexpected++;
      failed(requirements(), {"packet while the interface is closed: ", t.convert2string()});
      return;
    end

    n_packets++;
    watchdog.packet_seen();

    // 1) content
    if (m_next >= m_req.size()) begin                       // only possible with cyclic == 0
      n_unexpected++;
      failed(requirements(), {"more packets than listed: ", t.convert2string()});
    end else begin
      i = m_next;
      d = diff(t, i);
      if (d == "") d = extra_check(t, i);
      else         m_next = matching(t, i);                 // a packet was lost: continue from there, so one loss gives one error
      if (d != "") n_content_errors++;
      m_seen[m_next] = 1'b1;
      result(m_req[i], d == "", $sformatf("packet %0d content %s%s", i, (d == "") ? "ok" : d,
             (m_next != i) ? $sformatf(" (this is packet %0d of the list)", m_next) : ""));
      m_next++;
      if (cyclic && m_next >= m_req.size()) m_next = 0;
    end

    // 2) period; for the first packet, time since the start
    if (m_has_previous) begin
      if (m_period_max > 0) begin
        elapsed = t.t_start - m_previous_start;
        if (n_period == 0 || elapsed < m_meas_period_min) m_meas_period_min = elapsed;
        if (n_period == 0 || elapsed > m_meas_period_max) m_meas_period_max = elapsed;
        n_period++;
        if (!in_range(elapsed, m_period_min, m_period_max)) n_period_errors++;
        result(m_period_req, in_range(elapsed, m_period_min, m_period_max), range("period", elapsed, m_period_min, m_period_max));
      end
    end else if (m_started && m_first_max > 0) begin
      elapsed = (t.t_start > m_t0) ? t.t_start - m_t0 : 0;
      n_first++;
      result(m_first_req, in_range(elapsed, 0, m_first_max), range("first packet", elapsed, 0, m_first_max));
    end

    // 3) duration of the packet itself
    if (m_duration_max > 0) begin
      elapsed = t.t_end - t.t_start;
      if (n_duration == 0 || elapsed < m_meas_duration_min) m_meas_duration_min = elapsed;
      if (n_duration == 0 || elapsed > m_meas_duration_max) m_meas_duration_max = elapsed;
      n_duration++;
      if (!in_range(elapsed, m_duration_min, m_duration_max)) n_duration_errors++;
      result(m_duration_req, in_range(elapsed, m_duration_min, m_duration_max), range("duration", elapsed, m_duration_min, m_duration_max));
    end

    m_previous_start = t.t_start;
    m_has_previous   = 1'b1;
  endfunction

  // All requirements of this subscriber, for an error that belongs to none of them alone
  local function string requirements();
    string ids[$];
    string s;
    ids = m_req;
    ids.push_back(m_period_req);
    ids.push_back(m_first_req);
    ids.push_back(m_duration_req);
    s = "";
    foreach (ids[i]) begin
      bit known;
      known = (ids[i] == "");
      for (int k = 0; k < i; k++) if (ids[k] == ids[i]) known = 1'b1;
      if (!known) s = {s, (s == "") ? "" : " ", ids[i]};
    end
    return s;
  endfunction

  local function string diff(packet_txn t, int i);
    word_t m;
    if (t.err) return "VIP reported a bad packet";
    if (t.data.size() != m_data[i].size())
      return $sformatf("size expected=%0d actual=%0d [%s]", m_data[i].size(), t.data.size(), t.content());
    foreach (t.data[k]) begin
      m = (m_mask[i].size() == 0) ? '1 : m_mask[i][k];
      if ((t.data[k] & m) !== (m_data[i][k] & m))
        return $sformatf("item %0d expected=0x%0h actual=0x%0h mask=0x%0h", k, m_data[i][k] & m, t.data[k] & m, m);
    end
    return "";
  endfunction

  // The expected packet (i) did not match: is it another packet of the list? Returns i if it is not.
  local function int matching(packet_txn t, int i);
    int j;
    for (int k = 1; k < m_req.size(); k++) begin
      j = i + k;
      if (j >= m_req.size()) begin
        if (!cyclic) return i;
        j -= m_req.size();
      end
      if (diff(t, j) == "") return j;
    end
    return i;
  endfunction

  // A value exactly on the limit must not fail because of floating point
  local function bit in_range(realtime x, realtime min, realtime max);
    return (x >= min * (1.0 - 1.0e-9)) && (x <= max * (1.0 + 1.0e-9));
  endfunction

  local function string range(string what, realtime x, realtime min, realtime max);
    return $sformatf("%s expected=%0.3f..%0.3fus actual=%0.3fus", what, min / 1us, max / 1us, x / 1us);
  endfunction

  local function void result(string req_id, bit ok, string text);
    dv_counter::add(req_id, ok, get_name());
    if (ok) `uvm_info("DV_PACKET", $sformatf("[%s] PASS %s: %s", req_id, get_name(), text), UVM_HIGH)
    else    `uvm_error("DV_PACKET", $sformatf("[%s] FAIL %s: %s", req_id, get_name(), text))
  endfunction

  // An error that is not the result of a comparison counts as a failed check, too: the numbers at the end of the log must not hide it
  local function void failed(string req_ids, string text);
    dv_counter::add_all(req_ids, 1'b0, get_name());
    `uvm_error("DV_PACKET", $sformatf("[%s] FAIL %s: %s", req_ids, get_name(), text))
  endfunction

  virtual function void check_phase(uvm_phase phase);
    super.check_phase(phase);
    if (!cyclic && m_started && m_next < m_req.size())
      failed(m_req[m_next], $sformatf("end of test, but %0d constant packet(s) never came", m_req.size() - m_next));
  endfunction

  virtual function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    `uvm_info("DV_PACKET", $sformatf("SUBSCRIBER %s packets=%0d content_errors=%0d period_errors=%0d duration_errors=%0d missing=%0d unexpected=%0d not_mine=%0d",
              get_name(), n_packets, n_content_errors, n_period_errors, n_duration_errors, watchdog.n_missing, n_unexpected, n_not_mine), UVM_NONE)
    if (n_period > 0)   `uvm_info("DV_PACKET", {"SUBSCRIBER ", get_name(), " ", measured("period", m_meas_period_min, m_meas_period_max, m_period_min, m_period_max)}, UVM_NONE)
    if (n_duration > 0) `uvm_info("DV_PACKET", {"SUBSCRIBER ", get_name(), " ", measured("duration", m_meas_duration_min, m_meas_duration_max, m_duration_min, m_duration_max)}, UVM_NONE)
    // Configured measurements that never happened in this test. Normal in a test of something else; if this is the
    // approved checker of the test, the run scripts do not let the test pass.
    if (m_period_max > 0 && n_period == 0)     dv_counter::not_measured(m_period_req, get_name(), "period");
    if (m_first_max > 0 && n_first == 0)       dv_counter::not_measured(m_first_req, get_name(), "first packet");
    if (m_duration_max > 0 && n_duration == 0) dv_counter::not_measured(m_duration_req, get_name(), "duration");
    foreach (m_seen[i]) if (!m_seen[i]) dv_counter::not_measured(m_req[i], get_name(), $sformatf("packet %0d content", i));
  endfunction

  local function string measured(string what, realtime a, realtime b, realtime min, realtime max);
    return $sformatf("%s measured=%0.3f..%0.3fus limit=%0.3f..%0.3fus", what, a / 1us, b / 1us, min / 1us, max / 1us);
  endfunction
endclass
DV_END_OF_FILE
put 'tb/dv_common/base_scoreboard.svh' e56296d43151ae6b9c9f5b1bcd2bf492ccdd5fbc670145eed0469cdedfa57636 <<'DV_END_OF_FILE'
// Common scoreboard. The project only writes predict() and the state of the model; compare and count are here.
//
// Connection in the environment, one of:
//   Register bus : adapter.ap -> bus_imp                      (request and response in one access)
//   Data path    : input adapter -> in_imp, output adapter -> out_imp
//
// predict(t): calls expect_access(...) for every output the requirement demands after this access.
// If nothing is expected it does not call it. Expected values come from the requirement, never from the RTL.
`uvm_analysis_imp_decl(_dv_bus)
`uvm_analysis_imp_decl(_dv_in)
`uvm_analysis_imp_decl(_dv_out)

virtual class base_scoreboard extends uvm_scoreboard;
  uvm_analysis_imp_dv_bus #(bus_txn, base_scoreboard) bus_imp;
  uvm_analysis_imp_dv_in  #(bus_txn, base_scoreboard) in_imp;
  uvm_analysis_imp_dv_out #(bus_txn, base_scoreboard) out_imp;

  // 1: UVM_ERROR if this scoreboard made no check at all.
  // A test without any check always gives a UVM_ERROR (dv_test_api).
  bit mandatory = 1'b0;

  int unsigned n_in;
  int unsigned n_checks;
  int unsigned n_errors;
  protected bus_txn expected_q[$];

  function new(string name, uvm_component parent);
    super.new(name, parent);
    bus_imp = new("bus_imp", this);
    in_imp  = new("in_imp", this);
    out_imp = new("out_imp", this);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    dv_counter::register_source(get_name());
  endfunction

  // ---------------- WRITTEN IN THE PROJECT ----------------
  pure virtual function void predict(bus_txn t);

  // Resets the internal state of the model, if it has any.
  virtual function void model_reset();
  endfunction
  // --------------------------------------------------------

  // Expect an access with the address and direction of t, and with this data and response.
  protected function void expect_access(string req_id, bus_txn t, data_t exp_data, bus_resp_e exp_resp = RESP_OK);
    bus_txn b;
    b = bus_txn::type_id::create("expected");
    b.copy(t);
    b.data = exp_data;
    b.resp = exp_resp;
    expect_txn(req_id, b);
  endfunction

  // For outputs whose address or direction also differs (data path).
  protected function void expect_txn(string req_id, bus_txn b);
    b.req_id = req_id;
    expected_q.push_back(b);
  endfunction

  // Called by the environment when it sees a reset: expectations in flight are no longer valid.
  function void on_reset();
    expected_q.delete();
    model_reset();
  endfunction

  virtual function void write_dv_in(bus_txn t);
    n_in++;
    predict(t);
  endfunction

  virtual function void write_dv_bus(bus_txn t);
    n_in++;
    predict(t);
    if (expected_q.size() != 0) write_dv_out(t);
  endfunction

  virtual function void write_dv_out(bus_txn t);
    bus_txn b;
    string  d;
    if (expected_q.size() == 0) begin
      n_errors++;
      failed("NO_REQ", {"unexpected access: ", t.convert2string()});
      return;
    end
    b = expected_q.pop_front();
    d = b.diff(t);
    n_checks++;
    dv_counter::add(b.req_id, d == "", get_name());
    if (d == "") begin
      `uvm_info("DV_SB", $sformatf("[%s] PASS %s: %s", b.req_id, get_name(), t.convert2string()), UVM_MEDIUM)
    end else begin
      n_errors++;
      `uvm_error("DV_SB", $sformatf("[%s] FAIL %s:%s", b.req_id, get_name(), d))
    end
  endfunction

  // An error without a comparison counts as a failed check, too: the numbers at the end of the log must not hide it
  local function void failed(string req_id, string text);
    dv_counter::add(req_id, 1'b0, get_name());
    `uvm_error("DV_SB", $sformatf("[%s] FAIL %s: %s", req_id, get_name(), text))
  endfunction

  virtual function void check_phase(uvm_phase phase);
    super.check_phase(phase);
    if (expected_q.size() != 0) begin
      n_errors++;
      failed(expected_q[0].req_id, $sformatf("end of test, but %0d expected access(es) never came, the first one: %s", expected_q.size(), expected_q[0].convert2string()));
    end
    if (mandatory && n_checks == 0) begin
      n_errors++;
      `uvm_error("DV_SB", $sformatf("%s: 0 checks", get_name()))
    end
  endfunction

  virtual function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    `uvm_info("DV_SB", $sformatf("SCOREBOARD %s inputs=%0d checks=%0d errors=%0d leftover=%0d",
              get_name(), n_in, n_checks, n_errors, expected_q.size()), UVM_NONE)
  endfunction
endclass
DV_END_OF_FILE
put 'tb/dv_common/bus_txn.svh' 8eeb477324d441794c563de2a23f23693dbd15d4b3c738aa8b6b2ed4f6316779 <<'DV_END_OF_FILE'
// Protocol-independent bus access. Scoreboards and subscribers only see this type, not the VIP type.
class bus_txn extends uvm_sequence_item;
  bus_dir_e  dir;
  addr_t     addr;
  data_t     data;
  bus_resp_e resp;
  string     req_id;   // set only in an expected access: the requirement behind the expectation

  `uvm_object_utils(bus_txn)

  function new(string name = "bus_txn");
    super.new(name);
  endfunction

  virtual function void do_copy(uvm_object rhs);
    bus_txn r;
    super.do_copy(rhs);
    if (!$cast(r, rhs)) `uvm_fatal("BUS_TXN", "do_copy: type mismatch")
    dir    = r.dir;
    addr   = r.addr;
    data   = r.data;
    resp   = r.resp;
    req_id = r.req_id;
  endfunction

  virtual function string convert2string();
    return $sformatf("dir=%s addr=0x%0h data=0x%0h resp=%s", dir.name(), addr, data, resp.name());
  endfunction

  // Fields of the actual access that differ from this one; empty if none. X and Z are differences too (!==).
  virtual function string diff(bus_txn act);
    string s;
    s = "";
    if (act.dir  !== dir)  s = {s, $sformatf(" dir(expected=%b actual=%b)", dir, act.dir)};
    if (act.addr !== addr) s = {s, $sformatf(" addr(expected=0x%0h actual=0x%0h)", addr, act.addr)};
    if (act.resp !== resp) s = {s, $sformatf(" resp(expected=%b actual=%b)", resp, act.resp)};
    if (act.data !== data) s = {s, $sformatf(" data(expected=0x%0h actual=0x%0h)", data, act.data)};
    return s;
  endfunction
endclass
DV_END_OF_FILE
put 'tb/dv_common/dv_adapter.svh' ea2959fe7cc2a6077511cd4bb20661d4d86de24063f485d110d4c78fe1e8dea2 <<'DV_END_OF_FILE'
// Adapters from VIP transactions to the common types. The project only writes convert().
//   bus_txn_adapter #(T) : register-type access -> bus_txn
//   packet_adapter  #(T) : interface that sends packets -> packet_txn (content, start time, end time)
// T: transaction type of the VIP analysis port. If the port broadcasts a base type, T is that base type:
// use $cast in convert() and `uvm_fatal if the cast fails. Never skip a transaction silently.
virtual class dv_adapter #(type T = uvm_sequence_item, type U = uvm_sequence_item) extends uvm_subscriber #(T);
  uvm_analysis_port #(U) ap;
  int unsigned n_received;
  int unsigned n_skipped;

  function new(string name, uvm_component parent);
    super.new(name, parent);
    ap = new("ap", this);
  endfunction

  // Return null to skip a transaction this adapter is not meant for. Skipped transactions are counted.
  pure virtual function U convert(T t);

  virtual function void after_send(U u);
  endfunction

  virtual function void write(T t);
    U u;
    n_received++;
    u = convert(t);
    if (u == null) begin
      n_skipped++;
      return;
    end
    `uvm_info("DV_ADAPTER", u.convert2string(), UVM_HIGH)
    ap.write(u);
    after_send(u);
  endfunction

  virtual function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    `uvm_info("DV_ADAPTER", $sformatf("ADAPTER %s received=%0d skipped=%0d", get_name(), n_received, n_skipped), UVM_NONE)
  endfunction
endclass

virtual class bus_txn_adapter #(type T = uvm_sequence_item) extends dv_adapter #(T, bus_txn);
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
endclass

// In convert(): fill p.data, then call p.set_times(<VIP start function>, <VIP end function>, vip_unit_ps)
virtual class packet_adapter #(type T = uvm_sequence_item) extends dv_adapter #(T, packet_txn);
  // Time unit of the VIP in ps (1ns: 1000, 1ps: 1). If it is wrong, the first packet gives a UVM_FATAL with the ratio.
  real vip_unit_ps = 1000;

  // Packets on the line that no subscriber checks (is_mine() returned 0 in all of them)
  bit          unowned_is_error = 1'b0;  // 1: UVM_ERROR, 0: one UVM_WARNING at the end of the test
  int unsigned n_unowned;
  local string m_first_unowned;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual function void after_send(packet_txn u);
    if (u.seen_by == 0 || u.owned_by != 0) return;
    if (n_unowned == 0) m_first_unowned = u.convert2string();
    n_unowned++;
  endfunction

  virtual function void check_phase(uvm_phase phase);
    string s;
    super.check_phase(phase);
    if (n_unowned == 0) return;
    s = $sformatf("%s: no subscriber checked %0d packet(s), the first one: %s", get_name(), n_unowned, m_first_unowned);
    if (unowned_is_error) `uvm_error("DV_PACKET", s)
    else                  `uvm_warning("DV_PACKET", s)
  endfunction
endclass
DV_END_OF_FILE
put 'tb/dv_common/dv_checker_test.svh' 06be161364837ad2451198117179329eddb1c0b4d0de91d592d2c5e945d2ee43 <<'DV_END_OF_FILE'
// Tests a checker on its own: made-up packets or bus accesses go straight into it, neither the DUT nor the VIP takes part.
// A sequence that follows the requirement must stay quiet, a wrong one must give an error.
//
// The cases come from a list that a person approved (checker_tests/<checker>.cases). tools/checker_test.sh writes a class with
// create_checker() and cases() from it, nothing in that class is written by a model or by hand.
//
// Every case has its own copy of the checker, all of them run at the same time. An error of a copy is counted for its case and shown as
// UVM_INFO. If a case does not behave as the list says, that is a UVM_ERROR of this test.
//
// A checker that takes another type than packet_txn or bus_txn, for example the item of the VIP: derive a class from this one in the
// project, override start_checker(), stop_checker() and deliver_...(), and write its name into CHECKER_BASE in settings.sh.
typedef enum int {STEP_PACKET, STEP_WAIT, STEP_OPEN, STEP_CLOSE, STEP_RESET, STEP_BUS, STEP_IN, STEP_OUT} dv_step_e;

class dv_step;
  dv_step_e  kind;
  word_t     data[$];
  real       after_us;     // packet: from the start of the packet before it, or from the opening of the interface, to its start
  real       lasts_us;     // packet: from its start to its end; wait: how long
  bit        bad;          // packet that the VIP reports as bad
  bus_dir_e  dir;
  addr_t     addr;
  data_t     value;
  bus_resp_e resp;
endclass

class dv_case;
  string        name;
  string        req_id;
  bit           expect_error;
  dv_step       steps[$];
  uvm_component unit;          // the copy of the checker
  bit           counting;      // between the first and the last step
  int unsigned  n_errors;
  string        messages;      // the first three
endclass

typedef class dv_checker_test;

// Errors of a copy of the checker are the result of its case, not of the simulation
class dv_case_catcher extends uvm_report_catcher;
  dv_checker_test owner;

  function new(string name = "dv_case_catcher");
    super.new(name);
  endfunction

  virtual function action_e catch();
    uvm_report_object client;
    if (get_severity() != UVM_ERROR && get_severity() != UVM_FATAL) return THROW;
    client = get_client();
    if (client == null || !owner.belongs_to_case(client.get_full_name(), get_message())) return THROW;
    set_severity(UVM_INFO);
    set_action(UVM_DISPLAY);
    return THROW;
  endfunction
endclass

virtual class dv_checker_test extends uvm_test;
  protected string  source;          // name of the checker, as in the test cases
  local dv_case     m_cases[$];
  local dv_case_catcher m_catcher;
  local int         m_running;
  local bit         m_started;       // an error before this point is a problem of the checker or of this test, not a result
  local bit         m_check_phase;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  // ---------------- written by tools/checker_test.sh ----------------
  pure virtual function uvm_component create_checker(string name);
  pure virtual function void cases();

  protected function void add_case(string name, string req_id, bit expect_error);
    dv_case c;
    c = new();
    c.name         = name;
    c.req_id       = req_id;
    c.expect_error = expect_error;
    m_cases.push_back(c);
  endfunction

  local function dv_step add_step(dv_step_e kind);
    dv_step s;
    s = new();
    s.kind = kind;
    m_cases[m_cases.size() - 1].steps.push_back(s);
    return s;
  endfunction

  // data: hexadecimal items with a space between them, for example "A5 01 3C E2"
  protected function void packet(string data, real after_us, real lasts_us, bit bad = 1'b0);
    dv_step s;
    string  item;
    s = add_step(STEP_PACKET);
    s.after_us = after_us;
    s.lasts_us = lasts_us;
    s.bad      = bad;
    item = "";
    for (int i = 0; i <= data.len(); i++) begin
      if (i == data.len() || data.substr(i, i) == " ") begin
        if (item != "") s.data.push_back(word_t'(item.atohex()));
        item = "";
      end else begin
        item = {item, data.substr(i, i)};
      end
    end
  endfunction

  protected function void pause(real us);
    dv_step s;
    s = add_step(STEP_WAIT);
    s.lasts_us = us;
  endfunction

  protected function void control(dv_step_e kind);      // STEP_OPEN, STEP_CLOSE, STEP_RESET
    dv_step s;
    s = add_step(kind);
  endfunction

  protected function void access(dv_step_e kind, bus_dir_e dir, addr_t addr, data_t value, bus_resp_e resp);      // STEP_BUS, STEP_IN, STEP_OUT
    dv_step s;
    s = add_step(kind);
    s.dir   = dir;
    s.addr  = addr;
    s.value = value;
    s.resp  = resp;
  endfunction

  // ---------------- how a checker is driven; the project overrides these for another type of checker ----------------
  virtual function void start_checker(uvm_component unit);      // as right after a reset
    base_packet_subscriber p;
    base_scoreboard        b;
    if ($cast(p, unit))      p.activate();
    else if ($cast(b, unit)) b.on_reset();
    else no_way(unit);
  endfunction

  virtual function void stop_checker(uvm_component unit);       // nothing more is sent
    base_packet_subscriber p;
    if ($cast(p, unit)) p.deactivate();
  endfunction

  virtual function void deliver_packet(uvm_component unit, packet_txn t);
    base_packet_subscriber p;
    if ($cast(p, unit)) p.write(t);
    else no_way(unit);
  endfunction

  virtual function void deliver_access(uvm_component unit, dv_step_e kind, bus_txn t);
    base_scoreboard b;
    if (!$cast(b, unit)) no_way(unit);
    else if (kind == STEP_IN)  b.write_dv_in(t);
    else if (kind == STEP_OUT) b.write_dv_out(t);
    else                       b.write_dv_bus(t);
  endfunction

  protected function void no_way(uvm_component unit);
    `uvm_fatal("DV_CTEST", $sformatf("%s is neither a base_packet_subscriber nor a base_scoreboard for this kind of step. See CHECKER_BASE in settings.sh", unit.get_type_name()))
  endfunction
  // -------------------------------------------------------------------------------------------------------------------

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    cases();
    m_catcher = new("dv_case_catcher");
    m_catcher.owner = this;
    uvm_report_cb::add(null, m_catcher);
    foreach (m_cases[i]) m_cases[i].unit = create_checker($sformatf("c%0d_%s", i + 1, source));
  endfunction

  // Called for every error. 1: it came from a copy of the checker and was counted for its case.
  function bit belongs_to_case(string path, string message);
    string own;
    if (!m_started) return 1'b0;
    foreach (m_cases[i]) begin
      own = m_cases[i].unit.get_full_name();
      if (path != own && !(path.len() > own.len() && path.substr(0, own.len()) == {own, "."})) continue;
      if (m_cases[i].counting || m_check_phase) begin
        m_cases[i].n_errors++;
        if (m_cases[i].n_errors <= 3) m_cases[i].messages = {m_cases[i].messages, (m_cases[i].n_errors == 1) ? "" : " // ", message};
      end
      return 1'b1;
    end
    return 1'b0;
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #1us;
    m_started = 1'b1;
    m_running = m_cases.size();
    foreach (m_cases[i]) begin
      automatic dv_case c = m_cases[i];
      fork
        play(c);
      join_none
    end
    wait (m_running == 0);
    #1ns;
    m_check_phase = 1'b1;
    phase.drop_objection(this);
  endtask

  local task play(dv_case c);
    dv_step    s;
    packet_txn p;
    bus_txn    b;
    realtime   previous, t_start, t_end;
    c.counting = 1'b1;
    previous   = $realtime;
    start_checker(c.unit);
    foreach (c.steps[k]) begin
      s = c.steps[k];
      case (s.kind)
        STEP_PACKET: begin
          t_start = previous + s.after_us * 1us;
          t_end   = t_start + s.lasts_us * 1us;
          if (t_end > $realtime) #(t_end - $realtime);
          p = packet_txn::type_id::create("p");
          p.data       = s.data;
          p.t_start    = t_start;
          p.t_end      = t_end;
          p.resolution = 1ps;
          p.err        = s.bad;
          deliver_packet(c.unit, p);
          previous = t_start;
        end
        STEP_WAIT:  #(s.lasts_us * 1us);
        STEP_CLOSE: stop_checker(c.unit);
        STEP_OPEN, STEP_RESET: begin
          if (s.kind == STEP_RESET) stop_checker(c.unit);
          start_checker(c.unit);
          previous = $realtime;
        end
        default: begin
          #10ns;
          b = bus_txn::type_id::create("b");
          b.dir  = s.dir;
          b.addr = s.addr;
          b.data = s.value;
          b.resp = s.resp;
          deliver_access(c.unit, s.kind, b);
        end
      endcase
    end
    stop_checker(c.unit);
    c.counting = 1'b0;
    m_running--;
  endtask

  // The scripts read these lines, so their format must not change
  virtual function void report_phase(uvm_phase phase);
    int unsigned n_wrong;
    super.report_phase(phase);
    m_started = 1'b0;
    n_wrong   = 0;
    foreach (m_cases[i]) begin
      `uvm_info("DV_CTEST", $sformatf("CASE %0d|%s|%s|%0d|%s", i + 1, m_cases[i].req_id, m_cases[i].expect_error ? "error" : "quiet", m_cases[i].n_errors, m_cases[i].messages), UVM_NONE)
      if (m_cases[i].expect_error != (m_cases[i].n_errors != 0)) begin
        n_wrong++;
        `uvm_error("DV_CTEST", $sformatf("[%s] case %0d (%s): expected %s, the checker %s", m_cases[i].req_id, i + 1, m_cases[i].name,
                   m_cases[i].expect_error ? "an error" : "no error", m_cases[i].expect_error ? "stayed quiet" : "gave an error"))
      end
    end
    `uvm_info("DV_COUNT", $sformatf("CHECKS_TOTAL=%0d FAILED=%0d", m_cases.size(), n_wrong), UVM_NONE)
  endfunction
endclass
DV_END_OF_FILE
put 'tb/dv_common/dv_checker_top.sv' b0cfd08ed1dd3dfe16be6ed7d670050b4b91c96fb38b069b828b5b45c67dfdb5 <<'DV_END_OF_FILE'
// Optional: a top module without the DUT, for tools/checker_test.sh (CHECKER_RUN_CMD in settings.sh). The clock of the normal testbench does
// not run here, so checkers with long periods (milliseconds) are tested in seconds. Add it to the compile list if you use it.
module dv_checker_top;
  timeunit 1ns;
  timeprecision 1ps;
  import uvm_pkg::*;
  import generated_test_pkg::*;
  initial run_test();
endmodule
DV_END_OF_FILE
put 'tb/dv_common/dv_common_pkg.sv' bddbe8d2ffca66d24298f75b935efc7e24966b007b71cfb2de925f0907fa77ea <<'DV_END_OF_FILE'
// Common DV layer: transactions, adapters, scoreboard, packet subscriber, check counters.
// Under configuration control: every change needs a new lock record (tools/lock.sh).
// The package does not depend on the project. The project environment imports it.
package dv_common_pkg;
  // Time checks depend on these units, so they are fixed here and not inherited from `timescale.
  timeunit 1ns;
  timeprecision 1ps;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  // PROJECT: bus address and data width
  parameter int DV_ADDR_W = 32;
  parameter int DV_DATA_W = 32;

  typedef logic [DV_ADDR_W-1:0] addr_t;
  typedef logic [DV_DATA_W-1:0] data_t;
  typedef logic [31:0]          word_t;    // one packet item: a byte or a 16/32-bit word

  typedef enum logic       {BUS_READ = 1'b0, BUS_WRITE = 1'b1} bus_dir_e;
  typedef enum logic       {RESP_OK  = 1'b0, RESP_ERR  = 1'b1} bus_resp_e;
  // PROJECT: illegal bus operations that send_error() can produce
  typedef enum int         {ERR_ADDR, ERR_SIZE, ERR_PROTOCOL}  bus_err_e;

  `include "dv_counter.svh"
  `include "bus_txn.svh"
  `include "packet_txn.svh"
  `include "dv_adapter.svh"
  `include "base_scoreboard.svh"
  `include "packet_watchdog.svh"
  `include "base_packet_subscriber.svh"
  `include "dv_checker_test.svh"
endpackage
DV_END_OF_FILE
put 'tb/dv_common/dv_counter.svh' c684834cec6bf7cf1753c76cc688ac3f80cb7efad636caf50bed3ed9e5568198 <<'DV_END_OF_FILE'
// Check counter. Every check reports here: checks inside a test, scoreboards, subscribers, SVA.
// The run scripts read these log lines, so their format must not change:
//   FIRST_CHECK <Req ID> <source>                          at the moment a checker checks a requirement for the first time
//   CHECKS_REQ <Req ID> <source>=<count> FAILED=<count>    at the end: which requirements this log checked
//   CHECKS_TOTAL=<count> FAILED=<count>
//   NOT_MEASURED <Req ID> <source> <what>
// source: "test" (check_* tasks) or the name of the checker, the same name as in the test case, or its full path
// (req_macros.svh). A test does not pass if its approved checker made no check for its requirement.
//
// The message of a check starts with its requirement: "[REQ-DEMO-003] PASS ..." or "[REQ-DEMO-003] FAIL ...".
// tools/req_log.sh lists which log checked which requirement.
//
// SVA: do not count in the pass action of "assert property", it can also run when the condition never occurs
// (vacuous pass). Count the moment the condition really occurs, and report the failure in the fail action:
//   a_check: assert property (p) else dv_counter::sva_fail("REQ-DEMO-003", "a_irq");
//   always @(posedge clk) if (rst_n && $rose(condition)) dv_counter::add("REQ-DEMO-003", 1'b1, "a_irq");
class dv_counter;
  static int unsigned total;
  static int unsigned failed;
  static int unsigned per_key[string];          // key: "<Req ID> <source>"
  static int unsigned per_key_failed[string];
  static int unsigned per_source[string];       // key: source
  static bit          source_known[string];
  static bit          reported;
  static int unsigned reported_total;

  static function void add(string req_id, bit ok, string source = "test");
    string k;
    k = {(req_id == "") ? "NO_REQ" : req_id, " ", source};
    if (!per_key.exists(k)) begin
      per_key[k]        = 0;
      per_key_failed[k] = 0;
      `uvm_info("DV_COUNT", {"FIRST_CHECK ", k}, UVM_NONE)
    end
    total++;
    per_key[k]++;
    if (!per_source.exists(source)) per_source[source] = 0;
    per_source[source]++;
    if (!ok) begin
      failed++;
      per_key_failed[k]++;
    end
  endfunction

  // One check for several requirements: "REQ-DEMO-003 REQ-DEMO-004"
  static function void add_all(string req_ids, bit ok, string source);
    string id;
    id = "";
    for (int i = 0; i <= req_ids.len(); i++) begin
      if (i == req_ids.len() || req_ids.substr(i, i) == " ") begin
        if (id != "") add(id, ok, source);
        id = "";
      end else begin
        id = {id, req_ids.substr(i, i)};
      end
    end
  endfunction

  // Checkers are identified by name in the log. If two had the same name, a working one would hide a dead one.
  static function void register_source(string source);
    if (source_known.exists(source))
      `uvm_fatal("DV_COUNT", $sformatf("two checkers are named '%s'. Give them different names in create(), for example %s_0 and %s_1", source, source, source))
    source_known[source] = 1'b1;
  endfunction

  // Number of checks this checker has made so far. The name also finds a checker that is counted under its full path
  static function int unsigned count(string source);
    int unsigned n;
    string       tail;
    n    = 0;
    tail = {".", source};
    foreach (per_source[s])
      if (s == source || (s.len() > tail.len() && s.substr(s.len() - tail.len(), s.len() - 1) == tail)) n += per_source[s];
    return n;
  endfunction

  // A measurement that is configured in a checker but never happened in this test
  static function void not_measured(string req_id, string source, string what);
    `uvm_info("DV_COUNT", $sformatf("NOT_MEASURED %s %s %s", req_id, source, what), UVM_NONE)
  endfunction

  static function void sva_fail(string req_id, string name);
    add(req_id, 1'b0, name);
    `uvm_error("DV_SVA", $sformatf("[%s] FAIL assertion %s", req_id, name))
  endfunction

  // To be called in report_phase of the test. A second call, for example from a base class, prints nothing new
  static function void report();
    if (reported && reported_total == total) return;
    reported       = 1'b1;
    reported_total = total;
    foreach (per_key[k])
      `uvm_info("DV_COUNT", $sformatf("CHECKS_REQ %s=%0d FAILED=%0d", k, per_key[k], per_key_failed[k]), UVM_NONE)
    `uvm_info("DV_COUNT", $sformatf("CHECKS_TOTAL=%0d FAILED=%0d", total, failed), UVM_NONE)
  endfunction
endclass
DV_END_OF_FILE
put 'tb/dv_common/dv_test_api.svh' fc58dff12fded9e83afe1b7c89b60cb3adfaac4b30e3d3dea7f1f630d7b2055a <<'DV_END_OF_FILE'
// The only interface that generated tests use. Under configuration control.
// A generated test only writes scenario(); reset, objections, counting and the "no checks" rule are here.
//
// dv_parent_test: the base test of the project. It is defined in one line before this file:
//   typedef project_base_test dv_parent_test;
//
// The prim_* tasks are written once per project in generated_base_test.svh, on top of the VIP.
// Tests cannot call them (check.sh rejects such a test).
virtual class dv_test_api extends dv_parent_test;

  local bus_resp_e m_resp;                 // response of the last bus access: tests read it with last_resp()
  int        drain_cycles = 20;            // cycles to wait at the end of the scenario for accesses in flight
  time       test_timeout = 10ms;          // UVM_FATAL if the test hangs. A longer test sets it in new()

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  // ============ PRIMITIVES (written once per project) ============
  // Leave out a primitive that the project does not use: a call gives a UVM_FATAL, it does not pass silently.
  protected virtual task prim_ready();                                              endtask  // wait until the environment is ready
  protected virtual task prim_reset(int cycles);                                    prim_missing("prim_reset"); endtask
  protected virtual task prim_wait(int cycles);                                     prim_missing("prim_wait");  endtask
  protected virtual task prim_write(addr_t addr, data_t data, output bus_resp_e resp);  resp = RESP_ERR; prim_missing("prim_write"); endtask
  protected virtual task prim_read(addr_t addr, output data_t data, output bus_resp_e resp); data = 'x; resp = RESP_ERR; prim_missing("prim_read"); endtask
  protected virtual task prim_error(bus_err_e kind, addr_t addr, data_t data, output bus_resp_e resp); resp = RESP_ERR; prim_missing("prim_error"); endtask
  protected virtual task prim_irq(int idx, output logic level);                     level = 1'bx; prim_missing("prim_irq"); endtask
  protected virtual task prim_set(string name, data_t value);                       prim_missing("prim_set"); endtask
  protected virtual task prim_get(string name, output data_t value);                value = 'x; prim_missing("prim_get"); endtask

  protected function void prim_missing(string name);
    `uvm_fatal("DV_API", $sformatf("%s is not implemented in this project (generated_base_test.svh)", name))
  endfunction

  // ============ STIMULUS TASKS ============
  task do_reset(int cycles = 10);
    packet_checks(1'b0);
    prim_reset(cycles);
    packet_checks(1'b1);
  endtask

  // No packet is awaited during reset. When reset ends, interfaces that start by themselves wait for their first packet.
  local function void packet_checks(bit on);
    base_packet_subscriber::set_all(on);
    packet_watchdog::set_all(on);
  endfunction

  local function void packet_check(string name, bit on);
    if (base_packet_subscriber::set_one(name, on)) return;
    if (packet_watchdog::set_one(name, on)) return;
    `uvm_fatal("DV_API", $sformatf("packets_on/off: there is no packet subscriber named '%s'", name))
  endfunction

  // Call right after the test opened a packet interface (wrote its enable bit): the first packet is awaited from here.
  function void packets_on(string name);
    packet_check(name, 1'b1);
  endfunction

  // Call after the test closed a packet interface: a packet that starts later is an error.
  function void packets_off(string name);
    packet_check(name, 1'b0);
  endfunction

  task wait_cycles(int n);
    prim_wait(n);
  endtask

  task bus_write(addr_t addr, data_t data);
    prim_write(addr, data, m_resp);
    `uvm_info("DV_API", $sformatf("bus_write addr=0x%0h data=0x%0h resp=%s", addr, data, m_resp.name()), UVM_MEDIUM)
  endtask

  task bus_read(addr_t addr, output data_t data);
    prim_read(addr, data, m_resp);
    `uvm_info("DV_API", $sformatf("bus_read addr=0x%0h data=0x%0h resp=%s", addr, data, m_resp.name()), UVM_MEDIUM)
  endtask

  function bus_resp_e last_resp();
    return m_resp;
  endfunction

  // Illegal bus access (undefined address, wrong size...). It drives a bad stimulus, it does not modify the RTL.
  task send_error(bus_err_e kind, addr_t addr, data_t data = '0);
    prim_error(kind, addr, data, m_resp);
    `uvm_info("DV_API", $sformatf("send_error kind=%s addr=0x%0h resp=%s", kind.name(), addr, m_resp.name()), UVM_MEDIUM)
  endtask

  // Waits for the interrupt, does NOT check. Use check_irq to check.
  task wait_irq(int idx, int max_cycles, output bit seen);
    logic level;
    seen = 1'b0;
    for (int i = 0; i <= max_cycles; i++) begin
      prim_irq(idx, level);
      if (level === 1'b1) begin
        seen = 1'b1;
        break;
      end
      if (i < max_cycles) prim_wait(1);
    end
  endtask

  // Waits until this checker (subscriber, scoreboard, SVA) has made at least 'count' new checks.
  // Does NOT check: it just returns on timeout. The checker itself reports a packet that never arrives.
  task wait_checks(string source, int count, int max_cycles);
    int unsigned base;
    int          chunk, elapsed;
    base    = dv_counter::count(source);
    chunk   = (max_cycles > 1000) ? max_cycles / 1000 : 1;
    elapsed = 0;
    while (elapsed < max_cycles && dv_counter::count(source) < base + count) begin
      prim_wait(chunk);
      elapsed += chunk;
    end
    `uvm_info("DV_API", $sformatf("wait_checks %s: %0d checks in %0d cycles", source, dv_counter::count(source) - base, elapsed), UVM_MEDIUM)
  endtask

  task set_input(string name, data_t value);
    prim_set(name, value);
  endtask

  task get_output(string name, output data_t value);
    prim_get(name, value);
  endtask

  // ============ CHECK TASKS: the first argument is always the Req ID ============
  function void check_eq(string req_id, string what, data_t act, data_t exp);
    result(req_id, (act === exp) && !$isunknown(exp), $sformatf("%s expected=0x%0h actual=0x%0h", what, exp, act));
  endfunction

  task check_reg(string req_id, addr_t addr, data_t exp, data_t mask = '1);
    data_t act;
    bus_read(addr, act);
    result(req_id, ((act & mask) === (exp & mask)) && !$isunknown(exp & mask) && (m_resp === RESP_OK),
           $sformatf("reg[0x%0h] mask=0x%0h expected=0x%0h actual=0x%0h resp=%s",
                     addr, mask, exp & mask, act & mask, m_resp.name()));
  endtask

  // Response of the last bus access
  function void check_resp(string req_id, bus_resp_e exp);
    result(req_id, m_resp === exp, $sformatf("resp expected=%s actual=%s", exp.name(), m_resp.name()));
  endfunction

  // The interrupt must come within [min_cycles, max_cycles] after the call.
  task check_irq(string req_id, int idx, int min_cycles, int max_cycles);
    logic level;
    int   elapsed;
    elapsed = -1;
    for (int i = 0; i <= max_cycles; i++) begin
      prim_irq(idx, level);
      if (level === 1'b1) begin
        elapsed = i;
        break;
      end
      if (i < max_cycles) prim_wait(1);
    end
    result(req_id, (elapsed >= 0) && (elapsed >= min_cycles),
           $sformatf("irq[%0d] expected=%0d..%0d cycles actual=%0d (-1: never)", idx, min_cycles, max_cycles, elapsed));
  endtask

  // The interrupt must stay 0 for this many cycles.
  task check_no_irq(string req_id, int idx, int cycles);
    logic level;
    int   first;
    first = -1;
    for (int i = 0; i <= cycles; i++) begin
      prim_irq(idx, level);
      if (level !== 1'b0) begin
        first = i;
        break;
      end
      if (i < cycles) prim_wait(1);
    end
    result(req_id, first < 0, $sformatf("irq[%0d] expected=0 for %0d cycles, first violation at cycle %0d (-1: none)", idx, cycles, first));
  endtask

  task check_output(string req_id, string name, data_t exp, data_t mask = '1);
    data_t act;
    prim_get(name, act);
    result(req_id, ((act & mask) === (exp & mask)) && !$isunknown(exp & mask),
           $sformatf("%s expected=0x%0h actual=0x%0h", name, exp & mask, act & mask));
  endtask

  local function void result(string req_id, bit ok, string text);
    dv_counter::add(req_id, ok);
    if (ok) `uvm_info("DV_CHECK", $sformatf("[%s] PASS %s", req_id, text), UVM_LOW)
    else    `uvm_error("DV_CHECK", $sformatf("[%s] FAIL %s", req_id, text))
  endfunction

  // ============ TEST FLOW ============
  virtual task scenario();
    `uvm_fatal("DV_API", "scenario() is not written")
  endtask

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this, "scenario");
    fork
      super.run_phase(phase);
      begin
        #(test_timeout);
        `uvm_fatal("DV_API", $sformatf("the test did not end within %0t (test_timeout)", test_timeout))
      end
    join_none
    prim_ready();
    packet_checks(1'b1);
    scenario();
    prim_wait(drain_cycles);
    phase.drop_objection(this, "scenario");
  endtask

  virtual function void check_phase(uvm_phase phase);
    super.check_phase(phase);
    if (dv_counter::total == 0) `uvm_error("DV_COUNT", "0 checks: this test did not check anything")
  endfunction

  virtual function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    dv_counter::report();
  endfunction
endclass
DV_END_OF_FILE
put 'tb/dv_common/generated_base_test.template.svh' 71bfec0f54a3ef384e5af86e157ebb36e9dc2b6218b4117ae4a70d08aa32b576 <<'DV_END_OF_FILE'
// TEMPLATE. Save a copy as generated_base_test.svh, fill it in on top of the VIP, review it and lock it.
// The /write-wrapper command drafts it from existing tests. Generated tests cannot modify this file.
class generated_base_test extends dv_test_api;
  `uvm_component_utils(generated_base_test)

  function new(string name = "generated_base_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  // Wait until clock and reset are ready and the VIP is configured.
  protected virtual task prim_ready();
    // TODO: for example, wait for the end of the first reset
  endtask

  protected virtual task prim_reset(int cycles);
    // TODO
  endtask

  protected virtual task prim_wait(int cycles);
    // TODO: repeat (cycles) @(posedge ...clk);
  endtask

  protected virtual task prim_write(addr_t addr, data_t data, output bus_resp_e resp);
    // TODO: VIP write sequence. resp is converted from the response of the VIP, never a constant RESP_OK.
  endtask

  protected virtual task prim_read(addr_t addr, output data_t data, output bus_resp_e resp);
    // TODO: VIP read sequence. data is the value seen on the bus.
  endtask

  // Leave out the primitives that are not used (prim_error, prim_irq, prim_set, prim_get):
  // the version in the parent class gives a UVM_FATAL if it is called.
endclass
DV_END_OF_FILE
put 'tb/dv_common/generated_test_pkg.template.sv' 09668f1665945909f5db2880098b9c4b8271e1e36861b292dfd080a486e836e1 <<'DV_END_OF_FILE'
// TEMPLATE. Save a copy as generated_test_pkg.sv and add it once to the compile list.
// Needs these include directories (+incdir): tb/dv_common, tests, prompt
package generated_test_pkg;
  timeunit 1ns;
  timeprecision 1ps;
  import uvm_pkg::*;
  import dv_common_pkg::*;
  import PROJECT_PKG::*;                   // PROJECT: package with the environment and the base test
  `include "uvm_macros.svh"

  typedef PROJECT_BASE_TEST dv_parent_test; // PROJECT: base test of the project

  `include "constants.svh"                 // register addresses and bits (prompt/)
  `include "dv_test_api.svh"
  `include "generated_base_test.svh"
  `include "generated_list.svh"            // tests/generated_list.svh: nightly.sh rewrites it for every test
endpackage
DV_END_OF_FILE
put 'tb/dv_common/packet_txn.svh' bafb7f7aa5599540fb61ddceb0a60820feeebee8a909ac6444ddf1b95d3dfe9f <<'DV_END_OF_FILE'
// Protocol-independent packet: content and time. For interfaces that send constant or periodic packets.
// (Register-type accesses use bus_txn.)
class packet_txn extends uvm_sequence_item;
  word_t   data[$];      // in the order seen on the line; one item is one byte or word, unused upper bits are 0
  realtime t_start;      // start of the packet, from the start function of the VIP
  realtime t_end;        // end of the packet, from the end function of the VIP
  realtime resolution;   // time unit of the VIP: measured times can be off by this much
  bit      err;          // 1 if the VIP reported the packet as bad (parity, CRC, framing...)

  int unsigned seen_by;  // number of subscribers that received it
  int unsigned owned_by; // number of subscribers that check it: is_mine() == 1

  `uvm_object_utils(packet_txn)

  function new(string name = "packet_txn");
    super.new(name);
  endfunction

  // A number that comes from the VIP has no unit: 5000 means 5ns from a VIP compiled with 1ps and 5us from one
  // compiled with 1ns. vip_unit_ps is the time unit of the VIP in ps (1ns: 1000, 1ps: 1).
  function void set_times(realtime start_raw, realtime end_raw, real vip_unit_ps);
    if (start_raw < 0 || end_raw < 0 || start_raw > 1.0e18 || end_raw > 1.0e18)
      `uvm_fatal("PACKET_TXN", "the VIP did not set the start or end time of the packet (-1). Use another time function")
    resolution = vip_unit_ps * 1ps;
    t_start    = start_raw * resolution;
    t_end      = end_raw * resolution;
  endfunction

  virtual function void do_copy(uvm_object rhs);
    packet_txn r;
    super.do_copy(rhs);
    if (!$cast(r, rhs)) `uvm_fatal("PACKET_TXN", "do_copy: type mismatch")
    data       = r.data;
    t_start    = r.t_start;
    t_end      = r.t_end;
    resolution = r.resolution;
    err        = r.err;
  endfunction

  virtual function string convert2string();
    return $sformatf("%0d items [%s] start=%0.3fus end=%0.3fus err=%0b", data.size(), content(), t_start / 1us, t_end / 1us, err);
  endfunction

  function string content();
    string s;
    s = "";
    foreach (data[i]) begin
      if (i == 16) begin
        s = {s, " ..."};
        break;
      end
      s = {s, (i == 0) ? "" : " ", $sformatf("%0h", data[i])};
    end
    return s;
  endfunction
endclass
DV_END_OF_FILE
put 'tb/dv_common/packet_watchdog.svh' 99c8d09df7d7aa3b9a1e3790c133481078ee83b38bc5141f21ec270186d8349a <<'DV_END_OF_FILE'
// Detects packets that never arrive. Why it is needed: write() is only called when a packet arrives. If none
// arrives, no check in a subscriber runs and the test would pass silently.
//
// base_packet_subscriber has one inside. To add it to an existing subscriber:
//   build_phase : watchdog = packet_watchdog::type_id::create("watchdog", this);
//                 watchdog.configure_us("REQ-...", get_name(), first_max, period_max, duration_max);
//   write()     : watchdog.packet_seen();
//
// Times are plain numbers in microseconds: 200ns -> 0.2, 50ms -> 50000. Do not write "2.1us": a time value loses its
// unit when it is passed from one package to another, so it is off by 1000 if their time units differ.
//
// When it starts: in tests based on dv_test_api, automatically after each reset. A test that drives reset itself calls
// deactivate() when reset starts and activate() when it ends. If nobody does, the test ends with a UVM_ERROR.
// If an enable bit, not reset, opens the interface: set start_after_reset = 0, the test calls packets_on("<name>").
class packet_watchdog extends uvm_component;
  `uvm_component_utils(packet_watchdog)

  int unsigned n_missing;
  int unsigned max_messages      = 3;    // then silent, so the log does not fill up; the report has the total
  bit          start_after_reset = 1'b1; // 1: the interface starts by itself after reset
  bit          has_owner         = 1'b0; // 1: inside a base_packet_subscriber
  static packet_watchdog registry[string];

  local string   m_req;
  local string   m_source;
  local realtime m_first;            // max time from activate() to the first packet. 0: not checked
  local realtime m_period;           // max time from one packet to the next. 0: not checked
  local realtime m_duration;         // duration of a packet: packet_seen() is called when the packet ends
  local bit      m_ever_started;
  local bit      m_active;           // there is a reference time and a packet is awaited
  local bit      m_is_first;
  local realtime m_ref;              // time of activate() or of the last packet_seen()

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  // Give 0 for a time that is not checked
  function void configure_us(string req_id, string source, real first_max, real period_max, real duration_max);
    m_req      = req_id;
    m_source   = source;
    m_first    = first_max * 1us;
    m_period   = period_max * 1us;
    m_duration = duration_max * 1us;
    dv_counter::register_source(source);
    registry[source] = this;
  endfunction

  function void activate();
    m_ref          = $realtime;
    m_is_first     = 1'b1;
    m_active       = 1'b1;
    m_ever_started = 1'b1;
  endfunction

  function void deactivate();
    m_active = 1'b0;
  endfunction

  function void packet_seen();
    m_ref          = $realtime;
    m_is_first     = 1'b0;
    m_active       = 1'b1;
    m_ever_started = 1'b1;
  endfunction

  // Both are called by dv_test_api. A watchdog inside a base_packet_subscriber is controlled by its owner.
  static function void set_all(bit on);
    foreach (registry[k]) begin
      if (registry[k].has_owner) continue;
      if (!on)                                registry[k].deactivate();
      else if (registry[k].start_after_reset) registry[k].activate();
    end
  endfunction

  static function bit set_one(string name, bit on);    // 0 if there is no watchdog with this name
    if (!registry.exists(name)) return 1'b0;
    if (on) registry[name].activate();
    else    registry[name].deactivate();
    return 1'b1;
  endfunction

  // Limit that applies now. The period limit is used for the first packet if it has no limit of its own.
  local function realtime limit();
    return (m_is_first && m_first > 0) ? m_first : m_period;
  endfunction

  virtual task run_phase(uvm_phase phase);
    realtime shortest;
    string   since;
    shortest = (m_period > 0 && (m_first <= 0 || m_period < m_first)) ? m_period : m_first;
    if (shortest <= 0) return;       // no limit given, nothing to watch
    forever begin
      #(shortest / 8);
      if (m_active && limit() > 0) begin
        // Without a duration, wait one more limit: a packet cannot last longer than its own period.
        if ($realtime > m_ref + limit() + ((m_duration > 0) ? m_duration : limit())) begin
          n_missing++;
          dv_counter::add(m_req, 1'b0, m_source);
          since = "end of last packet";
          if (m_is_first) since = "start";
          if (n_missing <= max_messages)
            `uvm_error("DV_PACKET", $sformatf("[%s] FAIL %s: packet missing. %s %0.3fus, limit %0.3fus, now %0.3fus",
                       m_req, m_source, since, m_ref / 1us, limit() / 1us, $realtime / 1us))
          m_ref += limit();          // wait for the next one
        end
      end
    end
  endtask

  virtual function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    if (!has_owner)
      `uvm_info("DV_PACKET", $sformatf("SUBSCRIBER %s watchdog missing=%0d limits: first=%0.3fus period=%0.3fus duration=%0.3fus",
                m_source, n_missing, m_first / 1us, m_period / 1us, m_duration / 1us), UVM_NONE)
  endfunction

  virtual function void check_phase(uvm_phase phase);
    super.check_phase(phase);
    if (start_after_reset && !m_ever_started) begin
      dv_counter::add(m_req, 1'b0, m_source);
      `uvm_error("DV_PACKET", $sformatf("[%s] FAIL %s: no packet arrived and activate() was never called, so this interface was not checked. If the test drives reset itself, call activate() when reset ends", m_req, m_source))
    end
  endfunction
endclass
DV_END_OF_FILE
put 'tb/dv_common/req_macros.svh' 8a97b8d77af756d172af9a88d0c89721ea6761d03232f1f36a5079614a0112f3 <<'DV_END_OF_FILE'
// UVM messages with the requirement they belong to, for checkers that do not come from the base classes, for example an existing subscriber.
// Each one takes the place of a UVM message. It keeps the ID and the text, puts the requirement in front and counts the check:
//   `uvm_error(get_full_name(), "wrong data")   becomes   `req_error("REQ-DEMO-006", get_full_name(), "wrong data")
//   UVM_ERROR status_sub.svh(42) @ 1250000: uvm_test_top.env.status_sub [uvm_test_top.env.status_sub] [REQ-DEMO-006] FAIL wrong data
//
//   `req_error, `req_fatal   a check that failed
//   `req_info                a check that passed
//   `req_passed              a check that passed and has no message of its own: if (a !== b) `req_error(...) else `req_passed("REQ-DEMO-006")
//   `req_warning             only puts the requirement in front, does not count
//   `req_check               all in one, for new code: `req_check("REQ-DEMO-006", a === b, "data")
// Several requirements: "REQ-DEMO-006 REQ-DEMO-007"
//
// tools/req_ids.sh puts them into an existing file. The compile list needs dv_common_pkg.sv before the package of the environment, and
// report_phase of the base test one line, so that the log ends with the number of checks of each requirement:
//   dv_common_pkg::dv_counter::report();
`ifndef REQ_MACROS_SVH
`define REQ_MACROS_SVH

`define req_error(REQ, ID, MSG) \
  begin \
    dv_common_pkg::dv_counter::add_all(REQ, 1'b0, get_full_name()); \
    `uvm_error(ID, $sformatf("[%s] FAIL %s", REQ, MSG)) \
  end

`define req_fatal(REQ, ID, MSG) \
  begin \
    dv_common_pkg::dv_counter::add_all(REQ, 1'b0, get_full_name()); \
    `uvm_fatal(ID, $sformatf("[%s] FAIL %s", REQ, MSG)) \
  end

`define req_info(REQ, ID, MSG, VERBOSITY) \
  begin \
    dv_common_pkg::dv_counter::add_all(REQ, 1'b1, get_full_name()); \
    `uvm_info(ID, $sformatf("[%s] PASS %s", REQ, MSG), VERBOSITY) \
  end

`define req_warning(REQ, ID, MSG) \
  begin \
    `uvm_warning(ID, $sformatf("[%s] %s", REQ, MSG)) \
  end

`define req_passed(REQ) \
  begin \
    dv_common_pkg::dv_counter::add_all(REQ, 1'b1, get_full_name()); \
  end

`define req_check(REQ, OK, MSG) \
  begin \
    if (OK) `req_info(REQ, get_full_name(), MSG, UVM_LOW) \
    else    `req_error(REQ, get_full_name(), MSG) \
  end

`endif
DV_END_OF_FILE
put 'tests/examples/example_constant_packet.svh' 513ad8f0b146c65580b0d8d59540b48304ccdd1bcf199ebc53c961176ce691da <<'DV_END_OF_FILE'
// Test case : example_constant_packet
// Req       : REQ-DEMO-006
// Example from the made-up project. Delete it once the project has its own clean examples.
// status_sub does the measuring (content, period, first packet). The test sets up the condition and waits for
// enough packets.
class example_constant_packet extends generated_base_test;
  `uvm_component_utils(example_constant_packet)

  function new(string name = "example_constant_packet", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task scenario();
    data_t value;

    // 3 checks per packet: content, period, duration. 30 checks = 10 packets
    wait_checks("status_sub", 30, 5000);

    // Period and content must also hold while there is register traffic
    repeat (100) begin
      bus_write(ADDR_PERIOD, $urandom());
      bus_read(ADDR_PERIOD, value);
      wait_cycles($urandom_range(30, 1));
    end

    // Reset while packets flow: a cut-off packet does not count, the first packet is awaited again
    wait_cycles($urandom_range(300, 0));
    do_reset($urandom_range(40, 5));
    wait_checks("status_sub", 30, 5000);
  endtask
endclass
DV_END_OF_FILE
put 'tests/examples/example_irq_timing.svh' d184c63aa078a651a7661c3222b7cde8603655b599d11ae0e2158415cbbba562 <<'DV_END_OF_FILE'
// Test case : example_irq_timing
// Req       : REQ-DEMO-003
// Example from the made-up project. Delete it once the project has its own clean examples.
class example_irq_timing extends generated_base_test;
  `uvm_component_utils(example_irq_timing)

  function new(string name = "example_irq_timing", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task scenario();
    int period;
    // The requirement does not fix the period, so it is random
    repeat (5) begin
      period = $urandom_range(40, 8);
      bus_write(ADDR_PERIOD, data_t'(period));
      bus_write(ADDR_CTRL, BIT_EN | BIT_IRQ_EN);

      // irq must stay 0 while DONE is 0 (4 cycles: measurement margin of the write access)
      check_no_irq("REQ-DEMO-003", IRQ_TIMER, period - 4);
      // The interrupt must come. The a_irq assertion measures the 2-cycle limit between DONE and irq,
      // the range here only shows that the interrupt arrived.
      check_irq("REQ-DEMO-003", IRQ_TIMER, 0, 8);
      check_reg("REQ-DEMO-003", ADDR_STATUS, BIT_DONE);

      // irq returns to 0 after DONE is cleared
      bus_write(ADDR_STATUS, BIT_DONE);
      wait_cycles(3);
      check_no_irq("REQ-DEMO-003", IRQ_TIMER, 10);
    end
  endtask
endclass
DV_END_OF_FILE
put 'tests/examples/example_register_table.svh' 4746e668671aa5052fb3f51aba075f0ceeb8cfba6c0006a9bf05c55a86bf0645 <<'DV_END_OF_FILE'
// Test case : example_register_table
// Req       : REQ-DEMO-001 REQ-DEMO-008
// Example from the made-up project, for projects WITHOUT a register model: one test covers all plain registers.
// The rows come from the register document. With a register model, use the UVM built-in sequences instead
// (uvm_reg_hw_reset_seq, uvm_reg_bit_bash_seq).
class example_register_table extends generated_base_test;
  `uvm_component_utils(example_register_table)

  typedef struct {
    string req;
    addr_t addr;
    data_t reset;      // value after reset
    data_t rw;         // bits that read back as written
    data_t zero;       // bits that always read 0
    data_t avoid;      // bits that start something when written (enable, W1C): always written as 0 here
    data_t last;       // last value written
  } row_t;
  row_t rows[$];

  function new(string name = "example_register_table", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  function void add_row(string req, addr_t addr, data_t reset, data_t rw, data_t zero, data_t avoid);
    row_t r;
    r.req   = req;
    r.addr  = addr;
    r.reset = reset;
    r.rw    = rw;
    r.zero  = zero;
    r.avoid = avoid;
    r.last  = '0;
    rows.push_back(r);
  endfunction

  task write_row(int i, data_t value);
    rows[i].last = value & ~rows[i].avoid;
    bus_write(rows[i].addr, rows[i].last);
  endtask

  task read_row(int i);
    check_reg(rows[i].req, rows[i].addr, rows[i].last & rows[i].rw, rows[i].rw | rows[i].zero);
  endtask

  task check_reset_values();
    foreach (rows[i]) check_reg(rows[i].req, rows[i].addr, rows[i].reset, rows[i].rw | rows[i].zero);
  endtask

  virtual task scenario();
    //       requirement     address      reset  rw             zero           avoid
    add_row("REQ-DEMO-001", ADDR_PERIOD, 32'h0, 32'h0000_FFFF, 32'hFFFF_0000, 32'h0);
    add_row("REQ-DEMO-008", ADDR_CTRL,   32'h0, BIT_IRQ_EN,    32'h0,         BIT_EN);

    check_reset_values();

    // Each register: all ones, all zeros, then one bit at a time
    foreach (rows[i]) begin
      write_row(i, '1);
      read_row(i);
      write_row(i, '0);
      read_row(i);
      for (int b = 0; b < DV_DATA_W; b++) begin
        write_row(i, data_t'(1) << b);
        read_row(i);
      end
    end

    // Addresses do not alias: write random values to all, then read all
    repeat (5) begin
      foreach (rows[i]) write_row(i, data_t'({$urandom(), $urandom()}));
      foreach (rows[i]) read_row(i);
    end

    // Reset while the registers are not zero
    foreach (rows[i]) write_row(i, '1);
    do_reset($urandom_range(20, 3));
    check_reset_values();
  endtask
endclass
DV_END_OF_FILE
put 'tools/checker_test.awk' 85add04567aefdfab5e688180115796852639cd5025c0e37c32b1f8cdb094e55 <<'DV_END_OF_FILE'
# checker_test.awk: reads the case list of a checker (checker_tests/<checker>.cases). Called by checker_test.sh.
# MODE=check : problems, "E|W <code> <args...>" with tabs; the texts are in checker_test.sh. The limits are worked out again from the
#              requirement text here, without a model, and compared with the cases
# MODE=show  : for each case "<number> <expect> <requirement> <name> <nearest quiet case> <what is different> <why>"; steps of the quiet ones follow
# MODE=sv    : body of cases() for the generated test
# Environment: REQS (requirements of the list), TEXTS (their texts: "<ID><tab><text on one line>")
function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
function problem(kind, code, a, b, c) { if (MODE == "check") print kind "\t" code "\t" a "\t" b "\t" c; if (kind == "E") wrong = 1 }
function time_us(s,   v) {      # "2.09 us" -> 2.09, "" if it is no time
  s = trim(tolower(s)); gsub(/\302\265|\316\274/, "u", s)
  if (s !~ /^[0-9]+([.][0-9]+)? *(ps|ns|us|ms|s)$/) return ""
  v = s + 0; sub(/^[0-9.]+ */, "", s); return v * (s == "ps" ? 1e-6 : (s == "ns" ? 1e-3 : (s == "us" ? 1 : (s == "ms" ? 1e3 : 1e6)))) }
function short(v) { v = sprintf("%.6f", v); sub(/0+$/, "", v); sub(/[.]$/, "", v); return v }
function real(v) { v = short(v); return (v ~ /[.]/ ? v : v ".0") }
function number(s) { return s ~ /^(0[xX][0-9A-Fa-f_]+|[0-9]+|[0-9]*\047[hdb][0-9A-Fa-f_]+|[A-Za-z_][A-Za-z0-9_]*)$/ }
function sv_number(s) { if (s ~ /^0[xX]/) return "\047h" substr(s, 3); return s }
function add(text,   k) { k = ++steps[N]; step[N, k] = text; return k }

# ---- the limits that follow from the text of a requirement -------------------------------------------------------------------------
function lim(kind, v, phrase) { if (v > 0 && !((r, kind, short(v)) in has_limit)) { has_limit[r, kind, short(v)] = 1; nl++; l_req[nl] = r; l_kind[nl] = kind; l_value[nl] = v; phrase = trim(phrase); gsub(/~/, "+/-", phrase); if (phrase ~ /\(/ && phrase !~ /\)/) phrase = phrase ")"; l_text[nl] = phrase } }
function first_time(s) { return match(s, /[0-9]+([.][0-9]+)? *(ns|us|ms|s)([^a-z]|$)/) ? time_us(substr(s, RSTART, RLENGTH - (substr(s, RSTART + RLENGTH - 1, 1) ~ /[a-z0-9]/ ? 0 : 1))) : "" }
function limits(t,   s, x, p, v, w) {
  s = tolower(t); gsub(/\302\265|\316\274/, "u", s); gsub(/\302\261|\+ *\/ *-|\+-/, "~", s); gsub(/\342\200\223/, "-", s)
  while (match(s, /[0-9],[0-9][0-9]?[^0-9]/)) s = substr(s, 1, RSTART) "." substr(s, RSTART + 2)
  T = "[0-9]+([.][0-9]+)? *(ns|us|ms|s)"; TOL = "[^0-9a-z~]*((with )?(a )?tolerance( of)?[^0-9a-z~]*)?~ *"
  x = s; while (match(x, T TOL "[0-9]+([.][0-9]+)? *%")) {      # 2 us (+/-5%)
    p = substr(x, RSTART, RLENGTH); x = substr(x, RSTART + RLENGTH); v = first_time(p); w = p; sub(/.*~ */, "", w); w += 0; lim("lower", v * (1 - w / 100), p); lim("upper", v * (1 + w / 100), p) }
  x = s; while (match(x, T TOL T)) {                          # 2 us +/- 100 ns
    p = substr(x, RSTART, RLENGTH); x = substr(x, RSTART + RLENGTH); v = first_time(p); w = p; sub(/.*~ */, "", w); w = first_time(w " "); lim("lower", v - w, p); lim("upper", v + w, p) }
  x = s; while (match(x, "between [0-9]+([.][0-9]+)? *(ns|us|ms|s)? *and " T)) {
    p = substr(x, RSTART, RLENGTH); x = substr(x, RSTART + RLENGTH); w = p; sub(/.* and /, "", w); v = p; sub(/^between /, "", v); sub(/ *and .*/, "", v); if (v !~ /[a-z]/) { w2 = w; sub(/^[0-9.]+/, "", w2); v = v w2 }
    lim("lower", time_us(v), p); lim("upper", time_us(w), p) }
  x = s; gsub(/(not|no) (less|shorter|earlier) than/, "", x)
  while (match(x, "(within|at most|(not|no) (more|later|longer|greater) than|less than|shorter than|earlier than|maximum( of)?|max[.]?|up to|not exceed|by) *(a |an |the )?" T)) {
    p = substr(x, RSTART, RLENGTH); x = substr(x, RSTART + RLENGTH); lim("upper", first_time(p " "), p) }
  x = s; gsub(/(not|no) (more|later|longer|greater) than/, "", x)
  while (match(x, "(at least|(not|no) (less|shorter|earlier) than|more than|longer than|greater than|later than|minimum( of)?|min[.]?) *(a |an |the )?" T)) {
    p = substr(x, RSTART, RLENGTH); x = substr(x, RSTART + RLENGTH); lim("lower", first_time(p " "), p) }
}

# ---- what is different between two cases -------------------------------------------------------------------------------------------
function items(a, b,   x, y, i, n, m, s) {      # two packets: which items differ
  n = split(a, x, " "); m = split(b, y, " "); if (n != m) return " [" a "] -> [" b "]"
  for (i = 1; i <= n; i++) if (x[i] != y[i]) { s = s (s == "" ? "" : ",") " item " i ": " x[i] " -> " y[i]; ndiff++ } ndiff--; return s }
function difference(q, c,   i, j, a, b, s, d, n, x, y) {      # D: text, returns the number of differences
  ndiff = 0; D = ""; n = steps[q]; i = j = 1
  while (i <= n || j <= steps[c]) {
    if (i <= n && j <= steps[c] && step[q, i] == step[c, j]) { i++; j++; continue }
    split(step[q, i], x, "|"); split(step[c, j], y, "|"); s = ""
    if (j == steps[c] && y[1] == "wait" && x[1] != "wait") { ndiff++; D = D (D == "" ? "" : "; ") "then nothing for " y[2] " us"; break }      # the rest never comes
    if (i <= n && j <= steps[c] && x[1] == y[1] && x[1] !~ /^(open|close|reset)$/) {
      if (x[1] == "packet") {
        if (x[2] != y[2]) { ndiff++; s = s "," items(x[2], y[2]) } if (x[3] != y[3]) { ndiff++; s = s ", after " x[3] " -> " y[3] " us" }
        if (x[4] != y[4]) { ndiff++; s = s ", lasts " x[4] " -> " y[4] " us" } if (x[5] != y[5]) { ndiff++; s = s (y[5] ? ", bad" : ", not bad") }
      } else if (x[1] == "wait") { ndiff++; s = ", " x[2] " -> " y[2] " us" }
      else { if (x[2] != y[2]) { ndiff++; s = s ", " x[2] " -> " y[2] } if (x[3] != y[3]) { ndiff++; s = s ", address " x[3] " -> " y[3] }
             if (x[4] != y[4]) { ndiff++; s = s ", data " x[4] " -> " y[4] } if (x[5] != y[5]) { ndiff++; s = s ", " x[5] " -> " y[5] } }
      sub(/^, */, "", s); D = D (D == "" ? "" : "; ") word(x[1]) " " j ": " s; i++; j++; continue }
    if (j > steps[c] || (i < n && step[q, i + 1] == step[c, j])) { ndiff++; D = D (D == "" ? "" : "; ") "no " word(x[1]) " " i; i++; continue }
    ndiff++; D = D (D == "" ? "" : "; ") "+ " text_of(c, j); j++ }
  return ndiff }
function word(kind) { return kind == "bus" ? "access" : kind }
function text_of(c, k,   f) {
  split(step[c, k], f, "|")
  if (f[1] == "packet") return "packet " f[2] ", after " f[3] " us, lasts " f[4] " us" (f[5] ? ", bad" : "")
  if (f[1] == "wait") return "wait " f[2] " us"
  if (f[1] ~ /^(open|close|reset)$/) return f[1]
  return (f[1] == "bus" ? "" : f[1] " ") f[2] " " f[3] " = " f[4] (f[5] == "error" ? ", error" : "") }
function nearest(c,   q, d, best) { near = 0; best = 1e9
  for (q = 1; q <= N; q++) if (expect[q] == "quiet") { d = difference(q, c) + (req[q] == req[c] ? 0 : 0.5); if (d < best) { best = d; near = q } }
  if (near) best = difference(near, c); return best }

BEGIN { MODE = ENVIRON["MODE"]; n = split(ENVIRON["REQS"], a, " "); for (i = 1; i <= n; i++) known[a[i]] = 1
  while ((getline l < ENVIRON["TEXTS"]) > 0) { i = index(l, "\t"); text[substr(l, 1, i - 1)] = substr(l, i + 1) } }
{ sub(/\r$/, ""); line = $0; sub(/^[ \t]*[-*][ \t]+/, "", line); line = trim(line); if (line == "" || line ~ /^#/ || line ~ /^```/) next
  i = index(line, ":"); key = tolower(trim(substr(line, 1, i ? i - 1 : 0))); value = trim(substr(line, i + 1))
  if (key ~ /^(checker|requirements|approved_by|approval_date|approved_sha)$/) next
  if (key == "case") { N++; name[N] = value; gsub(/["\\|]/, "\047", name[N]); at[N] = NR; next }
  if (!i || !N) { problem("E", "line", NR, line); next }
  if (key == "req") { req[N] = value; next }
  if (key == "expect") { expect[N] = tolower(value); next }
  if (key == "why") { why[N] = value; next }
  n = split(value, f, "|"); for (i = 1; i <= n; i++) f[i] = trim(f[i]); bad = 0; times = 1; ok = 1
  if (key == "packet") {
    d = toupper(f[1]); gsub(/0X/, "", d); gsub(/[ ,]+/, " ", d); if (d !~ /^[0-9A-F]+( [0-9A-F]+)*$/) ok = 0; after = lasts = ""
    for (i = 2; i <= n; i++) { v = f[i]
      if (sub(/^after /, "", v)) after = time_us(v); else if (sub(/^lasts /, "", v)) lasts = time_us(v); else if (v == "bad") bad = 1; else if (sub(/^times /, "", v) && v ~ /^[0-9]+$/ && v + 0 >= 1 && v + 0 <= 200) times = v + 0; else ok = 0 }
    if (after == "" || lasts == "") ok = 0
    if (!ok) { problem("E", "packet", NR, line); next }
    for (i = 1; i <= times; i++) { if (last_kind == "packet" && steps[N] && after < last_lasts) problem("E", "overlap", NR, name[N]); add("packet|" d "|" short(after) "|" short(lasts) "|" bad); last_kind = "packet"; last_lasts = lasts }
    next }
  last_kind = key
  if (key == "wait") { v = time_us(value); if (v == "") problem("E", "time", NR, line); else add("wait|" short(v)); next }
  if (key ~ /^(open|close|reset)$/) { add(key); next }
  if (key ~ /^(write|read)$/) { kind = "bus"; dir = key; v = f[1] }
  else if (key ~ /^(in|out)$/ && match(f[1], /^(write|read) /)) { kind = key; dir = trim(substr(f[1], 1, RLENGTH)); v = substr(f[1], RLENGTH + 1) }
  else { problem("E", "line", NR, line); next }
  i = index(v, "="); a1 = trim(substr(v, 1, i ? i - 1 : 0)); a2 = trim(substr(v, i + 1)); resp = (n > 1 ? tolower(f[2]) : "ok")
  if (!i || !number(a1) || !number(a2) || resp !~ /^(ok|error)$/ || n > 2) { problem("E", "access", NR, line); next }
  add(kind "|" dir "|" a1 "|" a2 "|" resp)
}
END {
  if (!N) { problem("E", "empty"); exit }
  for (c = 1; c <= N; c++) { sig = ""; for (k = 1; k <= steps[c]; k++) sig = sig "/" step[c, k]
    if (!(req[c] in known)) problem("E", "req", name[c], req[c]); if (expect[c] !~ /^(quiet|error)$/) problem("E", "expect", name[c]); if (!steps[c]) problem("E", "steps", name[c])
    if (sig in seen) { if (expect[seen[sig]] != expect[c]) problem("E", "contrary", name[seen[sig]], name[c]); else problem("W", "twice", name[seen[sig]], name[c]) } else seen[sig] = c
    count[req[c], expect[c]]++ }
  if (wrong && MODE != "check") exit
  if (MODE == "check") {
    for (r in known) { if (!count[r, "quiet"]) problem("E", "no_quiet", r); if (!count[r, "error"]) problem("E", "no_error", r) }
    for (r in known) limits(text[r])
    for (i = 1; i <= nl; i++) { inside = outside = 0; v = l_value[i]
      for (c = 1; c <= N; c++) for (k = 1; k <= steps[c]; k++) { split(step[c, k], f, "|"); if (f[1] == "packet") for (j = 3; j <= 4; j++) {
        if (l_kind[i] == "upper") { if (expect[c] == "quiet" && f[j] >= 0.9 * v && f[j] <= v * (1 + 1e-6)) inside = 1; if (expect[c] == "error" && f[j] > v * (1 + 1e-6) && f[j] <= 1.1 * v) outside = 1 }
        else { if (expect[c] == "quiet" && f[j] >= v * (1 - 1e-6) && f[j] <= 1.1 * v) inside = 1; if (expect[c] == "error" && f[j] < v * (1 - 1e-6) && f[j] >= 0.9 * v) outside = 1 } } }
      if (packets() && !inside) problem("W", "inside_" l_kind[i], short(v), l_req[i], l_text[i]); if (packets() && !outside) problem("W", "outside_" l_kind[i], short(v), l_req[i], l_text[i]) }
    for (c = 1; c <= N; c++) if (expect[c] == "error" && steps[c]) { d = nearest(c); if (near && d > 1) problem("W", "several", name[c], D) }
    if (packets()) { found = 0; for (c = 1; c <= N; c++) if (expect[c] == "error") for (k = 1; k <= steps[c]; k++) if (step[c, k] ~ /^wait/) found = 1; if (!found) problem("W", "never") }
  }
  if (MODE == "show") for (c = 1; c <= N; c++) { near = 0; D = ""; if (expect[c] == "error") nearest(c)
    print c "\t" expect[c] "\t" req[c] "\t" name[c] "\t" near "\t" (D == "" ? "-" : D) "\t" (why[c] == "" ? "-" : why[c]); if (!near) for (k = 1; k <= steps[c]; k++) print "\t" text_of(c, k) }
  if (MODE == "sv") for (c = 1; c <= N; c++) { printf "    add_case(\"%s\", \"%s\", 1\047b%d);\n", name[c], req[c], (expect[c] == "error")
    for (k = 1; k <= steps[c]; k++) { split(step[c, k], f, "|")
      if (f[1] == "packet") printf "    packet(\"%s\", %s, %s%s);\n", f[2], real(f[3]), real(f[4]), (f[5] ? ", 1\047b1" : "")
      else if (f[1] == "wait") printf "    pause(%s);\n", real(f[2])
      else if (f[1] ~ /^(open|close|reset)$/) printf "    control(STEP_%s);\n", toupper(f[1])
      else printf "    access(STEP_%s, BUS_%s, addr_t\047(%s), data_t\047(%s), RESP_%s);\n", toupper(f[1]), toupper(f[2]), sv_number(f[3]), sv_number(f[4]), (f[5] == "error" ? "ERR" : "OK") } }
}
function packets(   c, k) { if (is_packet == "") { is_packet = 0; for (c = 1; c <= N; c++) for (k = 1; k <= steps[c]; k++) if (step[c, k] ~ /^packet/) is_packet = 1 } return is_packet }
DV_END_OF_FILE
put 'tools/checker_test.sh' 51c62939a4083d1809bc346d3210d3397431e94dd7ec70cfb482b8d43e2f03a4 <<'DV_END_OF_FILE'
#!/usr/bin/env bash
# checker_test.sh "<checker>" [--class <class>]   tests a checker on its own before it is locked: made-up packets or bus accesses go into it,
#                              the DUT and the VIP take no part. <checker>: as in the test cases, e.g. "subscriber status_sub"
#   1. shows the list of cases next to the requirement; a person approves it: checker_tests/draft/<name>.cases -> checker_tests/<name>.cases
#   2. writes a test from the list, compiles and runs it. No model is involved from here on
#   3. compares: did the checker stay quiet or report an error where the list says so -> checker_tests/<name>.result.md and <name>.log
#   tools/lock.sh wants a passed result for the file it locks.
# checker_test.sh --form <name> <REQ...>          requirement texts and the format of the list, for the command /test-checker
. "$(dirname "$0")/common.sh"
T=checker_tests
tmp=$(mktemp -d) || exit 1; trap 'rm -rf "$tmp"' EXIT

# ---------------------------------------------- Class and files of a checker ----
class_of() {  # <name>: class of the instance, from the create("<name>") line
  # shellcheck disable=SC2086
  grep -rhE "::type_id::create[[:space:]]*\([[:space:]]*\"$1\"" $TB_DIRS --include='*.sv' --include='*.svh' 2>/dev/null | grep -v '^[[:space:]]*//' |
    sed -E 's/::type_id::create.*//; s/.*[^A-Za-z0-9_:#(),]([A-Za-z_][A-Za-z0-9_:]*([[:space:]]*#\([^()]*\))?)$/\1/; s/^[[:space:]]+//' | sort -u
}
# shellcheck disable=SC2086
file_of() { grep -rlE "^[[:space:]]*(virtual[[:space:]]+)?class[[:space:]]+$1([^A-Za-z0-9_]|$)" $TB_DIRS --include='*.sv' --include='*.svh' 2>/dev/null | head -1; }      # <class>
parent_of() { sed -n -E "s/^[[:space:]]*(virtual[[:space:]]+)?class[[:space:]]+$1([^A-Za-z0-9_].*)?[[:space:]]extends[[:space:]]+([A-Za-z0-9_]+).*/\3/p" "$2" | head -1; }      # <class> <file>
files_of() {  # <class>: its file and those of its parent classes in the project. The common layer has its own lock
  local c=${1%%[ #]*} f n=0
  while [ -n "$c" ] && f=$(file_of "$c") && [ -n "$f" ] && [ "$n" -lt 9 ]; do case "$f" in *dv_common/*) return ;; esac; printf '%s\n' "$f"; c=$(parent_of "$c" "$f"); n=$((n + 1)); done
}

if [ "${1:-}" = --form ]; then      # for the model
  [ $# -ge 3 ] || { echo 'Usage: tools/checker_test.sh --form <name> <REQ...>'; exit 1; }
  for_model; name=$2; shift 2
  for r in "$@"; do [ -f "req/$r.txt" ] || { echo "req/$r.txt does not exist"; continue; }; echo "Requirement $r:"; sed 's/^/  /' "req/$r.txt"; l=$(rs_related "$r"); [ -z "$l" ] || { echo '  Rows of the RS around it:'; printf '%s\n' "$l" | sed 's/^/    /'; }; done
  c=$(class_of "$name" | head -1); f=$(file_of "${c:-none}"); b=$([ -z "$f" ] || parent_of "$c" "$f")
  echo; echo 'Format of the file, one line for each field:'
  printf '  checker: %s\n  requirements: %s\n\n' "$(case "$b" in base_scoreboard) echo "scoreboard $name" ;; *) echo "subscriber $name" ;; esac)" "$*"
  if [ "$b" != base_scoreboard ]; then cat <<'END'
  case: period just above the upper limit
  req: REQ-X-001
  expect: error
  why: 10 ms +5 % is 10.5 ms, 10.6 ms is outside
  packet: 5A 02 | after 10 ms | lasts 0.3 ms
  packet: 5A 02 | after 10.6 ms | lasts 0.3 ms

Steps for packets:
  packet: <items in hexadecimal> | after <time> | lasts <time>       after: from the start of the packet before it to the start of this one; for the first packet
                                                                     from the end of reset. lasts: from its start to its end. Units: ns, us, ms, s
  ... | times 3          the same packet three times                 ... | bad      the VIP reports it as bad (parity, CRC)
  wait: <time>           nothing comes during this time              close: / open:  the interface is closed or opened                 reset:
END
  fi
  [ "$b" = base_packet_subscriber ] || cat <<'END'
  case: a value that was not written is read back
  req: REQ-X-002
  expect: error
  why: the register has to give back what was written
  write: ADDR_X = 0x12
  read: ADDR_X = 0x13

Steps for bus accesses, as the monitor would report them: address = data
  write: 0x10 = 0x12          read: 0x10 = 0x12          read: 0x99 = 0x0 | error          the access got an error response          reset:
  Data path (input and output are different interfaces): in: write 0x0 = 0x55          out: write 0x0 = 0x55
  Names of prompt/constants.svh can be used for addresses and data.
END
  exit 0
fi

name=$(printf '%s' "${1:-}" | one_line); class=''; [ "${2:-}" != --class ] || class=${3:-}
printf '%s' "$name" | grep -q -x -E '(scoreboard|subscriber) [A-Za-z0-9_]+' || die 'Usage: %s' 'tools/checker_test.sh "subscriber <name>" | "scoreboard <name>"'
n=${name#* }; draft="$T/draft/$n.cases"; list="$T/$n.cases"; mkdir -p "$T/draft" log

# ---------------------------------------------- 1. The list, approved by a person ----
content() { grep -v -E '^(approved_by|approval_date|approved_sha):' "$1" | tr -d '\r' | sed 's/[[:space:]]*$//'; }
field() { sed -n "s/^$1:[[:space:]]*//p" "$list" 2>/dev/null | head -1 | tr -d '\r'; }
src=$list; [ ! -f "$draft" ] || src=$draft
[ -f "$src" ] || die 'there is no list of cases for this checker. In OpenCode: %s' "/test-checker $n <Req IDs>"
text=$(as_utf8 "$src" | turkish | head -5); [ -z "$text" ] || { printf '%s\n' "$text"; die 'the list goes into the records, write it in English: %s' "$src"; }
content "$src" > "$tmp/list"
reqs=$( { sed -n 's/^requirements:[[:space:]]*//p' "$tmp/list" | tr ', ' '\n\n'; sed -n 's/^req:[[:space:]]*//p' "$tmp/list"; } | grep -v '^$' | sort -u | tr '\n' ' ')
for r in $reqs; do [ -f "req/$r.txt" ] || die '%s does not exist' "req/$r.txt"; printf '%s\t%s\n' "$r" "$(one_line < "req/$r.txt")"; done > "$tmp/texts" || exit 1
cases() { REQS="$reqs" TEXTS="$tmp/texts" MODE="$1" awk -f tools/checker_test.awk "$tmp/list"; }

errors=0
E() { errors=$((errors + 1)); printf '  '; say "$@"; }
W() { printf '  '; say "$@"; }
check_list() {
  local code a b c y r
  while IFS=$'\t' read -r _ code a b c; do
    case "$code" in
      empty)    E 'ERROR: the list has no case' ;;
      line)     E 'ERROR: line %s cannot be read: %s' "$a" "$b" ;;
      packet)   E 'ERROR: line %s: a packet is written as "A5 01 | after 2 us | lasts 0.1 us": %s' "$a" "$b" ;;
      time)     E 'ERROR: line %s: no time with a unit (ns, us, ms, s): %s' "$a" "$b" ;;
      access)   E 'ERROR: line %s: an access is written as "read: 0x10 = 0x12", with "| error" for an error response: %s' "$a" "$b" ;;
      overlap)  E 'ERROR: line %s (%s): the packet starts before the one before it has ended' "$a" "$b" ;;
      req)      E 'ERROR: case "%s": %s is not one of the requirements of the list' "$a" "${b:-req}" ;;
      expect)   E 'ERROR: case "%s": expect has to be quiet or error' "$a" ;;
      steps)    E 'ERROR: case "%s" has no step' "$a" ;;
      contrary) E 'ERROR: the cases "%s" and "%s" send the same, but one expects an error and the other does not' "$a" "$b" ;;
      no_quiet) E 'ERROR: %s has no quiet case: a checker that always reports an error would pass' "$a" ;;
      no_error) E 'ERROR: %s has no error case: a checker that never reports an error would pass' "$a" ;;
      twice)    W 'WARNING: the cases "%s" and "%s" are the same' "$a" "$b" ;;
      inside_*) W 'WARNING: limit %s us (%s, "%s"): no quiet case just inside it' "$a" "$b" "$c" ;;
      outside_*) W 'WARNING: limit %s us (%s, "%s"): no error case just outside it' "$a" "$b" "$c" ;;
      several)  W 'WARNING: case "%s": more than one thing is different from the nearest quiet case (%s). An error does not show which check found it' "$a" "$b" ;;
      never)    W 'WARNING: no case in which a packet stops coming (wait)' ;;
    esac
  done < <(cases check)
  for y in tc/*/*.yaml; do      # requirements that rely on this checker
    [ -f "$y" ] && [ "$(yaml_get "$y" checker | one_line)" = "$name" ] || continue
    for r in $(req_ids "$y"); do case " $reqs " in *" $r "*) ;; *) printf '%s %s\n' "$r" "$(tc_name "$y")" ;; esac; done
  done | sort -u > "$tmp/untested"
  while read -r r y; do W 'WARNING: %s relies on this checker for %s, but the list has no case for it' "$y" "$r"; done < "$tmp/untested"
}
show_list() {
  local r c expect req title near diff why
  while IFS=$'\t' read -r r text; do printf '\n%s\n  | %s\n' "$r" "$text"; done < "$tmp/texts"; printf '\n'
  while IFS= read -r l; do case "$l" in $'\t'*) printf '        %s\n' "${l#?}"; continue ;; esac
    IFS=$'\t' read -r c expect req title near diff why <<< "$l"
    printf '%3s. ' "$c"; if [ "$expect" = quiet ]; then say 'no error   %s  %s' "$req" "$title"; else say 'ERROR      %s  %s' "$req" "$title"; fi
    [ "$near" = 0 ] || { printf '        '; say 'like %s, but: %s' "$near" "$diff"; }
    [ "$why" = - ] || printf '        (%s)\n' "$why"
  done < <(cases show)
}
sum=$(content "$src" | sha256sum | cut -d' ' -f1)
if [ "$src" = "$list" ] && [ "$(field approved_sha)" = "$sum" ]; then
  check_list > "$tmp/remarks"; [ "$errors" = 0 ] || { cat "$tmp/remarks"; exit 1; }
  say 'The list was approved by %s on %s' "$(field approved_by)" "$(field approval_date)"
else
  echo "===== $name"; show_list; printf '\n'; check_list
  [ "$errors" = 0 ] || die 'correct these first: %s' "$src"
  by_person; printf '\n'; say 'Does the requirement say so for every line: no error there, an error there? [y/n]'; read -r answer
  case " $(local_text 'y yes') " in *" $(printf '%s' "${answer:-none}" | tr 'A-Z' 'a-z') "*) ;; *) echo; say 'Not approved. To correct it: %s' "$src"; exit 1 ;; esac
  { cat "$tmp/list"; printf '\napproved_by: %s\napproval_date: %s\napproved_sha: %s\n' "$(person)" "$(now)" "$sum"; } > "$tmp/approved"
  sum=$(content "$tmp/approved" | sha256sum | cut -d' ' -f1); sed -i "s/^approved_sha:.*/approved_sha: $sum/" "$tmp/approved"
  cat "$tmp/approved" > "$list"; rm -f "$draft"; errors=0; SCREEN_OUT=0 check_list > "$tmp/remarks"
fi

# ---------------------------------------------- 2. The test ----
[ -n "$class" ] || { class=$(class_of "$n"); case "$class" in *$'\n'*) die 'more than one class is created with the name %s: %s. Give one: --class <class>' "$n" "$(printf '%s' "$class" | tr '\n' ' ')" ;; esac; }
[ -n "$class" ] || die 'there is no create("%s") in %s. Is the checker connected in the environment? If its name is put together there, give the class: --class <class>' "$n" "$TB_DIRS"
files=$(files_of "$class"); [ -n "$files" ] || die 'the class %s was not found below %s' "$class" "$TB_DIRS"
exec 9> log/.nightly.lock; flock -n 9 || die 'another nightly.sh is running'
t="ct_$n"; d="log/$t"; mkdir -p "$d" tests/generated
{ cat <<END
// Written by tools/checker_test.sh from $list, do not edit.
class $t extends ${CHECKER_BASE:-dv_checker_test};
  \`uvm_component_utils($t)
  function new(string name = "$t", uvm_component parent = null);
    super.new(name, parent);
    source = "$n";
  endfunction
  virtual function uvm_component create_checker(string name);
    return $class::type_id::create(name, this);
  endfunction
  virtual function void cases();
END
  cases sv; printf '  endfunction\nendclass\n'; } > "tests/generated/$t.svh"
# shellcheck disable=SC2046
restore() { rm -f "tests/generated/$t.svh"; write_list $(good_tests); }
trap 'restore; rm -rf "$tmp"' EXIT
write_list "$t"; say 'Compiling and running %s cases with %s' "$(cases show | grep -c '^[0-9]')" "$class"
./compile.sh > "$d/compile.txt" || { cat "$d/compile.txt"; cp "tests/generated/$t.svh" "$d/"; exit 1; }
cp "tests/generated/$t.svh" "$d/"; RUN_CMD=${CHECKER_RUN_CMD:-$RUN_CMD}; run_seed "$t" 1 "$d/seed_1.log" '' test "$reqs"
[ "$L_RESULT" != INFRA ] || die '%s' "$L_REASON"

# ---------------------------------------------- 3. The result ----
tr -d '\r' < "$d/seed_1.log" | sed -n 's/.*\[DV_CTEST\] CASE //p' > "$tmp/seen"
[ -s "$tmp/seen" ] || { say 'The test did not get to its end: %s' "$L_REASON"; [ -z "$L_FIRST" ] || printf '  %s\n' "$L_FIRST"; say 'Log: %s' "$d/seed_1.log"; exit 1; }
{ cases show | grep '^[0-9]'; echo ---; cat "$tmp/seen"; } | PATTERN="$REQ_PATTERN" N="$n" awk '
  /^---$/ { second = 1; next }
  !second { split($0, a, "\t"); n++; for (i = 1; i <= 7; i++) c[n, i] = a[i]; next }
  { i = index($0, "|"); k = substr($0, 1, i - 1) + 0; s = substr($0, i + 1); for (i = 1; i <= 2; i++) s = substr(s, index(s, "|") + 1); i = index(s, "|"); count = substr(s, 1, i - 1) + 0; m = substr(s, i + 1)
    gsub("c[0-9]+_" ENVIRON["N"], ENVIRON["N"], m); got = (count ? "error" : "quiet"); ok = (got == c[k, 2] ? "ok" : (count ? "false_alarm" : "missed"))
    # An error for another requirement does not show that this one is checked
    x = m; ids = ""; while (match(x, ENVIRON["PATTERN"])) { ids = ids " " substr(x, RSTART, RLENGTH) " "; x = substr(x, RSTART + RLENGTH) }
    if (ok == "ok" && count && ids != "" && !index(ids, " " c[k, 3] " ")) ok = "other_requirement"
    done[k] = 1; sub(/ \/\/ .*/, "", m); print k "\t" ok "\t" c[k, 2] "\t" got "\t" c[k, 3] "\t" c[k, 4] "\t" c[k, 5] "\t" c[k, 6] "\t" (m == "" ? "-" : m) }
  END { for (k = 1; k <= n; k++) if (!(k in done)) print k "\tno_result\t" c[k, 2] "\t-\t" c[k, 3] "\t" c[k, 4] "\t" c[k, 5] "\t" c[k, 6] "\t-" }' > "$tmp/result"
total=$(wc -l < "$tmp/result"); good=$(awk -F'\t' '$2 == "ok"' "$tmp/result" | wc -l); verdict=FAIL; [ "$good" != "$total" ] || [ "$L_RESULT" != PASS ] || verdict=PASS
printf '\n'
while IFS=$'\t' read -r k ok expect _ req title _ _ message; do
  printf '%3s. ' "$k"
  case "$ok" in
    ok) say 'ok         %s' "$title" ;;
    missed) say 'MISSED     %s: the checker reported no error' "$title" ;;
    false_alarm) say 'FALSE ALARM %s: the checker reported an error for a sequence that is right' "$title" ;;
    other_requirement) say 'NOT PROVEN %s: the error is for another requirement than %s' "$title" "$req" ;;
    *) say 'NO RESULT  %s' "$title" ;;
  esac
  [ "$message" = - ] || printf '        %s\n' "${message:0:200}"
done < "$tmp/result"

cp "$d/seed_1.log" "$T/$n.log"
cell() { printf '%s' "$1" | tr '|' '/'; }
# shellcheck disable=SC2086
common_layer() { find $TB_DIRS -path '*dv_common/*' -type f -name '*.sv*' ! -name '*template*' 2>/dev/null | sort | xargs cat | sha256sum | cut -c1-16; }
{ printf '# Test of a checker: %s\n\n' "$name"
  printf 'Made-up packets or accesses were given to the checker, the DUT took no part. "quiet": the sequence follows the requirement, the checker must report no error. "error": exactly this must be reported.\n\n'
  printf '| | |\n| --- | --- |\n| Result | %s, %s of %s cases as expected |\n| Date | %s |\n| Run by | %s |\n| Cases approved by | %s, %s |\n' "$verdict" "$good" "$total" "$(now)" "$(person)" "$(field approved_by)" "$(field approval_date)"
  printf '| Class | `%s` |\n| Common layer | sha256 %s |\n| Simulator | %s |\n| Command | `%s` |\n| Log | %s |\n\n' "$class" "$(common_layer)" \
    "$(vsim_version)" "$(k=${RUN_CMD//@TEST@/$t}; printf '%s' "${k//@SEED@/1}")" "$T/$n.log"
  printf '| # | Requirement | Case | What is sent | Expected | Observed | | Message of the checker |\n| --- | --- | --- | --- | --- | --- | --- | --- |\n'
  while IFS=$'\t' read -r k ok expect got req title near diff message; do
    sent="as case $near, but: $diff"; [ "$near" != 0 ] || sent=$(cases show | K="$k" awk -F'\t' '/^[0-9]/ { on = ($1 == ENVIRON["K"]); next } on { print $2 }' | paste -sd';' - | sed 's/;/; /g')
    printf '| %s | %s | %s | %s | %s | %s | %s | %s |\n' "$k" "$req" "$(cell "$title")" "$(cell "$sent")" "$expect" "$got" "$ok" "$(cell "$message")"
  done < "$tmp/result"
  printf '\n## Requirements\n\n'; while IFS=$'\t' read -r r text; do printf -- '- %s: %s\n' "$r" "$text"; done < "$tmp/texts"
  if [ -s "$tmp/remarks" ]; then printf '\n## Remarks of the script on the list\n\n'; sed 's/^ */- /' "$tmp/remarks"; fi
  printf '\n## Checksums (sha256)\n\n```\n'; for f in "$list" $files; do printf '%s  %s\n' "$(sha "$f")" "$f"; done; printf '```\n'
} > "$T/$n.result.md"

printf '\n'; say 'Result: %s of %s cases as expected, %s' "$good" "$total" "$T/$n.result.md"
if [ "$verdict" = PASS ]; then say 'The checker can be locked: %s' "tools/lock.sh \"$name\" \"<review number>\" $(printf '%s' "$files" | tr '\n' ' ')"; exit 0; fi
say 'Look at the requirement: either the checker is wrong or the line of the list. A wrong line is corrected in %s, then this script asks for your approval again' "$list"
exit 1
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
put 'tools/draft.sh' 0b7a4e116bf2dda9bd5fc8a89d6020ab5d832898ac1503882999f1dff691593c <<'DV_END_OF_FILE'
#!/usr/bin/env bash
# draft.sh [--not-in-vp] [--limit N] [REQ...]   drafts test cases from the requirements with the AI.
#          Without REQ: every requirement of the RS that has no test case (NO_TEST in settings.sh leaves out analysis and inspection).
#          --not-in-vp: only those that the VP does not list
# draft.sh --show <REQ...>        information used by the commands: text of the requirement, extra columns, related rows of the RS
# draft.sh --show-tc <REQ>        also: what the VP says about it, file names to use, locked checkers, example tests (used by /tc)
# draft.sh --show-vp <VP test>    text of a test of the VP and of the requirements under it (used by /vp-review)
# draft.sh --tc <tc>              information used by /tc-audit: content of the test case, and the VP test it belongs to
# draft.sh --text <tc...>         writes the req_text field from the RS, word for word, with the RS rows that the test case names
# draft.sh --review-reqs [REQ...] checks the requirements for testability -> log/req_review.csv
# draft.sh --review-vp [test...]  checks the tests of the VP against the RS -> vp/review.csv
. "$(dirname "$0")/common.sh"
prefix() { printf 'tc_%s' "$(printf '%s' "${1#[Rr][Ee][Qq]-}" | tr 'A-Z-' 'a-z_' | tr -c 'a-z0-9_' '_')"; }
set_text() {  # <yaml>
  local r t; t=$(mktemp)
  for r in $(req_ids "$1"); do [ -f "req/$r.txt" ] && cat "req/$r.txt"; done > "$t"
  if [ -s "$t" ]; then rs_quoted "$1" new >> "$t"; yaml_set_block "$1" req_text "$t"; fi
  rm -f "$t"
}
model_there() { tools/technique.sh sync > /dev/null; oc_ready analyst || { [ "$SCREEN_ERR" = 1 ] && L_REASON=$L_REASON_UI; die '%s' "$L_REASON"; }; ready=1; }
valid() { printf '%s' "$1" | grep -q -x -E "$REQ_PATTERN" || die "invalid Req ID: '%s'" "$1"; [ -f "req/$1.txt" ] || die '%s does not exist. First run: %s' "req/$1.txt" 'tools/split_reqs.sh'; }
show_req() {  # <req id>
  local related
  echo "Req ID: $1"; echo "Text:"; sed 's/^/  /' "req/$1.txt"
  if [ -s "req/$1.extra" ]; then echo "Extra information:"; sed 's/^/  /' "req/$1.extra"; fi
  related=$(rs_related "$1"); [ -z "$related" ] || { echo "Other rows of the RS that may belong to it (interface and register definitions, neighbors):"; printf '%s\n' "$related" | sed 's/^/  /'; }
}
vp_page() {  # <file of a VP test>: its text, the text of its requirements in the RS, and the files of the existing tests with this name
  local t r code; t=$(sed -n '1s/^VP test: //p' "$1"); show_vp "$t"
  echo; echo "=== Text of these requirements in the RS"
  for r in $(vp_reqs "$t"); do echo "$r"; sed 's/^/  /' "req/$r.txt" 2>/dev/null; done
  [ -n "$OLD_TESTS" ] || return 0
  # shellcheck disable=SC2086
  code=$(grep -rlF -e "$t" -e "$(printf '%s' "$t" | tr ' ' '_')" $OLD_TESTS 2>/dev/null | head -5)
  echo; echo "=== Files of the existing tests with this name: ${code:-none found}"
  # shellcheck disable=SC2086
  [ -z "$code" ] || echo "Req IDs that occur in them: $(grep -hoE "$REQ_PATTERN" $code | sort -u | tr '\n' ' ')"
}
case "${1:-}" in --show*|--tc) for_model ;; esac
case "${1:-}" in
  --show) shift; for r in "$@"; do valid "$r"; done; for r in "$@"; do show_req "$r"; echo; done; exit 0 ;;
  --show-tc)
    r=${2:-}; valid "$r"; show_req "$r"; echo
    if ! vp_there; then echo "Verification procedure (VP): none was read. Write vp_test: ''"
    elif [ -n "$(vp_of "$r")" ]; then
      echo "Verification procedure (VP). This requirement is listed under: $(vp_of "$r" | paste -sd'|' - | sed 's/|/ | /g')"
      vp_of "$r" | head -3 | while IFS= read -r t; do echo; show_vp "$t" "$r"; done
      csv_read vp/gaps.csv | R="$r" awk -F'\t' '$2 == ENVIRON["R"] && $1 == "TEXT DIFFERS" { print "A script found that the copy of the requirement in the VP is not the same as in the RS (" $4 "): " $5 }'
    else
      echo "Verification procedure (VP): THIS REQUIREMENT IS NOT IN THE VP. The tests in the VP and the requirements under them:"
      vp_tests | head -80 | while IFS= read -r t; do echo "  $t ($(vp_file "$t")): $(vp_reqs "$t" | tr '\n' ' ')"; done
    fi
    echo
    echo "File names: tc/draft/$(prefix "$r")_01.yaml, tc/draft/$(prefix "$r")_02.yaml, ..."
    old=$(ls tc/*/"$(prefix "$r")"_*.yaml 2>/dev/null); [ -n "$old" ] && printf 'These exist already (do not overwrite them, continue with the next number):\n%s\n' "$old"
    echo "Locked checkers: $(csv_read checker_locks.csv 2>/dev/null | cut -f1 | sort -u | grep -v -x common | sed 's/.*/`&`/' | tr '\n' ' ')"
    echo "Example tests: $(cd tests/examples 2>/dev/null && ls ./*.svh 2>/dev/null | sed 's|^\./||; s|\.svh$||' | tr '\n' ' ')"
    [ -z "$LIBRARY" ] || { echo; tools/library.sh match "$r"; }
    exit 0 ;;
  --show-vp)
    vp_there || die 'no VP was read yet: %s' 'tools/split_vp.sh <vp.csv>'
    f=$(vp_file "${2:-}"); [ -n "$f" ] || die "there is no test '%s' in the VP, see %s" "${2:-}" 'vp/tests.tsv'
    vp_page "$f"; exit 0 ;;
  --tc) d=$(tc_find "${2:-}") || exit 1; y="tc/$d/$2.yaml"; grep -v -E '^(#|approved_by:|approval_date:)' "$y" | tr -d '\r'
    t=$(yaml_get "$y" vp_test | one_line)
    if [ -n "$(vp_file "$t")" ]; then echo; echo "=== The VP test it belongs to (a guide for the steps, the RS is the source)"; show_vp "$t" "$(req_ids "$y" | head -1)"; fi
    exit 0 ;;
  --text) shift; for tc in "$@"; do d=$(tc_find "$tc") && set_text "tc/$d/$tc.yaml" && say '%s: req_text written from the list' "$tc"; done; exit 0 ;;
esac

if [ "${1:-}" = --review-vp ]; then      # without a name: every test that was not reviewed yet, or whose text (VP or RS) has changed since
  shift; vp_there || die 'no VP was read yet: %s' 'tools/split_vp.sh <vp.csv>'
  mkdir -p log/draft; oc_ready auditor || { [ "$SCREEN_ERR" = 1 ] && L_REASON=$L_REASON_UI; die '%s' "$L_REASON"; }
  if [ $# -gt 0 ]; then printf '%s\n' "$@"; else vp_tests; fi > log/.vp_todo; named=$#
  while IFS= read -r t <&8; do
    f=$(vp_file "$t"); [ -n "$f" ] || { say "there is no test '%s' in the VP, see %s" "$t" 'vp/tests.tsv'; continue; }
    t=$(sed -n '1s/^VP test: //p' "$f"); state=$(vp_page "$f" | sha256sum | cut -c1-8); a="log/draft/$(basename "$f" .txt).vp"
    todo=''; for r in $(vp_reqs "$t"); do [ "$named" = 0 ] && csv_read vp/review.csv | cut -f2,3,8 | grep -q -x -F -- "$(printf '%s\t%s\t%s' "$t" "$r" "$state")" || todo="$todo $r"; done
    [ -n "$todo" ] || continue
    oc_ask auditor "$AI_TIMEOUT" "$(expand_command .opencode/commands/vp-review.md "$(basename "$f" .txt)")" "$a.txt" "$a.err"
    n=0; open=''; read_n=0
    for r in $todo; do      # exactly the requirements under this test. One without a valid answer is not recorded and is asked again next time
      line=$(R="$r" awk -F'|' '{ sub(/\r$/, "") } $1 ~ /^(COVERED|PARTIAL|NOT COVERED|DIFFERENT|NO STEPS)$/ && $2 == ENVIRON["R"] && NF >= 3 { print; exit }' "$a.txt")
      [ -n "$line" ] || { open="$open $r"; continue; }
      IFS='|' read -r kind _ words gap add <<< "$line"; read_n=$((read_n + 1)); [ "$kind" = COVERED ] || n=$((n + 1))
      csv_add vp/review.csv 'date;vp_test;req;result;words_in_the_vp;what_is_missing;what_to_add;text_version' "$(now)" "$t" "$r" "$kind" "$words" "${gap:-}" "${add:-}" "$state"
    done
    [ "$read_n" = 0 ] || say '%s: %s problem(s)' "$t" "$n"
    [ -z "$open" ] || say '%s: no valid answer for%s, it will be asked again next time (%s)' "$t" "$open" "$a.txt"
  done 8< log/.vp_todo
  rm -f log/.vp_todo; say 'The list: %s' 'vp/review.csv'; exit 0
fi

REVIEW=0; limit=20
[ "${1:-}" = --review-reqs ] && { REVIEW=1; limit=100000; shift; }
only=0; [ "${1:-}" = --not-in-vp ] && { only=1; shift; vp_there || die 'no VP was read yet: %s' 'tools/split_vp.sh <vp.csv>'; }
[ "${1:-}" = --limit ] && { limit=$2; shift 2; }
selected=''
if [ $# -gt 0 ]; then selected="$*"; else
  for f in req/*.txt; do
    [ -f "$f" ] || die 'the folder req/ is empty. First run: %s' 'tools/split_reqs.sh'
    r=$(basename "$f" .txt)
    if [ "$REVIEW" = 1 ]; then csv_read log/req_review.csv 2>/dev/null | cut -f2 | grep -q -x -F -- "$r" || selected="$selected $r"; continue; fi
    no_test "$r" && continue
    [ "$only" = 1 ] && [ -n "$(vp_of "$r")" ] && continue
    ls tc/*/"$(prefix "$r")"_*.yaml > /dev/null 2>&1 || selected="$selected $r"
  done
fi
mkdir -p log/draft; i=0; ready=0
for r in $selected; do
  i=$((i + 1)); [ "$i" -le "$limit" ] || { say 'limit reached (%s), run it again for the rest' "$limit"; break; }
  if [ "$REVIEW" = 1 ]; then
    [ "$ready" = 1 ] || model_there
    oc_ask analyst "$AI_TIMEOUT" "$(expand_command .opencode/commands/req-review.md "$r")" "log/draft/$r.review.txt" "log/draft/$r.err"
    awk -F'|' -v r="$r" '{ sub(/\r$/, "") } ($1 == "PROBLEM" || $1 == "CLEAN") && $2 == r' "log/draft/$r.review.txt" > "log/draft/$r.lines"
    # Record nothing if there is no valid line: it must not look like "no problem", it is tried again next time
    [ -s "log/draft/$r.lines" ] || { say '%s: no valid answer, it will be tried again next time (%s)' "$r" "log/draft/$r.review.txt"; continue; }
    while IFS='|' read -r kind _ no where question; do
      csv_add log/req_review.csv 'date;req;result;question_no;place_in_text;question' "$(now)" "$r" "$kind" "$no" "$where" "$question"
    done < "log/draft/$r.lines"
    say '%s: %s problem(s)' "$r" "$(grep -c '^PROBLEM' "log/draft/$r.lines")"; continue
  fi
  o=$(prefix "$r")
  if [ -n "$LIBRARY" ] && new=$(tools/library.sh apply "$r"); then      # the same requirement was accepted before: no model is needed
    # shellcheck disable=SC2086
    { for y in $new; do set_text "$y"; done; tools/library.sh mark $new; say '%s: the test cases come from the library (%s), without the model' "$r" "$(lib_short "$(printf '%s' "$new" | head -1)")"; tools/yaml_check.sh $new; }
    continue
  fi
  [ "$ready" = 1 ] || model_there; manifest 'none' > log/.before_draft
  ask=$(expand_command .opencode/commands/tc.md "$r") || die '%s: the request could not be built' "$r"
  oc_ask analyst "$AI_TIMEOUT" "$ask" "log/draft/$r.txt" "log/draft/$r.err"; rc=$?
  bad=$(changed_outside log/.before_draft 'none'); rm -f log/.before_draft
  [ -z "$bad" ] || die '%s: a protected file changed during the AI call, stopped: %s' "$r" "$bad"
  new=$(ls tc/draft/"$o"_*.yaml 2>/dev/null)
  if [ -z "$new" ]; then say '%s: no draft (rc=%s), see %s' "$r" "$rc" "log/draft/$r.txt"; continue; fi
  for y in $new; do
    set_text "$y"; yaml_set "$y" approved_by ''; yaml_set "$y" approval_date ''
    x=''; t=''; for n in $(tc_techniques "$y"); do if technique_file "$n" > /dev/null; then x="${x:+$x, }$n"; else t="${t:+$t, }$n"; fi; done
    [ -z "$t" ] || { yaml_set "$y" technique "$x"; say 'Note: there is no technique with this name, taken out of %s: %s' "$(tc_name "$y")" "$t"; }
  done
  # shellcheck disable=SC2086
  if [ -n "$LIBRARY" ]; then tools/library.sh mark $new; known=$(lib_short "$(printf '%s' "$new" | head -1)"); [ -z "$known" ] || say '%s: %s' "$r" "$known"; fi
  # shellcheck disable=SC2086
  tools/yaml_check.sh $new
done
DV_END_OF_FILE
put 'tools/fail_digest.sh' 4c44f0a65b07a7de10486335af8b4cfff6ecc1c55f966797274857e88a86ce16 <<'DV_END_OF_FILE'
#!/usr/bin/env bash
# fail_digest.sh <tc>: everything needed to analyze a failing test in one output: result, log around the first error, test case, code.
. "$(dirname "$0")/common.sh"
[ $# -eq 1 ] || die 'Usage: %s' 'tools/fail_digest.sh <tc>'
for_model
tc=$(tc_name "$1"); state=$(tc_find "$tc") || exit 1; d="log/$tc"; t="tests/generated/$tc.svh"
echo "## Test case: $tc (state: $state)"
[ -f "$d/result.tsv" ] || { echo "There is no result of a run. Last outputs:"; tail -n 20 "$d"/{unauthorized,missing,check,compile}.txt 2>/dev/null; }
echo; echo "## Run"; grep -E '^(date|vsim|rtl|tb)=' "$d/info.txt" 2>/dev/null
[ -f "$d/result.tsv" ] && awk -F'\t' '{ printf "seed %s: %s UVM_ERROR=%s UVM_FATAL=%s checks=%s %s\n", $1, $2, $3, $4, $6, $7 }' "$d/result.tsv"
s=$(awk -F'\t' '$2 != "PASS" { print $1; exit }' "$d/result.tsv" 2>/dev/null)
if [ -n "$s" ]; then
  l="$d/seed_$s.log"; first=$(grep -a -n -m1 -E '^#?[[:space:]]*(UVM_(ERROR|FATAL)[^:]*[@(]|\*\* (Error|Fatal)|%Error)' "$l" | cut -d: -f1)
  k=${RUN_CMD//@TEST@/$tc}; echo "to reproduce: ${k//@SEED@/$s}"
  echo; echo "## Log: $l (first error in line ${first:-none}, up to 25 lines before and 10 after it)"
  from=$(grep -a -n -m1 '\[RNTST\]' "$l" | cut -d: -f1); from=${from:-1}      # do not show the compile lines before the test starts
  if [ -n "$first" ]; then [ $((first - 25)) -gt "$from" ] && from=$((first - 25)); [ "$from" -le "$first" ] || from=$first; sed -n "${from},$((first + 10))p" "$l" | tr -d '\r' | cut -c1-260; else tail -n 30 "$l" | tr -d '\r' | cut -c1-260; fi
  echo; echo "## All error lines (first 15)"; grep -a -E '^#?[[:space:]]*(UVM_(ERROR|FATAL)[^:]*[@(]|\*\* (Error|Fatal)|%Error)' "$l" | tr -d '\r' | cut -c1-260 | head -15
  echo; echo "## Figures of the checkers (same log)"; grep -a -o -E '(CHECKS_REQ|SCOREBOARD|SUBSCRIBER|NOT_MEASURED|ADAPTER) .*' "$l" | tr -d '\r'
fi
case "$state" in fail|not_compiled) echo; echo "## Group of this failure"; tools/triage.sh --about "$tc" ;; esac
echo; echo "## Content of the test case"; grep -v -E '^(#|approved_by:|approval_date:)' "tc/$state/$tc.yaml" | tr -d '\r'
[ -f "$t" ] && { echo; echo "## Test code: $t"; cat -n "$t" | tr -d '\r'; }
exit 0
DV_END_OF_FILE
put 'tools/independent.sh' 681d3910cd5e2979617d60ddfba756876c6f2750d18b7aa42e2ef25968ef0f37 <<'DV_END_OF_FILE'
#!/usr/bin/env bash
# independent.sh <tc> <reviewer> "<review record no. / note>": records the result of the independent review -> done
#   The reviewer cannot be the person who approved or accepted the test. If the review rejects the test, use ./reject.sh.
. "$(dirname "$0")/common.sh"
by_person
[ $# -eq 3 ] && [ -n "$2" ] && [ -n "$3" ] || die 'Usage: %s' 'tools/independent.sh <tc> <reviewer> "<review record no.>"'
need_english "$3"
tc=$(tc_name "$1"); state=$(tc_find "$tc") || exit 1
[ "$state" = independent_review ] || die '%s is not in independent_review (%s)' "$tc" "$state"
y="tc/$state/$tc.yaml"; t="tests/generated/$tc.svh"
acc=$(csv_read log/accepted.csv | awk -F'\t' -v t="$tc" '$2 == t' | tail -1)
[ -n "$acc" ] || die 'there is no record of %s in log/accepted.csv' "$tc"
lower() { printf '%s' "$1" | tr 'A-Z' 'a-z' | one_line; }
for k in "$(yaml_get "$y" approved_by)" "$(printf '%s' "$acc" | cut -f4)"; do
  [ "$(lower "$k")" != "$(lower "$2")" ] || die "'%s' approved or accepted this test and does not count as independent" "$2"
done
[ "$(printf '%s' "$acc" | cut -f5)" = "$(sha "$t")" ] || die 'the test has changed since it was accepted'
[ "$(printf '%s' "$acc" | cut -f6)" = "$(sha "$y")" ] || die 'the test case has changed since it was accepted'
csv_add log/independent_review.csv 'date;tc;reviewer;record;test_sha' "$(now)" "$tc" "$2" "$3" "$(sha "$t")"
tc_move "$tc" 'done' && echo "$tc -> done"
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
put 'tools/lang_check.sh' 8d2245609923fe3051cb35695248ec90355977d6d4ee0cae2808c27bd41bfa19 <<'DV_END_OF_FILE'
#!/usr/bin/env bash
# lang_check.sh [-v] [file or folder...]: finds Turkish text in evidence and in the testbench. Exit code 1 if there is any.
#   Without arguments: test cases, tests, testbench, review packets, official runs, records and logs.
#   Accepted: names of people and of VP tests, words in LANG_ALLOW (settings.sh) and the text of the RS, which is copied word for word.
#   The folder tr/ and log/archive are left out. Shows up to 5 different lines per file, -v shows all of them.
. "$(dirname "$0")/common.sh"
[ -f tr/words.txt ] || say 'Note: tr/words.txt is missing, only Turkish letters are searched'
MAX=5; [ "${1:-}" = -v ] && { MAX=1000000; shift; }
if [ $# -eq 0 ]; then
  # shellcheck disable=SC2086
  set -- tc tests/generated tests/examples prompt $TB_DIRS reviews official log checker_locks.csv
fi
tmp=$(mktemp -d) || exit 1; trap 'rm -rf "$tmp"' EXIT
{ cat req/*.txt; cut -f4 req/rows.tsv; } 2>/dev/null | sed -e 's/\r$//' -e 's/^[ \t]*//' -e 's/[ \t]*$//' | grep . | sort -u > "$tmp/req"
for a in "$@"; do
  a=${a%/}; own=none; [ -f "$a/tr/words.txt" ] && own=$a/tr      # the tr folder of this package, not a folder of the project
  if [ -d "$a" ]; then find "$a" \( -name .svn -o -name .git -o -path "$own" -o -path log/archive -o -path "$a/log/archive" \) -prune -o -type f -print 2>/dev/null; elif [ -f "$a" ]; then printf '%s\n' "$a"; fi
done | sort -u > "$tmp/files"

n_files=0; bad_files=0; bad_lines=0
while IFS= read -r f; do
  grep -Iq . "$f" 2>/dev/null || continue                 # empty or binary
  n_files=$((n_files + 1))
  as_utf8 "$f" | REQ="$tmp/req" awk '
    BEGIN { while ((getline l < ENVIRON["REQ"]) > 0) req[l] = 1 }
    { l = $0; sub(/\r$/, "", l); sub(/^[ \t]*(> ?)?[ \t]*(\[RS row [^]]*\] )?/, "", l); sub(/[ \t]*$/, "", l); if (l in req || l ~ /^library: .[a-z0-9_]+\/[0-9]+ /) print ""; else print }' |
  turkish > "$tmp/hits" || continue
  bad_files=$((bad_files + 1)); n=$(wc -l < "$tmp/hits"); bad_lines=$((bad_lines + n))
  say '%s: %s line(s)' "$f" "$n"
  # The same message at different times or with different numbers is shown once
  awk -v max="$MAX" '{ k = $0; sub(/^[0-9]+: /, "", k); gsub(/[0-9]+/, "#", k); if (!(k in c)) { order[++m] = k; first[k] = $0 } c[k]++ }
    END { for (i = 1; i <= m && i <= max; i++) printf "  %6dx  line %s\n", c[order[i]], first[order[i]]; if (m > max) printf "  ... +%d\n", m - max }' "$tmp/hits"
done < "$tmp/files"
if [ "$bad_lines" = 0 ]; then say 'No Turkish text, %s file(s) checked' "$n_files"; exit 0; fi
say 'Turkish text: %s line(s) in %s of %s file(s)' "$bad_lines" "$bad_files" "$n_files"
say 'If a word is a name in the design, add it to LANG_ALLOW in settings.sh'
exit 1
DV_END_OF_FILE
put 'tools/library.awk' d39469cc5665158f2b62833d0744d9f315fda43c21174e224a4545db1bf70510 <<'DV_END_OF_FILE'
# library.awk: compares requirement texts with those in the library. Called by library.sh.
# LIB (file)  : entry, places it was seen, places with an accepted test, text. A place is <project>__<Req ID>, places are separated with
#               spaces, columns with tabs, as in all lists here
# stdin       : requirement, interface, text. ALL requirements of the project: how common a word is depends on all of them
# ONLY        : " REQ-1 REQ-2 " these are compared, empty: all. LIMIT: %, below it a requirement is new
# WORDS       : optional, words of a second language for requirements that are not in English: number, unit, common or key, a tab, the words
# ME          : name of this project. The place of the requirement itself does not count as "seen before"; empty: it does
# Output      : requirement, interface, level, entry, %, places, projects, accepted tests, differences, important words, the text in words
# Levels      : SAME     the same words and values
#               VALUES   the same words, other numbers, units or names with "_"
#               SIMILAR  at least LIMIT % of the words are the same, rare words count more than common ones
#               NEW      everything else; the entry is the closest one
function stem(l) {      # the end of a word does not count: address, addresses. In Turkish the first 5 letters count
  if (l in SAMEWORD) return SAMEWORD[l]
  if (turkish) { if (match(l, /^([a-z]|[\300-\377][\200-\277]*)([a-z]|[\300-\377][\200-\277]*)([a-z]|[\300-\377][\200-\277]*)([a-z]|[\300-\377][\200-\277]*)([a-z]|[\300-\377][\200-\277]*)/)) return substr(l, 1, RLENGTH); return l }
  if (length(l) > 4 && !(l in KEY) && l !~ /(ss|us|is)$/) { sub(/(ing|ed|es|s)$/, "", l); if (length(l) > 4) sub(/e$/, "", l) }
  return l }
function joined(s,   o) { o = ""; while (match(s, /(CRC|RS|AES|SHA)-[0-9]/)) { o = o substr(s, 1, RSTART + RLENGTH - 3); s = substr(s, RSTART + RLENGTH - 1) } return o s }      # CRC-16 is one word
function words(s, R, C, S,   n, t, l, x, last) {      # R: the words, C: their kind (n number, u unit, @ name, w word, o sign), S: what is compared
  n = 0; last = ""; turkish = (s ~ /\304[\237\261\260]|\305[\236\237]|\303[\247\266\274]/); s = joined(s)
  gsub(/\302\261|\+\/-/, "+-", s); gsub(/\302\265|\316\274/, "u", s); gsub(/\342\211\244/, "<=", s); gsub(/\342\211\245/, ">=", s); gsub(/\302\260/, " deg", s); gsub(/\342\200[\220-\225]|\342\210\222/, "-", s); gsub(/\342\211\240/, "!=", s); gsub(/\303\227/, "*", s)
  # Every sign that can carry a meaning is a word of its own: "A & B" is not "A | B", "-5 V" is not "5 V", "(A | B) & C" is not "A | (B & C)"
  while (match(s, /0[xX][0-9A-Fa-f_]+|[0-9]*\047[sS]?[hHbBdDoO][0-9A-Fa-f_xXzZ?]+|-?[0-9]+([.,][0-9]+)*|[A-Za-z_\200-\377][A-Za-z0-9_\200-\377]*|<=|>=|!=|\+-|[<>=%&|^~!*\/#+()]|- /)) {
    t = substr(s, RSTART, RLENGTH); if (t ~ /^-[0-9]/ && RSTART == 1 && n) t = substr(t, 2); s = substr(s, RSTART + RLENGTH)      # "0-7" is no minus
    if (t !~ /[A-Za-z0-9_\200-\377]/ && t != "%") { sub(/ $/, "", t); n++; R[n] = t; C[n] = "o"; S[n] = "o" t; last = "o"; continue }
    if (t ~ /^[0-9]+$/ && match(s, /^[0-9A-F]*[A-F][0-9A-F]*/) && substr(s, RLENGTH + 1, 1) !~ /[A-Za-z0-9_]/) { t = t substr(s, 1, RLENGTH); s = substr(s, RLENGTH + 1) }      # a hex byte: 3C
    l = tolower(t)
    if (t ~ /^-?[0-9]/ || t ~ /\047/ || (t ~ /^[A-F0-9]+$/ && t ~ /[0-9]/) || l in NUMBER) x = "n"
    else if ((last == "n" && l in UNIT) || (last == "u" && l ~ /^(cycles?|times?)$/)) x = "u"
    else if (t ~ /_/ || (t ~ /[0-9]/ && !(l in PROTOCOL))) x = "@"
    else x = "w"
    n++; R[n] = l; C[n] = x; S[n] = (x == "w" ? stem(l) : (x == "@" ? "@" : (x == "u" ? "~" : "#"))); last = x }
  return n }
function others(text, own,   z, n, i, p, k, seen) {      # places without the own one -> PROJECTS (how many different ones)
  n = split(text, z, " "); k = PROJECTS = 0; split("", seen); for (i = 1; i <= n; i++) if (z[i] != own) { k++; p = z[i]; sub(/__.*/, "", p); if (!(p in seen)) { seen[p] = 1; PROJECTS++ } }
  return k }
function weight(k) { if (k == "#") return 0.4; if (k == "~") return 0.2; if (k == "@") return 0.6; if (k ~ /^o[()]/) return 0.1; if (k ~ /^o[^a-z]/) return 0.3; return (k in W ? W[k] : 1) }
function list(A, text,   z, n, i) { n = split(text, z, " "); for (i = 1; i <= n; i++) A[z[i]] = 1 }
BEGIN {
  list(NUMBER, "two three four five six seven eight nine ten sixteen")
  list(UNIT, "hz khz mhz ghz ns us ms ps s sec second seconds msec usec nsec bit bits byte bytes word words v mv ma a mw w % baud bps kbps mbps cycle cycles clock clocks deg degrees percent lsb kbit mbit")
  list(PROTOCOL, "i2c axi3 axi4 axi5 rs232 rs422 rs485 crc8 crc16 crc32 mil1553 a429 a664 sha256 sha1 aes128 aes256")
  list(COMMON, "the a an of to in is are be been shall and or when by for with on at as it its that this from which while during")
  # A difference in one of these words often turns the meaning around, it is always shown
  list(KEY, "not no never without except only unless until before after least most minimum maximum min max less more greater lower higher rising falling high low set clear cleared enable enabled disable disabled read write written transmit receive received send sent start stop first last next previous assert asserted deassert active inactive odd even msb lsb open close closed on off increase decrease above below inside outside up down master slave ack nack input output long short longer shorter earlier later transmitter receiver inverted")
  n = split("must=shall will=shall if=when once=when issue=generate create=generate produce=generate provide=generate transmit=send controller=master pulling=driving hiz=high", z, " "); for (i = 1; i <= n; i++) { split(z[i], y, "="); SAMEWORD[y[1]] = y[2] }
  if (ENVIRON["WORDS"] != "") while ((getline l < ENVIRON["WORDS"]) > 0) { split(l, f, "\t"); if (f[1] == "number") list(NUMBER, f[2]); if (f[1] == "unit") list(UNIT, f[2]); if (f[1] == "key") list(KEY, f[2])
    if (f[1] == "common") { list(COMMON, f[2]); turkish = 1; n = split(f[2], z, " "); for (i = 1; i <= n; i++) COMMON[stem(z[i])] = 1 } }
  LIMIT = ENVIRON["LIMIT"] + 0; ONLY = ENVIRON["ONLY"]; FS = OFS = "\t"
  while ((getline l < ENVIRON["LIB"]) > 0) { split(l, f, "\t"); m++; Le[m] = f[1]; Lp[m] = f[2]; La[m] = f[3]; Lg[m] = f[1]; sub(/\/.*/, "", Lg[m])
    split("", h); Ln[m] = words(f[4], r, c, s); for (i = 1; i <= Ln[m]; i++) { LR[m, i] = r[i]; LC[m, i] = c[i]; LS[m, i] = s[i]; h[s[i]]++ } for (x in h) { df[x]++; post[x] = post[x] " " m ":" h[x] } }
}
{ q++; Q[q] = $1; Qg[q] = $2; Qn[q] = words($3, r, c, s); split("", h); T3[q] = ""; for (i = 1; i <= Qn[q]; i++) { QR[q, i] = r[i]; QC[q, i] = c[i]; QS[q, i] = s[i]; h[s[i]]++; T3[q] = T3[q] (i > 1 ? " " : "") r[i] } for (x in h) df[x]++ }
END {
  for (x in df) { W[x] = (m + q + 10) / (m + q + 10 + 10 * df[x]); if (x in COMMON) W[x] *= 0.3 }      # the more texts have a word, the less it says
  for (e = 1; e <= m; e++) { w = 0; for (i = 1; i <= Ln[e]; i++) w += weight(LS[e, i]); LW[e] = w }
  for (j = 1; j <= q; j++) if (ONLY == "" || index(ONLY, " " Q[j] " ")) {
    qw = 0; split("", h); for (i = 1; i <= Qn[j]; i++) { qw += weight(QS[j, i]); h[QS[j, i]]++ }
    split("", acc); for (x in h) if (x in post) { k = split(post[x], z, " "); for (i = 1; i <= k; i++) { split(z[i], y, ":"); acc[y[1]] += weight(x) * (y[2] < h[x] ? y[2] : h[x]) } }
    best = 0; brank = -1; own = (ENVIRON["ME"] == "" ? "" : ENVIRON["ME"] "__" Q[j])
    if (own != "") for (x in acc) if (index(" " Lp[x] " ", " " own " ") && !others(Lp[x], own)) delete acc[x]
    for (round = 1; round <= 4; round++) {      # the 4 that share most words are compared in detail
      e = 0; es = 0; for (x in acc) { v = 2 * acc[x] / (LW[x] + qw); if (v > es + 0.000001 || (v > es - 0.000001 && x + 0 < e + 0)) { es = v; e = x } }
      if (!e) break; delete acc[e]
      if (round > 1 && es < 0.5) break
      detail(e + 0, j, qw); if (LEVEL == "") PERCENT = (es >= 0.99 ? 99 : int(100 * es + 0.5))
      rank = (LEVEL == "SAME" ? 300 : LEVEL == "VALUES" ? 200 : 0) + 100 * es + 20 * ORDER + (Lg[e] == Qg[j] ? 3 : 0) + (others(La[e], own) ? 2 : 0) + others(Lp[e], own) / 1000 - (LEVEL == "VALUES" ? nd * 4 : 0)      # the entry with the fewest other values
      if (rank > brank + 0.000001) { brank = rank; best = e; bl = LEVEL; bp = PERCENT; bd = DIFF; bk = IMPORTANT } }
    if (!best) print Q[j], Qg[j], "NEW", "-", 0, 0, 0, 0, "-", "-", T3[j]
    else print Q[j], Qg[j], (bl != "" ? bl : bp >= LIMIT ? "SIMILAR" : "NEW"), Le[best], bp, others(Lp[best], own), PROJECTS, others(La[best], own), (bd == "" ? "-" : bd), (bk == "" ? "-" : bk), T3[j] }
}
function out(a, b) { if (a != "" || b != "") { nd++; if (nd <= 10) DIFF = DIFF (DIFF == "" ? "" : "; ") (a == "" ? "added \"" b "\"" : b == "" ? "left out \"" a "\"" : a " -> " b) } dela = insb = "" }
function key(x, c) { if (c == "w" && (x in KEY || (x ~ /s$/ && substr(x, 1, length(x) - 1) in KEY)) && index(" " IMPORTANT " ", " " x " ") == 0) IMPORTANT = IMPORTANT (IMPORTANT == "" ? "" : " ") x }
function detail(e, j, qw,   a, b, n, k, v, i, x, y, na, nb, sum, same, value, moved, cd, ci) {      # the longest common sequence of words, then what is left
  na = (Ln[e] > 250 ? 250 : Ln[e]); nb = (Qn[j] > 250 ? 250 : Qn[j])
  for (b = 0; b <= nb; b++) T[0, b] = 0
  for (a = 1; a <= na; a++) { T[a, 0] = 0; x = LS[e, a]; v = weight(x)
    for (b = 1; b <= nb; b++) if (x == QS[j, b]) T[a, b] = T[a - 1, b - 1] + v + (LR[e, a] == QR[j, b] ? 0.001 : 0); else T[a, b] = (T[a - 1, b] >= T[a, b - 1] ? T[a - 1, b] : T[a, b - 1]) }
  a = na; b = nb; k = 0
  while (a > 0 || b > 0) {      # from the end. m: in both, d: only in the library, i: only in the new text
    if (a > 0 && b > 0 && LS[e, a] == QS[j, b] && T[a, b] - T[a - 1, b - 1] >= weight(LS[e, a]) - 0.0001) { OP[++k] = "m"; OA[k] = a--; OB[k] = b-- }
    else if (a > 0 && (b == 0 || T[a - 1, b] >= T[a, b - 1])) { OP[++k] = "d"; OA[k] = a--; OB[k] = 0 } else { OP[++k] = "i"; OB[k] = b--; OA[k] = 0 } }
  DIFF = IMPORTANT = dela = insb = ""; nd = brackets = 0; sum = 0; moved = 0; same = value = (Ln[e] <= 250 && Qn[j] <= 250)
  split("", cd); split("", ci)      # a word that only stands at another place is no difference in words
  for (i = 1; i <= k; i++) { if (OP[i] == "d") cd[LS[e, OA[i]]]++; if (OP[i] == "i") ci[QS[j, OB[i]]]++ }
  for (x in cd) if (x in ci) { v = (cd[x] < ci[x] ? cd[x] : ci[x]); cd[x] = ci[x] = v; moved += v } else cd[x] = 0
  for (x in ci) if (!(x in cd)) ci[x] = 0
  for (i = k; i >= 1; i--) {
    if (OP[i] == "m") { x = LR[e, OA[i]]; y = QR[j, OB[i]]; sum += 2 * weight(LS[e, OA[i]]); out(dela, insb); if (x == y) continue
      same = 0; if (LC[e, OA[i]] == "w") value = 0; n = ""
      if (LC[e, OA[i]] == "n" && i > 1 && OP[i - 1] == "m" && LC[e, OA[i - 1]] == "u") {      # the number with its unit
        if (LR[e, OA[i - 1]] == QR[j, OB[i - 1]]) n = " " LR[e, OA[i - 1]]; else { x = x " " LR[e, OA[i - 1]]; y = y " " QR[j, OB[i - 1]]; i--; sum += 2 * weight("~") } }
      out(x, y n); continue }
    same = 0
    if (OP[i] == "d") { x = LS[e, OA[i]]; if (cd[x] > 0) { cd[x]--; continue } x = LR[e, OA[i]]; if (x ~ /^[()]$/) { value = 0; brackets = 1; continue } dela = dela (dela == "" ? "" : " ") x; if (LC[e, OA[i]] ~ /[wo]/) value = 0; key(x, LC[e, OA[i]]) }
    else { x = QS[j, OB[i]]; if (ci[x] > 0) { ci[x]--; continue } x = QR[j, OB[i]]; if (x ~ /^[()]$/) { value = 0; brackets = 1; continue } insb = insb (insb == "" ? "" : " ") x; if (QC[j, OB[i]] ~ /[wo]/) value = 0; key(x, QC[j, OB[i]]) } }
  out(dela, insb); if (moved) { value = 0; DIFF = DIFF (DIFF == "" ? "" : "; ") "other word order" }
  if (DIFF == "" && brackets) DIFF = "other brackets"      # only worth a word if nothing else is different
  LEVEL = (same ? "SAME" : value ? "VALUES" : ""); ORDER = sum / (LW[e] + qw); if (LEVEL != "") PERCENT = 100 }
DV_END_OF_FILE
put 'tools/library.sh' 4b7f1c756dae5a8a232ec88ec6fa2e939ed264ec33a209b0dcadc2d2aac1eca8 <<'DV_END_OF_FILE'
#!/usr/bin/env bash
# library.sh                          what is in the library: interfaces with their versions, and how often each was seen
# library.sh show <interface>         the requirements of an interface, and what is different between them
# library.sh compare [REQ...]         compares the RS of this project with the library -> req/library.csv. split_reqs.sh does it, too
# library.sh remember [interface...]  stores the requirements of this project with their accepted tests, or, for a project from before this
#                                     package, with the text of the VP and the old tests (OLD_TESTS). Without a name: every interface
# library.sh import <project> <rs.csv> <ID column> <text column> [<vp.csv> <test column> <requirement column> [<folder of its tests>]]
#                                     the same for an old project where this package is not installed: its exported RS and VP are enough
# library.sh keep <version> <file...>  stores the subscriber, scoreboard or SVA files of a version, e.g. i2c_2 old/tb/i2c_subscriber.svh
# library.sh rename <version> <name>  gives a version your own name, e.g. i2c_2 i2c_smbus
# library.sh code <REQ...>            checkers of other projects for requirements that are known -> code_drafts/library/ (cases: their tests)
#
# The library is a folder that all projects can reach (LIBRARY in settings.sh). accept.sh stores each accepted test there with its
# requirement. When a requirement comes that was seen before, its test is used again; when nothing is like it, the test says so.
#   <interface>/<number>/text.txt                   one folder for each text of a requirement
#   <interface>/<number>/<project>__<Req ID>/       one folder for each place it was seen: accepted test cases and tests, old VP text
#   versions.tsv, lessons.tsv                       which requirements a project had for an interface; reasons of rejected tests
#   code/<project>/, code/version_<version>/        locked checkers of the projects; files stored with "keep"
# Used by the other scripts: match, apply, mark, write, template, stamp, add, forget, lesson
. "$(dirname "$0")/common.sh"
cmd=${1:-}; [ $# -gt 0 ] && shift
L=$LIBRARY; export WORDS="$ROOT/tr/library_words.tsv"      # words of requirements that are not in English
[ -n "$L" ] || { case "$cmd" in match|apply|mark|write|template|stamp|add|forget|lesson|code) [ "$cmd" = apply ] || [ "$cmd" = write ] && exit 1; exit 0 ;; esac; die 'LIBRARY is empty in settings.sh. Write a folder there that all your projects can reach'; }
ME=$(project_name)
tmp=$(mktemp -d) || exit 1; trap 'rm -rf "$tmp"; [ -z "${LOCKED:-}" ] || rmdir "$L/.lock" 2>/dev/null' EXIT

lib_lock() {  # only one project writes at a time
  local i
  mkdir -p "$L" || die '%s cannot be written' "$L"
  for ((i = 0; i < 60; i++)); do mkdir "$L/.lock" 2>/dev/null && { LOCKED=1; return; }
    [ -z "$(find "$L/.lock" -maxdepth 0 -mmin +10 2>/dev/null)" ] || rmdir "$L/.lock" 2>/dev/null; sleep 0.5; done
  die 'the library is locked by another run: %s' "$L/.lock"
}
lib_index() {  # texts.tsv: entry, places it was seen, places with an accepted test, text without Req IDs. Everything is searched in this one file
  find "$L" -mindepth 3 -maxdepth 4 \( -name plain.txt -o -name info.txt -o -name '*.yaml' \) 2>/dev/null | L="$L" awk '
    { f = substr($0, length(ENVIRON["L"]) + 2); n = split(f, p, "/"); e = p[1] "/" p[2]
      if (p[3] == "plain.txt" && n == 3) { getline t < $0; close($0); text[e] = t }
      else if (n == 4 && p[4] == "info.txt") places[e] = places[e] (places[e] == "" ? "" : " ") p[3]
      else if (n == 4 && !((e, p[3]) in s)) { s[e, p[3]] = 1; accepted[e] = accepted[e] (accepted[e] == "" ? "" : " ") p[3] } }
    END { for (e in text) print e "\t" places[e] "\t" accepted[e] "\t" text[e] }' | sort > "$tmp/texts" && cat "$tmp/texts" > "$L/texts.tsv"
}
plain_all() {  # one line per requirement of the project: requirement, interface, text without Req IDs
  groups > "$tmp/groups"
  find req -maxdepth 1 -name '*.txt' | sort | G="$tmp/groups" PATTERN="$REQ_PATTERN" awk '
    BEGIN { while ((getline l < ENVIRON["G"]) > 0) { split(l, a, "\t"); g[a[1]] = a[2] } }
    { f = $0; r = f; sub(/.*\//, "", r); sub(/\.txt$/, "", r); t = ""; while ((getline l < f) > 0) t = t " " l; close(f)
      gsub(ENVIRON["PATTERN"], "REQID", t); gsub(/[ \t\r]+/, " ", t); sub(/^ /, "", t); sub(/ $/, "", t); print r "\t" (r in g ? g[r] : "other") "\t" t }'
}
version_files() { (cd "$L/code/version_$1" 2>/dev/null && ls) | tr '\n' ' ' | sed 's/ $//'; }      # <version>: files stored with "keep"
groups() {  # requirement, interface it belongs to. Looked for in the Req ID, the other columns, the title of the section and the text
  { grep -H . req/*.extra 2>/dev/null | sed 's|^req/\(.*\)\.extra:[^:]*: *|X\t\1\t|'; sed 's/^/R\t/' req/rows.tsv; } 2>/dev/null | OWN="$INTERFACES" awk -F'\t' '
    function known(x, caps,   n, w, i, t) { gsub(/[Aa][Rr][Ii][Nn][Cc][ -]*429/, "A429", x); x = strip(x); n = split(x, w, /[^A-Za-z0-9]+/)
      for (i = 1; i <= n; i++) { t = tolower(w[i]); sub(/^(i2c|spi|uart|can|axi)[0-9]$/, "&", t); if (t in name && (!caps || w[i] ~ /[A-Z0-9]/)) return name[t]
        if (match(t, /^(i2c|spi|uart|can|apb|pwm|adc|dac)[0-9]+$/)) { sub(/[0-9]+$/, "", t); if (t == "i") t = "i2c"; if (t in name) return name[t] } } return "" }
    function strip(x,   o) { o = ""; while (match(x, /[A-Za-z]-[0-9]/)) { o = o substr(x, 1, RSTART); x = substr(x, RSTART + 2) } return o x }      # RS-422 -> RS422
    function heading(x) { return x ~ /^[0-9]+(\.[0-9]+)*[.)]?[ ]+[A-Z]/ && x !~ /[=;:]/ && split(x, tmp2, " ") <= 9 }
    function title(x) { sub(/^[0-9.)]+[ ]+/, "", x); x = tolower(x); gsub(/\([^)]*\)/, "", x); gsub(/(^| )(the|a|an|of|for|and|interfaces?|requirements?|general|module|block|functions?|unit|bus|link|specification)( |$)/, " ", x); gsub(/(^| )(the|a|an|of|for|and|interfaces?|requirements?|general|module|block|functions?|unit|bus|link)( |$)/, " ", x)
      gsub(/[^a-z0-9]+/, "_", x); gsub(/^_+|_+$/, "", x); return substr(x, 1, 30) }
    BEGIN { n = split("i2c=i2c,iic,smbus,pmbus,twi spi=spi,qspi uart=uart,rs232,rs422,rs485 can=can,canfd,canopen a429=a429,arinc429 1553=1553,mil1553 a664=a664,afdx axi=axi,axi3,axi4,axi4lite apb=apb ahb=ahb avalon=avalon ethernet=ethernet,gmii,rgmii,sgmii,mii,rmii pcie=pcie usb=usb jtag=jtag spacewire=spacewire,spw adc=adc dac=dac pwm=pwm ddr=ddr,ddr2,ddr3,ddr4,sdram sram=sram flash=flash fram=fram eeprom=eeprom " ENVIRON["OWN"], z, " ")
      for (i = 1; i <= n; i++) { split(z[i], y, "="); if (y[2] == "") y[2] = y[1]; k = split(tolower(y[2]), v, ","); for (j = 1; j <= k; j++) name[v[j]] = tolower(y[1]) } }
    $1 == "X" { if (!($2 in extra)) extra[$2] = known($3, 1); next }
    $1 != "R" { next }
    $2 != list { list = $2; head = "" }
    $4 == "-" { if (heading($5)) { head = known($5, 1); if (head == "") head = title($5) } next }
    { g = known($4, 0); if (g == "") g = extra[$4]; if (g == "") { g = head; if (g == "" || g == "other") { x = known($5, 1); if (x != "") g = x } } print $4 "\t" (g == "" ? "other" : g) }'
}
compare() {  # [<req>...]: rows of library.awk
  local only=''; [ $# -eq 0 ] || only=" $* "
  [ -s "$tmp/all" ] || plain_all > "$tmp/all"
  LIB="$L/texts.tsv" LIMIT="${LIBRARY_SIMILAR:-60}" ONLY="$only" ME="${OWN-$ME}" awk -f tools/library.awk < "$tmp/all"
}
found() {  # <req>: compares one requirement -> F_GROUP F_LEVEL F_ENTRY F_PERCENT F_PROJECTS F_ACCEPTED F_DIFF F_WORDS
  IFS=$'\t' read -r _ F_GROUP F_LEVEL F_ENTRY F_PERCENT _ F_PROJECTS F_ACCEPTED F_DIFF F_WORDS _ < <(compare "$1")
}
place_of() {  # <entry> [<req>]: the place whose accepted tests are the template: the newest one, of another requirement than this. Without any: one with old material
  local p here="$ME__${2:-}" best='' date best_date='' f
  for p in "$L/$1"/*/; do
    p=${p%/}; [ -f "$p/info.txt" ] || continue; [ "${p##*/}" != "$here" ] || continue
    f=$(ls "$p"/*.yaml 2>/dev/null | head -1); date=$(sed -n 's/^date=//p' "$p/info.txt"); [ -n "$f" ] && date="1$date" || { ls "$p"/old_* > /dev/null 2>&1 && date="0$date" || continue; }
    if [[ "$date" > "$best_date" ]]; then best=$p; best_date=$date; fi
  done
  printf '%s' "$best"
}
field_value() {  # <req>: text of the library field for the requirement found last
  case "$F_LEVEL" in
    SAME) printf '%s same text' "$F_ENTRY" ;; VALUES) printf '%s other values: %s' "$F_ENTRY" "$F_DIFF" ;; SIMILAR) printf '%s similar %s %%: %s' "$F_ENTRY" "$F_PERCENT" "$F_DIFF"; [ "$F_WORDS" = - ] || printf ' (look at: %s)' "$F_WORDS" ;;
    *) if [ "$F_ENTRY" = - ]; then printf 'NEW, not like any requirement seen before'; else printf 'NEW, not like any requirement seen before (closest: %s, %s %%)' "$F_ENTRY" "$F_PERCENT"; fi ;; esac
}
defs() { rs_related "$1" | sed -E 's/^RS row [^:(]*(\([^)]*\))?: *//' | grep -v -x -E "[0-9]+(\.[0-9]+)*[.)]? .{0,60}" | sort -u; }      # <req>: definitions of the RS that belong to it, without row numbers and titles
title_of() {  # <req>: title of the section of the RS it stands in, without the number
  R="$1" awk -F'\t' '$1 != list { list = $1; t = "" } $3 == "-" && $4 ~ /^[0-9]+(\.[0-9]+)*[.)]?[ ]+[A-Z]/ && $4 !~ /[=;:]/ && split($4, w, " ") <= 9 { t = $4; sub(/^[0-9.)]+[ ]+/, "", t) } $3 == ENVIRON["R"] { print t; exit }' req/rows.tsv 2>/dev/null
}
same_around() {  # <req> <place>: do the RS rows that belong to it say the same as there? A text alone can be the same and mean something else
  defs "$1" > "$tmp/now"; sort -u "$2/related.txt" 2>/dev/null | cmp -s - "$tmp/now" || return 1
  [ "$(grep -i '^extra=DAL' "$2/info.txt" | cut -d= -f2- | one_line)" = "$(grep -i '^DAL' "req/$1.extra" 2>/dev/null | one_line)" ] || return 1      # another level needs other tests
  local w; w=$(sed -n 's/^pointer\t//p' "$WORDS" 2>/dev/null | tr ' ' '|')
  # What it points to can be different: "Table 3", "Appendix B", "as defined in ..."
  ! grep -q -i -E "(^|[^a-z])((tables?|figures?|sections?|appendix|annex|chapters?)[ -]*[0-9(]|icd|documents?([^a-z]|$)${w:+|$w}|(specified|defined|described|given|listed|shown) (in|by|below|above)|according to|refer to|see )" "req/$1.txt" || return 1
  ! grep -q -E '(^|[^A-Za-z])([Tt]able|[Ff]igure|[Ss]ection|[Aa]ppendix|[Aa]nnex|[Cc]hapter)[ -]+[A-Z]([^a-z]|$)' "req/$1.txt" || return 1
  # "The output shall be 0 after reset": without a name in the text it depends on the title above it
  grep -q -E '[A-Z][A-Z0-9_]+|[A-Za-z0-9]_[A-Za-z0-9]' "req/$1.txt" || [ "$(sed -n 's/^title=//p' "$2/info.txt")" = "$(title_of "$1")" ]
}
norm_tc() {  # <yaml>: stimulus, expected and checker without row numbers and Req IDs, to compare two test cases
  { yaml_get "$1" stimulus; yaml_get "$1" expected; yaml_get "$1" checker; } | sed -E -e 's/RS row [0-9]+( of [A-Za-z0-9_.-]+)?/RS row/g' -e "s/$REQ_PATTERN/REQID/g" | tr -s ' \t\r\n' ' '
}

case "$cmd" in
# ---------------------------------------------------------------- Overview --
'')
  [ -s "$L/texts.tsv" ] || { say 'The library is empty: %s. accept.sh fills it; for a finished project: %s' "$L" 'tools/library.sh remember'; exit 0; }
  cut -f1 "$L/texts.tsv" | cut -d/ -f1 | sort -u | while IFS= read -r i; do
    say '%s: %s requirement text(s), %s with an accepted test' "$i" "$(grep -c "^$i/" "$L/texts.tsv")" "$(awk -F'\t' -v i="$i/" 'index($1, i) == 1 && $3 != ""' "$L/texts.tsv" | wc -l)"
    sort "$L/versions.tsv" 2>/dev/null | awk -F'\t' -v i="$i" '$2 == i { if (!($1 in n)) order[++m] = $1; n[$1] = split($5, z, " "); p[$1] = p[$1] (p[$1] == "" ? "" : ", ") $3 } END { for (k = 1; k <= m; k++) printf "  %-20s %3d   %s\n", order[k], n[order[k]], p[order[k]] }'
  done
  exit 0 ;;

show)
  [ -n "${1:-}" ] && grep -q "^$1/" "$L/texts.tsv" 2>/dev/null || die "there is no interface '%s' in the library. The names: %s" "${1:-}" "$(cut -d/ -f1 "$L/texts.tsv" 2>/dev/null | sort -u | tr '\n' ' ')"
  # Each text is compared with the ones before it; what is like an earlier one is shown below it with the difference only
  I="$1/" awk -F'\t' 'index($1, ENVIRON["I"]) == 1 { print $1 "\t" $2 "\t" $4 }' "$L/texts.tsv" > "$tmp/in"; : > "$tmp/heads"; : > "$tmp/family"
  while IFS=$'\t' read -r e places text; do
    row=$(printf '%s\t%s\t%s\n' "$e" "$1" "$text" | LIB="$tmp/heads" LIMIT="${LIBRARY_SIMILAR:-60}" ONLY='' ME='' awk -f tools/library.awk); n=$(printf '%s' "$places" | wc -w)
    v=$(awk -F'\t' -v e="$e" '{ n = split($5, z, " "); for (i = 1; i <= n; i++) if (z[i] == e) o = o " " $1 } END { print o }' "$L/versions.tsv" 2>/dev/null | tr ' ' '\n' | grep . | sort -u | paste -sd' ' -)
    if [ "$(printf '%s' "$row" | cut -f3)" = NEW ]; then printf '%s\t%s\t%s\t%s\n' "$e" "$places" "$places" "$text" >> "$tmp/heads"; h=$e; d=$text; else h=$(printf '%s' "$row" | cut -f4); d="  $(printf '%s' "$row" | cut -f9)"; fi
    printf '%s\t%s\t%s\t%s\t%s\n' "$h" "$e" "$n" "${v:--}" "$d" >> "$tmp/family"
  done < "$tmp/in"
  sort -s -k1,1 "$tmp/family" | awk -F'\t' '{ if ($5 ~ /^  /) printf "       %s (%dx, %s): %s\n", $2, $3, $4, substr($5, 3); else printf "%s (%dx, %s)\n  %s\n", $2, $3, $4, $5 }'
  exit 0 ;;

rename)
  [ $# -eq 2 ] && printf '%s' "$2" | grep -q -x -E '[A-Za-z0-9_.-]+' || die 'Usage: %s' 'tools/library.sh rename <version> <name>'
  cut -f1 "$L/versions.tsv" 2>/dev/null | grep -q -x -F -- "$1" || die "there is no version '%s'" "$1"
  lib_lock; A="$1" B="$2" awk -F'\t' 'BEGIN { OFS = "\t" } $1 == ENVIRON["A"] { $1 = ENVIRON["B"] } { print }' "$L/versions.tsv" > "$tmp/v" && cat "$tmp/v" > "$L/versions.tsv"
  [ ! -d "$L/code/version_$1" ] || [ -e "$L/code/version_$2" ] || mv "$L/code/version_$1" "$L/code/version_$2"; say '%s is now %s' "$1" "$2"; exit 0 ;;

keep)
  [ $# -ge 2 ] || die 'Usage: %s' 'tools/library.sh keep <version> <file...>'
  v=$1; shift; cut -f1 "$L/versions.tsv" 2>/dev/null | grep -q -x -F -- "$v" || die "there is no version '%s'. The names: %s" "$v" "$(cut -f1 "$L/versions.tsv" 2>/dev/null | sort -u | tr '\n' ' ')"
  for f in "$@"; do [ -f "$f" ] || die '%s does not exist' "$f"; done
  lib_lock; mkdir -p "$L/code/version_$v"; cp "$@" "$L/code/version_$v/" || die '%s cannot be written' "$L"; say 'Stored for %s: %s' "$v" "$(version_files "$v")"; exit 0 ;;

import)
  case $# in 4|7|8) ;; *) die 'Usage: %s' 'tools/library.sh import <project> <rs.csv> <ID column> <text column> [<vp.csv> <test column> <requirement column> [<folder of its tests>]]' ;; esac
  for f in "$2" ${5:+"$5"}; do [ -f "$f" ] || die '%s does not exist' "$f"; done
  [ -z "${8:-}" ] || [ -d "$8" ] || die '%s does not exist' "$8"
  mkdir -p "$L" || die '%s cannot be written' "$L"
  full() { (cd "$(dirname "$1")" && printf '%s/%s' "$PWD" "$(basename "$1")"); }; quoted() { printf "%s='%s'\n" "$1" "$(printf '%s' "$2" | sed "s/'/'\\\\''/g")"; }
  d="$tmp/old"; mkdir -p "$d/tr"; cp -r tools settings.sh "$d/"; cp tr/messages.tsv tr/words.txt tr/library_words.tsv "$d/tr/" 2>/dev/null
  { echo; quoted PROJECT "$1"; quoted LIBRARY "$(cd "$L" && pwd)"; quoted OLD_TESTS "$([ -z "${8:-}" ] || full "$8")"; quoted REQ_PATTERN "${OLD_REQ_PATTERN:-$REQ_PATTERN}"; } >> "$d/settings.sh"
  "$d/tools/split_reqs.sh" "$(full "$2")" "$3" "$4" > "$tmp/log" || { cat "$tmp/log"; exit 1; }
  [ $# -lt 7 ] || "$d/tools/split_vp.sh" "$(full "$5")" "$6" "$7" > "$tmp/log" || { cat "$tmp/log"; exit 1; }
  [ ! -s "$L/texts.tsv" ] || IMPORT=1 "$d/tools/library.sh" compare; "$d/tools/library.sh" remember; exit ;;
esac

# ----------------------------------------------- Requirements of this project ---
versions_of() {  # stdin: rows of compare. Per interface: name, requirements, same, values, similar, new, closest version, its projects, % of its texts that are the same, % that is known
  V="$L/versions.tsv" ME="$ME" awk -F'\t' '
    BEGIN { while ((getline l < ENVIRON["V"]) > 0) { split(l, a, "\t"); v = a[1]; if (a[3] == ENVIRON["ME"]) continue
        if (!(v in size)) names[++nv] = v; if (!((v, a[3]) in had)) { had[v, a[3]] = 1; proj[v] = proj[v] (proj[v] == "" ? "" : ", ") a[3] }
        size[v] = split(a[5], z, " "); for (i = 1; i <= size[v]; i++) in_v[v, z[i]] = 1 } }
    { g = $2; if (!(g in n)) order[++m] = g; n[g]++; c[g, $3]++; if ($3 != "NEW") for (k = 1; k <= nv; k++) if ((names[k], $4) in in_v) { near[g, names[k]] += ($3 == "SAME" ? 1 : $3 == "VALUES" ? 0.9 : $5 / 100 * 0.8); if ($3 == "SAME") same[g, names[k]]++ } }
    END { for (i = 1; i <= m; i++) { g = order[i]; best = ""; top = 0
        for (k = 1; k <= nv; k++) { v = names[k]; x = near[g, v] / (size[v] > n[g] ? size[v] : n[g]); if (x > top + 0.000001) { top = x; best = v } }
        if (top < 0.3) best = ""
        print g, n[g], c[g, "SAME"] + 0, c[g, "VALUES"] + 0, c[g, "SIMILAR"] + 0, c[g, "NEW"] + 0, (best == "" ? "-" : best), (best == "" ? "-" : proj[best]), (best == "" ? 0 : int(100 * same[g, best] / (size[best] > n[g] ? size[best] : n[g]) + 0.5)), int(100 * top + 0.5) } }' OFS='\t'
}
if [ "$cmd" = compare ]; then
  [ -s "$L/texts.tsv" ] || { say 'The library is empty: %s. accept.sh fills it; for a finished project: %s' "$L" 'tools/library.sh remember'; exit 0; }
  ls req/*.txt > /dev/null 2>&1 || die 'the folder req/ is empty. First run: %s' 'tools/split_reqs.sh'
  for r in "$@"; do [ -f "req/$r.txt" ] || die '%s does not exist. First run: %s' "req/$r.txt" 'tools/split_reqs.sh'; done
  compare "$@" > "$tmp/cmp"
  [ $# -gt 0 ] || awk -F'\t' 'BEGIN { OFS = "\t" } { x = ($3 == "SAME" ? "same text" : $3 == "VALUES" ? "other values" : $3 == "SIMILAR" ? "similar" : "NEW"); print $1, $2, x, $4, $5, $7, $8, ($9 == "-" ? "" : $9), ($10 == "-" ? "" : $10) }' "$tmp/cmp" |
    csv_write req/library.csv 'req;interface;result;library_entry;percent;projects;accepted_tests;differences;important_words'
  say 'Compared with the library: %s requirement(s)' "$(wc -l < "$tmp/cmp")"
  versions_of < "$tmp/cmp" | while IFS=$'\t' read -r g n same values similar new v projects common _; do
    if [ "$v" = - ]; then say '  %s: %s, this interface was not seen before (same: %s, other values: %s, similar: %s, new: %s)' "$g" "$n" "$same" "$values" "$similar" "$new"
    elif [ "$common" -ge 90 ]; then say '  %s: %s, this is version %s (seen in %s). Same: %s, other values: %s, similar: %s, new: %s' "$g" "$n" "$v" "$projects" "$same" "$values" "$similar" "$new"
    else say '  %s: %s, closest version %s (seen in %s). Same: %s, other values: %s, similar: %s, new: %s' "$g" "$n" "$v" "$projects" "$same" "$values" "$similar" "$new"; fi
    f=$(version_files "$v"); [ -z "$f" ] || say '    checkers stored for %s: %s' "$v" "$f"
  done
  new=$(awk -F'\t' '$3 == "NEW" { print $1 }' "$tmp/cmp" | tr '\n' ' ')
  [ -z "$new" ] || [ -n "${IMPORT:-}" ] || say 'NEW, not like any requirement seen before: %s' "$(printf '%s' "$new" | fold -s -w 600 | head -1)"
  [ $# -gt 0 ] || [ -n "${IMPORT:-}" ] || say 'The list: %s' 'req/library.csv'
  exit 0
fi

# -------------------------------------------------- What the model reads ----
case "$cmd" in match|code|cases|template) for_model ;; esac
if [ "$cmd" = match ]; then      # <req>
  [ -s "$L/texts.tsv" ] || exit 0
  found "$1"; echo "=== Library: known from earlier projects?"
  if [ "$F_LEVEL" = NEW ]; then
    echo "NEW. No requirement that was seen before is like this one.$([ "$F_ENTRY" = - ] || echo " The closest is $F_ENTRY ($F_PERCENT %): $(head -c 400 "$L/$F_ENTRY/text.txt" | one_line)")"
    echo "There is no template. Work out the test cases your own way, from the RS alone. Do not press this requirement into the pattern of another one."; exit 0
  fi
  echo "KNOWN: library entry $F_ENTRY, seen in $F_PROJECTS project(s), accepted tests in $F_ACCEPTED place(s)."
  case "$F_LEVEL" in SAME) echo "The text is the same." ;; VALUES) echo "The same text with other values, old -> new: $F_DIFF" ;;
    *) echo "The text is similar ($F_PERCENT %), old -> new: $F_DIFF"; [ "$F_WORDS" = - ] || echo "Look closely at these words, they can turn the meaning around: $F_WORDS" ;; esac
  p=$(place_of "$F_ENTRY" "$1"); [ -n "$p" ] || { echo "No test is stored for it yet."; exit 0; }
  echo; echo "Text at that time (${p##*/}):"; sed 's/^/  /' "$L/$F_ENTRY/text.txt"
  defs "$1" > "$tmp/now"; sort -u "$p/related.txt" > "$tmp/then" 2>/dev/null
  if [ -s "$tmp/then" ] && ! cmp -s "$tmp/now" "$tmp/then"; then
    echo "Definitions next to it in the RS that are not the same:"; comm -13 "$tmp/now" "$tmp/then" | head -8 | cut -c1-300 | sed 's/^/  then: /'; comm -23 "$tmp/now" "$tmp/then" | head -8 | cut -c1-300 | sed 's/^/  now:  /'
  fi
  if ls "$p"/*.yaml > /dev/null 2>&1; then
    echo; echo "Test cases that were accepted for it:"
    for y in "$p"/*.yaml; do echo "--- $(basename "$y" .yaml)"; for a in stimulus expected checker; do echo "$a:"; yaml_get "$y" "$a" | sed 's/^/  /'; done; done
    echo; echo "Use these test cases as the template: the same number of files, the same steps, the same checks. Change everything that follows from the differences, also values that were calculated from an old value. The expected result still comes from the RS of this project: where the template and this RS do not fit together, follow the RS and write the difference in \`open_questions\`. Row numbers of the RS (RS row N) are different here."
  else
    echo; echo "It was tested in that project before this library was used. A guide for the steps, not a source of the expected result:"; head -c 8000 "$p/old_vp.txt" 2>/dev/null
    for f in "$p"/old_*; do [ "${f##*/}" = old_vp.txt ] || echo "(There is also an old test: ${f##*/})"; done
  fi
  exit 0
fi

template_of() {  # <yaml> -> TPL (path without the ending) from its library field
  TPL=$(yaml_get "$1" library | one_line | sed -n 's/.*| template \([^ |]*\).*/\1/p'); ENTRY=$(yaml_get "$1" library | one_line | sed -n 's|^\([a-z0-9_]*/[0-9][0-9]*\) .*|\1|p')
  [ -n "$TPL" ] && TPL="$L/$ENTRY/$TPL"
}
if [ "$cmd" = mark ]; then      # <yaml...>: writes the library field
  [ -s "$L/texts.tsv" ] || exit 0
  for y in "$@"; do
    [ -f "$y" ] || continue
    text=''; worst=0
    for r in $(req_ids "$y"); do      # several requirements in one test case: the one that is least known counts
      [ -f "req/$r.txt" ] || continue; found "$r"
      case "$F_LEVEL" in SAME) k=1 ;; VALUES) k=2 ;; SIMILAR) k=3 ;; *) k=4 ;; esac
      [ "$k" -gt "$worst" ] || continue
      worst=$k; text=$(field_value | cut -c1-600)
      [ "$k" = 4 ] && continue
      p=$(place_of "$F_ENTRY" "$r"); t=''
      [ "$k" != 1 ] || [ -z "$p" ] || same_around "$r" "$p" || text="$text, other definitions around it"
      if ls "$p"/*.yaml > /dev/null 2>&1; then      # the test case of the template that is most like this one
        for f in "$p"/*.yaml; do printf 'x/%s\tp\tp\t%s\n' "$(basename "$f" .yaml)" "$(norm_tc "$f")"; done > "$tmp/tcs"
        t=$(printf 'q\tx\t%s\n' "$(norm_tc "$y")" | LIB="$tmp/tcs" LIMIT=0 ONLY='' ME='' awk -f tools/library.awk | cut -f4); t=${t#x/}; [ "$t" != - ] || t=$(basename "$(ls "$p"/*.yaml | head -1)" .yaml)
        text="$text | template ${p##*/}/$t"
      else text="$text | no accepted test yet"; fi
      text="$text | seen in $F_PROJECTS project(s)"
    done
    [ -z "$text" ] || yaml_set "$y" library "$text"
  done
  exit 0
fi

if [ "$cmd" = apply ]; then      # <req>: test cases from the library if the text is the same and was accepted often enough. Prints nothing and returns 1 if the model has to do it
  [ -s "$L/texts.tsv" ] && [ "${LIBRARY_APPLY:-0}" -gt 0 ] || exit 1
  r=$1; found "$r"; [ "$F_LEVEL" = SAME ] && [ "$F_ACCEPTED" -ge "$LIBRARY_APPLY" ] || exit 1
  p=$(place_of "$F_ENTRY" "$r"); ls "$p"/*.yaml > /dev/null 2>&1 || exit 1
  same_around "$r" "$p" || exit 1
  base="tc_$(printf '%s' "${r#[Rr][Ee][Qq]-}" | tr 'A-Z-' 'a-z_' | tr -c 'a-z0-9_' '_')"; n=0; : > "$tmp/files"
  for y in "$p"/*.yaml; do
    n=$((n + 1)); new="tc/draft/${base}_$(printf '%02d' "$n").yaml"; [ ! -e "$new" ] || exit 1
    # The rows of the RS that the test case uses must be here with the same text. Their new numbers are written
    cp "$y" "$tmp/$n.yaml"; rows=$(rs_named "$y"); : > "$tmp/map"
    if [ -n "$rows" ]; then
      ! { yaml_get "$y" stimulus; yaml_get "$y" expected; } | grep -q 'RS rows' || exit 1
      while IFS= read -r row; do
        t=$(yaml_get "$y" req_text | R="[$row] " awk 'index($0, ENVIRON["R"]) == 1 { print substr($0, length(ENVIRON["R"]) + 1); exit }')
        now=$(T="$t" SEVERAL="$(rs_lists)" awk -F'\t' 'ENVIRON["T"] != "" && $4 == ENVIRON["T"] { print "RS row " $2 (ENVIRON["SEVERAL"] + 0 > 1 ? " of " $1 : ""); exit }' req/rows.tsv)
        [ -n "$now" ] || exit 1
        printf '%s\t%s\n' "$row" "$now" >> "$tmp/map"
      done <<< "$rows"
    fi
    [ "$(yaml_get "$y" req | wc -w)" = 1 ] || exit 1
    M="$tmp/map" OLD="${p##*__}" NEW="$r" awk '
      function put(x, a, b,   p, o, c) { o = ""; while ((p = index(x, a))) { c = substr(x, p + length(a), 1); o = o substr(x, 1, p - 1) (c ~ /[0-9]/ ? a : b); x = substr(x, p + length(a)) } return o x }
      BEGIN { while ((getline l < ENVIRON["M"]) > 0) { split(l, a, "\t"); n++; from[n] = a[1]; to[n] = a[2] } }
      { for (i = 1; i <= n; i++) $0 = put($0, from[i], "\001" i "\001"); for (i = 1; i <= n; i++) { k = "\001" i "\001"; while ((q = index($0, k))) $0 = substr($0, 1, q - 1) to[i] substr($0, q + length(k)) }
        if (ENVIRON["OLD"] != "") $0 = put($0, ENVIRON["OLD"], ENVIRON["NEW"]); print }' "$y" > "$tmp/$n.yaml"
    yaml_set "$tmp/$n.yaml" req "$r"
    v=''; if vp_there; then v=$(vp_of "$r" | head -1); [ -n "$v" ] || { v=$(yaml_get "$y" vp_test | one_line); v="NEW ${v#NEW }"; [ "$v" != 'NEW ' ] || v="NEW $r"; }; fi
    yaml_set "$tmp/$n.yaml" vp_test "$v"
    e=$(yaml_get "$y" example | head -1); [ -f "tests/examples/${e%.svh}.svh" ] || yaml_set "$tmp/$n.yaml" example ''
    for a in $(tc_techniques "$tmp/$n.yaml"); do technique_file "$a" > /dev/null || { yaml_set "$tmp/$n.yaml" technique ''; break; }; done
    for a in open_questions approved_by approval_date reject_note; do yaml_set "$tmp/$n.yaml" "$a" ''; done
    printf '%s\t%s\n' "$tmp/$n.yaml" "$new" >> "$tmp/files"
  done
  while IFS=$'\t' read -r a b; do cp "$a" "$b"; printf '%s\n' "$b"; done < "$tmp/files"
  exit 0
fi

# ------------------------------------------------------ Writing the test ----
if [ "$cmd" = write ]; then      # <tc>: the test from the library if the requirement and the test case are the same as there. Returns 1 if the model has to write it
  tc=$1; d=$(tc_find "$tc") || exit 1; y="tc/$d/$tc.yaml"; r=$(req_ids "$y" | head -1)
  [ -s "$L/texts.tsv" ] && [ "${LIBRARY_APPLY:-0}" -gt 0 ] && ! yaml_filled "$y" reject_note || exit 1
  template_of "$y"; [ -n "$TPL" ] && [ -f "$TPL.svh" ] && [ -f "$TPL.yaml" ] || exit 1
  found "$r"; [ "$F_LEVEL" = SAME ] && [ "$F_ACCEPTED" -ge "$LIBRARY_APPLY" ] && [ "$(norm_tc "$y")" = "$(norm_tc "$TPL.yaml")" ] || exit 1
  place=${TPL%/*}; same_around "$r" "$place" || exit 1; v=$(yaml_get "$y" vp_test | one_line); printf '%s' "$v" | grep -q '[^ -~]' && v=''
  A="${TPL##*/}" B="$tc" OLD="${place##*__}" NEW="$r" VP="$v" awk '
    function put(x, a, b,   p, o, c, d) { o = ""; while ((p = index(x, a))) { d = (p == 1 ? "" : substr(x, p - 1, 1)); c = substr(x, p + length(a), 1); o = o substr(x, 1, p - 1) (c ~ /[A-Za-z0-9_]/ || d ~ /[A-Za-z0-9_]/ ? a : b); x = substr(x, p + length(a)) } return o x }
    { sub(/\r$/, "") } /^\/\/ (Library|OWN SOLUTION) *:/ { next } /^\/\/ VP test *:/ { if (ENVIRON["VP"] != "") print "// VP test   : " ENVIRON["VP"]; next }
    { print put(put($0, ENVIRON["A"], ENVIRON["B"]), ENVIRON["OLD"], ENVIRON["NEW"]) }' "$TPL.svh" > "tests/generated/$tc.svh"
  printf 'library %s (test of %s, written by %s)\n' "$ENTRY" "${place##*/}" "$(sed -n 's/^author=//p' "$place/info.txt")"; exit 0
fi

lessons() {  # <req>: reasons of earlier rejects for this requirement, then for this interface
  E="$F_ENTRY" G="$F_GROUP" awk -F'\t' '$1 == ENVIRON["E"] && $1 != "-" { a[++n] = $6 ": " $7; next } $2 == ENVIRON["G"] && $2 != "other" { b[++m] = $6 ": " $7 }
    END { for (i = n; i > 0 && k < 6; i--) if (!(a[i] in s)) { s[a[i]] = 1; k++; print "- " a[i] } for (i = m; i > 0 && k < 6; i--) if (!(b[i] in s)) { s[b[i]] = 1; k++; print "- " b[i] } }' "$L/lessons.tsv" 2>/dev/null
}
if [ "$cmd" = template ]; then      # <tc>: part of the request to the model. Puts the accepted test into log/<tc>/template.svh
  tc=$1; d=$(tc_find "$tc") || exit 0; y="tc/$d/$tc.yaml"; r=$(req_ids "$y" | head -1); [ -s "$L/texts.tsv" ] && [ -n "$r" ] || exit 0
  found "$r"; f=$(yaml_get "$y" library | one_line); mkdir -p "log/$tc"
  case "$f" in
    NEW*) echo; echo 'NEW REQUIREMENT: nothing like it was seen before, there is no template. Solve it your own way with the tasks you have. In front of each part where you had to choose the way yourself write a comment line that starts with "// OWN SOLUTION:" and says in one sentence what you chose and why.' ;;
    ?*) template_of "$y"
        if [ -n "$TPL" ] && [ -f "$TPL.svh" ]; then
          cp "$TPL.svh" "log/$tc/template.svh"; echo; echo "This requirement was tested before in another project (library ${f%% | *})."
          echo "The accepted test of that project is log/$tc/template.svh. Use it as the template instead of the example: the same structure and the same kind of checks. Take every value from the test case below, not from the template. Tasks, constants and names can be different in this project: only those in prompt/tasks.svh and prompt/constants.svh count."
        else
          p=$(place_of "$F_ENTRY" "$r"); [ -z "$p" ] || for o in "$p"/old_*; do case "${o##*/}" in old_vp.txt|'old_*') continue ;; esac; head -c 60000 "$o" > "log/$tc/old_test.txt"
            echo; echo "This requirement was tested before in another project. The old test is log/$tc/old_test.txt. It shows the order of the accesses, nothing else: it does not follow the rules of this project, and its values can be different."; break; done
        fi ;;
  esac
  lessons "$r" > "$tmp/lessons"; [ ! -s "$tmp/lessons" ] || { echo; echo 'Mistakes that were made before with this requirement or this interface. Do not repeat them:'; cat "$tmp/lessons"; }
  exit 0
fi

if [ "$cmd" = stamp ]; then      # <tc>: writes the "// Library" line into the generated test. A script does it, so it is never forgotten
  tc=$1; d=$(tc_find "$tc") || exit 0; t="tests/generated/$tc.svh"; x=$(lib_short "tc/$d/$tc.yaml"); [ -n "$x" ] && [ -f "$t" ] || exit 0
  X="// Library   : $x" awk '{ sub(/\r$/, "") } /^\/\/ Library *:/ { next } { l[++n] = $0; if (!at && n < 12 && /^\/\/ Req *:/) at = n }
    END { if (!at) print ENVIRON["X"]; for (i = 1; i <= n; i++) { print l[i]; if (i == at) print ENVIRON["X"] } }' "$t" > "$tmp/t" && cat "$tmp/t" > "$t"
  exit 0
fi

if [ "$cmd" = code ] || [ "$cmd" = cases ]; then      # <anything with Req IDs>: checkers that other projects locked for the same requirements; cases: the lists that tested them
  [ -s "$L/texts.tsv" ] || exit 0
  echo 'Known from earlier projects (library):'; : > "$tmp/asked"
  for r in $(printf '%s\n' "$*" | grep -oE "$REQ_PATTERN" | sort -u); do
    [ -f "req/$r.txt" ] || continue; found "$r"; printf '%s\n' "$F_GROUP" >> "$tmp/asked"
    if [ "$F_LEVEL" = NEW ]; then echo "- $r: NEW, not like any requirement seen before"; continue; fi
    echo "- $r: $(field_value)"; p=$(place_of "$F_ENTRY" "$r"); [ -n "$p" ] || continue; o=${p##*/}; o=${o%%__*}
    for c in $(cat "$p"/*.yaml 2>/dev/null | sed -n "s/^checker: *'\{0,1\}[a-z]* \([A-Za-z0-9_]*\).*/\1/p" | sort -u); do
      if [ "$cmd" = cases ]; then f="checker_tests/library/${o}_$c.cases"; [ -f "$L/code/$o/checker_tests/$c.cases" ] || continue
        mkdir -p checker_tests/library; grep -v '^approv' "$L/code/$o/checker_tests/$c.cases" > "$f"; echo "  the approved list of cases of $c in $o: $f. Use it as the template and change what is different."; continue; fi
      awk -F'\t' -v c="$c" '{ n = $1; sub(/.* /, "", n) } n == c { print $2 }' "$L/code/$o/checkers.tsv" 2>/dev/null | while IFS= read -r f; do
        mkdir -p "code_drafts/library/$o/$(dirname "$f")"; cp "$L/code/$o/$f" "code_drafts/library/$o/$f" && echo "  checker $c that was locked in $o: code_drafts/library/$o/$f. Use it as the template and change what is different."
      done
    done
  done
  [ "$cmd" = code ] && ls -d "$L"/code/version_* > /dev/null 2>&1 || exit 0
  compare > "$tmp/cmp"; versions_of < "$tmp/cmp" | while IFS=$'\t' read -r g _ _ _ _ _ v _ _ known; do      # files of the version this interface is closest to
    grep -q -x -F -- "$g" "$tmp/asked" && f=$(version_files "$v") && [ -n "$f" ] || continue
    mkdir -p "code_drafts/library/$v"; cp "$L/code/version_$v"/* "code_drafts/library/$v/"
    echo "- The interface $g is closest to version $v of the library ($known % known). Its checkers are in code_drafts/library/$v/: $f. Use them as the template and change what is different."
  done
  exit 0
fi

# -------------------------------------------------------------- Learning ----
iface_of_version() { awk -F'\t' -v v="$1" '$1 == v { print $2; exit }' "$L/versions.tsv" 2>/dev/null; }
store() {  # <interface...>: every requirement of these interfaces gets its entry and its place in the library, and the version is recorded
  local r g level entry key n iface place old v common date; date=$(now)
  OWN='' compare > "$tmp/cmp"; versions_of < "$tmp/cmp" > "$tmp/ver"; : > "$tmp/keys"; : > "$tmp/entries"
  while IFS=$'\t' read -r r g level entry _ _ _ _ _ _ key; do
    case " $* " in *" $g "*) ;; *) continue ;; esac
    if [ "$level" != SAME ]; then
      entry=$(K="$key" awk -F'\t' '$1 == ENVIRON["K"] { print $2; exit }' "$tmp/keys")      # the same text twice in this project
      if [ -z "$entry" ]; then      # if most of the interface is known under another name, that name is used
        IFS=$'\t' read -r _ _ _ _ _ _ v _ _ common < <(awk -F'\t' -v g="$g" '$1 == g' "$tmp/ver"); iface=$g; [ "${common:-0}" -lt 40 ] || iface=$(iface_of_version "$v")
        n=$(find "$L/$iface" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' 2>/dev/null | grep -x '[0-9]*' | sort -n | tail -1); entry="$iface/$(printf '%03d' $((10#${n:-0} + 1)))"
        mkdir -p "$L/$entry"; cp "req/$r.txt" "$L/$entry/text.txt"; awk -F'\t' -v r="$r" '$1 == r { print $3 }' "$tmp/all" > "$L/$entry/plain.txt"; printf '%s\t%s\n' "$key" "$entry" >> "$tmp/keys"
      fi
    fi
    place="$L/$entry/${ME}__$r"; mkdir -p "$place"
    for old in "$L"/*/*/"${ME}__$r"; do      # the text in the RS has changed: the old place goes, unless it has an accepted test
      if [ "$old" != "$place" ] && [ -d "$old" ] && ! ls "$old"/*.yaml > /dev/null 2>&1; then rm -r -- "$old"; fi; done
    [ -f "$place/info.txt" ] || { printf 'date=%s\nproject=%s\nreq=%s\ntitle=%s\n' "$date" "$ME" "$r" "$(title_of "$r")"; sed 's/^/extra=/' "req/$r.extra" 2>/dev/null | grep -v '^extra=RS row'; } > "$place/info.txt"
    defs "$r" > "$place/related.txt"; printf '%s\t%s\n' "$g" "$entry" >> "$tmp/entries"
  done < "$tmp/cmp"
  for g in "$@"; do      # a version is a set of requirements. 90 % the same: the same version
    awk -F'\t' -v g="$g" '$1 == g { print $2 }' "$tmp/entries" | sort -u | tr '\n' ' ' | sed 's/ $//' > "$tmp/set"; [ -s "$tmp/set" ] || continue
    iface=$(cut -d/ -f1 "$tmp/set" | head -1); touch "$L/versions.tsv"
    SET="$(cat "$tmp/set")" P="$ME" G="$g" I="$(tr ' ' '\n' < "$tmp/set" | cut -d/ -f1 | sort | uniq -c | sort -rn | awk 'NR == 1 { print $2 }')" D="$date" awk -F'\t' '
      BEGIN { OFS = "\t"; n = split(ENVIRON["SET"], s, " "); for (i = 1; i <= n; i++) mine[s[i]] = 1 }
      $3 == ENVIRON["P"] && $6 == ENVIRON["G"] { was = $1; next }
      { print; if ($2 == ENVIRON["I"]) { used[$1] = 1; if (match($1, /_[0-9]+$/) && substr($1, RSTART + 1) + 0 > top) top = substr($1, RSTART + 1) + 0 }
        k = split($5, z, " "); c = 0; for (i = 1; i <= k; i++) if (z[i] in mine) c++; x = c / (k > n ? k : n); if (x > best) { best = x; name = $1 } }
      END { if (best < 0.9) { if (was != "" && !(was in used)) name = was; else name = ENVIRON["I"] "_" (top + 1) } print name, ENVIRON["I"], ENVIRON["P"], ENVIRON["D"], ENVIRON["SET"], ENVIRON["G"] }' "$L/versions.tsv" > "$tmp/v" && cat "$tmp/v" > "$L/versions.tsv"
  done
  [ -f "$L/README.txt" ] || printf 'Library of tools/library.sh (DV automation package): requirement texts and accepted tests of several projects.\nOne folder for each text: <interface>/<number>, below it one folder for each place it was seen: <project>__<Req ID>.\nCompany information, keep it inside. Written by scripts; nothing here has to be edited.\n' > "$L/README.txt"
  lib_index
}
keep_code() {  # the locked checkers of this project, for the next project that needs the same ones
  local name file _; [ -f checker_locks.csv ] || return 0
  mkdir -p "$L/code/$ME"; : > "$tmp/ck"
  while IFS=$'\t' read -r name file _; do [ "$name" != common ] && [ -f "$file" ] || continue
    mkdir -p "$L/code/$ME/$(dirname "$file")" "$L/code/$ME/checker_tests"; cp "$file" "$L/code/$ME/$file"; cp "checker_tests/${name#* }.cases" "$L/code/$ME/checker_tests/" 2>/dev/null; printf '%s\t%s\n' "$name" "$file" >> "$tmp/ck"; done < <(csv_read checker_locks.csv)
  cat "$tmp/ck" > "$L/code/$ME/checkers.tsv"
}
put_test() {  # <tc>: the accepted test case and its test go to the place of each of its requirements
  local tc=$1 d y r p; d=$(tc_find "$tc") || return 1; y="tc/$d/$tc.yaml"; [ -f "tests/generated/$tc.svh" ] || return 1
  for r in $(req_ids "$y"); do
    p=$(find "$L" -mindepth 3 -maxdepth 3 -type d -name "${ME}__$r" 2>/dev/null | while IFS= read -r p; do cmp -s "$(dirname "$p")/plain.txt" <(awk -F'\t' -v r="$r" '$1 == r { print $3 }' "$tmp/all") && echo "$p"; done | head -1)
    [ -n "$p" ] || p=$(awk -F'\t' -v r="$r" '$1 == r && $3 == "SAME" { print $4 }' <(OWN='' compare "$r")); case "$p" in "$L"/*|'') ;; *) p="$L/$p/${ME}__$r" ;; esac
    [ -d "$p" ] || continue
    cp "$y" "$p/$tc.yaml"; yaml_set "$p/$tc.yaml" library ''; cp "tests/generated/$tc.svh" "$p/$tc.svh"
    { grep -v -E '^(date|author|accepted_by)=' "$p/info.txt"; echo "date=$(now)"; echo "author=$(sed -n 's/^author=//p' "log/$tc/info.txt" 2>/dev/null)"; echo "accepted_by=$(csv_read log/accepted.csv | awk -F'\t' -v t="$tc" '$2 == t { x = $4 } END { print x }')"; } > "$tmp/info" && cat "$tmp/info" > "$p/info.txt"
    P_ENTRY=${p#"$L"/}; P_ENTRY=${P_ENTRY%/*}
  done
}

case "$cmd" in
add)      # <tc>: called by accept.sh
  tc=$1; d=$(tc_find "$tc") || exit 1; lib_lock; lib_index; plain_all > "$tmp/all"
  g=$(for r in $(req_ids "tc/$d/$tc.yaml"); do awk -F'\t' -v r="$r" '$1 == r { print $2 }' "$tmp/all"; done | sort -u | tr '\n' ' ')
  # shellcheck disable=SC2086
  store $g; P_ENTRY=''; put_test "$tc"; keep_code; lib_index
  [ -z "$P_ENTRY" ] || say 'Stored in the library: %s as %s (seen in %s project(s), accepted tests in %s place(s))' "$tc" "$P_ENTRY" "$(awk -F'\t' -v e="$P_ENTRY" '$1 == e { print $2 }' "$L/texts.tsv" | tr ' ' '\n' | sed 's/__.*//' | sort -u | wc -l)" "$(awk -F'\t' -v e="$P_ENTRY" '$1 == e { print $3 }' "$L/texts.tsv" | wc -w)"
  exit 0 ;;
forget)   # <tc>: called by reject.sh, a test that is no longer accepted is not a template
  hit=0; for f in "$L"/*/*/"${ME}__"*/"$1.yaml"; do [ -f "$f" ] || continue; [ "$hit" = 1 ] || lib_lock; hit=1; rm -f -- "$f" "${f%.yaml}.svh"; done
  [ "$hit" = 0 ] || { lib_index; say 'Taken out of the library: %s' "$1"; }; exit 0 ;;
lesson)   # <tc> <code> <text>: called by reject.sh
  case "$3" in 'requirement changed'*) exit 0 ;; esac
  d=$(tc_find "$1") || exit 0; r=$(req_ids "tc/$d/$1.yaml" | head -1); [ -f "req/$r.txt" ] || exit 0; mkdir -p "$L"; touch "$L/texts.tsv"; found "$r"; [ "$F_LEVEL" = SAME ] || F_ENTRY=-
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$F_ENTRY" "$F_GROUP" "$ME" "$r" "$(now)" "$2" "$(printf '%s' "$3" | tr '\t\r\n' '   ')" >> "$L/lessons.tsv"; exit 0 ;;
remember)
  ls req/*.txt > /dev/null 2>&1 || die 'the folder req/ is empty. First run: %s' 'tools/split_reqs.sh'
  lib_lock; lib_index; plain_all > "$tmp/all"; cut -f2 "$tmp/all" | sort -u > "$tmp/have"
  for g in "$@"; do grep -q -x -F -- "$g" "$tmp/have" || die "there is no interface '%s' in this project. The names: %s" "$g" "$(tr '\n' ' ' < "$tmp/have")"; done
  # shellcheck disable=SC2046
  [ $# -gt 0 ] || set -- $(cat "$tmp/have")
  store "$@"; n=0
  for y in tc/independent_review/*.yaml tc/done/*.yaml; do [ -f "$y" ] || continue
    g=$(awk -F'\t' -v r="$(req_ids "$y" | head -1)" '$1 == r { print $2 }' "$tmp/all"); case " $* " in *" $g "*) put_test "$(tc_name "$y")" && n=$((n + 1)) ;; esac; done
  keep_code; lib_index; old=0
  while IFS=$'\t' read -r r g _; do      # a requirement without an accepted test: what the VP says, and the old test
    case " $* " in *" $g "*) ;; *) continue ;; esac
    p=$(find "$L" -mindepth 3 -maxdepth 3 -type d -name "${ME}__$r" | head -1); [ -n "$p" ] && ! ls "$p"/*.yaml > /dev/null 2>&1 || continue
    vp_there && [ -n "$(vp_of "$r")" ] && { vp_of "$r" | head -2 | while IFS= read -r t; do show_vp "$t" "$r"; done > "$p/old_vp.txt"; old=$((old + 1)); }
    # shellcheck disable=SC2086
    [ -z "$OLD_TESTS" ] || { { echo "$r"; vp_of "$r" | while IFS= read -r t; do printf '%s\n%s\n' "$t" "$(printf '%s' "$t" | tr ' ' '_')"; done; } | grep . > "$tmp/names"
      grep -rlF -f "$tmp/names" $OLD_TESTS 2>/dev/null | head -2 | while IFS= read -r f; do [ "$(wc -c < "$f")" -gt 200000 ] || cp "$f" "$p/old_$(basename "$f")"; done; }
  done < "$tmp/all"
  say 'Remembered: %s requirement(s), %s accepted test(s), VP text or old test for %s more' "$(wc -l < "$tmp/entries")" "$n" "$old"
  rmdir "$L/.lock"; LOCKED=''; tools/library.sh; exit 0 ;;
*) sed -n '2,11p' "$0" | sed 's/^# //'; exit 1 ;;
esac
DV_END_OF_FILE
put 'tools/lock.sh' eff18a8329293a8c8836cf672fc7fab5ec2c35217aee77beb9a4d19d984bd63c <<'DV_END_OF_FILE'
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
put 'tools/req_ids.awk' dc5a075c9ae3cf21a152665038b1ab2fabe8f5b92a9af8576ab892d55e4caa16 <<'DV_END_OF_FILE'
# req_ids.awk: the messages of a SystemVerilog file and the checks they belong to. Called by req_ids.sh.
# MODE=list    a line for each message: place (line, or 42/2 for the second message in line 42), kind, how a passed check can be counted, condition,
#              text, requirement IDs in the message or in a comment next to it
# MODE=show    the same with the IDs of the list instead of the last field
# MODE=apply   the file, with the macros of tb/dv_common/req_macros.svh in the messages that have an ID in the list
# Environment: IDS: file with lines "<place><tab><requirement IDs>", PATTERN: format of the requirement IDs
#
# Text is only replaced in the messages themselves, and `req_passed is only added where the condition of an error did not hold: a new else
# branch, or in front of the statement that is already there. The code of the checker itself stays as it is.
BEGIN {
  MODE = ENVIRON["MODE"]; PATTERN = ENVIRON["PATTERN"]
  if (ENVIRON["IDS"] != "") while ((getline s < ENVIRON["IDS"]) > 0) { i = index(s, "\t"); ID[substr(s, 1, i - 1)] = substr(s, i + 1) }
  k = split("error fatal info warning", W, " "); for (i = 1; i <= k; i++) { KIND["`uvm_" W[i]] = W[i]; KIND["uvm_report_" W[i]] = W[i] }
  k = split("for foreach while repeat", W, " "); for (i = 1; i <= k; i++) LOOP[W[i]] = 1
  k = split("begin end fork join fork join_any fork join_none case endcase casex endcase casez endcase randcase endcase function endfunction task endtask class endclass", W, " ")
  for (i = 1; i < k; i += 2) { OPENS[W[i]] = 1; CLOSES[W[i + 1]] = (W[i] ~ /case/ ? "case" : W[i]) }
}

# ---------------------------------------------------------------- Tokens ----
function token(t, column) { T[++n] = t; L[n] = NR; C[n] = column }
{ line[NR] = $0; s = $0; col = 1
  while (s != "") {
    k = 0
    if (comment) { if ((k = index(s, "*/"))) { comment = 0; k++ } else k = length(s) }
    else if (string) { if (match(s, /^([^"\\]|\\.)*"/)) { k = RLENGTH; string = 0 } else k = length(s) }
    else if (match(s, /^[ \t\r]+/)) k = RLENGTH
    else if (substr(s, 1, 2) == "//") k = length(s)
    else if (substr(s, 1, 2) == "/*") { comment = 1; k = 2 }
    else if (match(s, /^"([^"\\]|\\.)*"/)) { k = RLENGTH; token(substr(s, 1, k), col) }
    else if (substr(s, 1, 1) == "\"") { k = length(s); string = 1; token(s, col) }
    else if (match(s, /^`?[A-Za-z_$][A-Za-z0-9_$]*/) || match(s, /^[0-9][0-9A-Za-z_.]*/)) { k = RLENGTH; token(substr(s, 1, k), col) }
    else { k = 1; token(substr(s, 1, 1), col) }
    s = substr(s, k + 1); col += k
  } }

# ------------------------------------------------------------- Structure ----
function last_col(i) { return C[i] + length(T[i]) - 1 }
function source_text(i, j,   s, k, x) {      # the source from token i to token j in one line
  if (i > j) return ""
  if (L[i] == L[j]) s = substr(line[L[i]], C[i], last_col(j) - C[i] + 1)
  else { s = substr(line[L[i]], C[i]); for (k = L[i] + 1; k < L[j]; k++) { x = line[k]; sub(/\/\/.*/, "", x); s = s " " x } s = s " " substr(line[L[j]], 1, last_col(j)) }
  gsub(/[ \t\r]+/, " ", s); return s
}
function pairs(   i, k, t, np, nb) {      # P: partner of a bracket or of a block, E: the opener of the block around a token
  np = nb = 0
  for (i = 1; i <= n; i++) {
    t = T[i]
    if (t in CLOSES) { while (nb && kind_of(B[nb]) != CLOSES[t]) nb--; if (nb) { P[B[nb]] = i; P[i] = B[nb]; nb-- } }
    E[i] = (nb ? B[nb] : 0); for (k = nb; k && T[B[k]] != "class" && !method(B[k]); k--) continue
    CLASS[i] = (k > 0)
    if ((t in OPENS) && !(t == "fork" && (T[i - 1] == "wait" || T[i - 1] == "disable")) && !(t == "class" && T[i - 1] == "typedef")) B[++nb] = i
    else if (t == "(" || t == "[" || t == "{") R[++np] = i
    else if ((t == ")" || t == "]" || t == "}") && np) { P[R[np]] = i; P[i] = R[np]; np-- }
  }
}
function method(i) { if (T[i] !~ /^(function|task)$/) return 0; for (; i <= n && T[i] !~ /^[(;]$/; i++) if (T[i] == ":" && T[i + 1] == ":") return 1; return 0 }      # function void my_sub::write(...)
function kind_of(i) { return (T[i] ~ /case/ ? "case" : T[i]) }
function statement_end(i,   j) {      # last token of the statement that starts at token i, 0: not clear
  if (i < 1 || i > n) return 0
  if (T[i] ~ /^[A-Za-z_]/ && T[i + 1] == ":" && T[i + 2] == "begin") i += 2
  if (T[i] == "unique" || T[i] == "unique0" || T[i] == "priority") i++
  if (T[i] == "begin" || T[i] == "fork" || T[i] ~ /^(rand)?case[xz]?$/) { j = P[i]; if (j && T[j + 1] == ":") j += 2; return j + 0 }
  if (T[i] == "if") { j = statement_end(P[i + 1] + 1); return (j && T[j + 1] == "else" ? statement_end(j + 2) : j) }
  if (T[i] in LOOP) return statement_end(P[i + 1] + 1)
  if (T[i] == "forever") return statement_end(i + 1)
  if (T[i] ~ /^`/) { if (T[i + 1] != "(" || !P[i + 1]) return 0; j = P[i + 1]; return (T[j + 1] == ";" ? j + 1 : j) }
  if (T[i] ~ /^(@|#|do|assert|assume|cover|end|else)$/) return 0
  for (j = i; j <= n && T[j] != ";"; j++) { if (T[j] ~ /^[(\[]$/ || T[j] == "{") { if (!P[j]) return 0; j = P[j] } if (T[j] ~ /^(end|begin|else|endfunction|endtask)$/) return 0 }
  return (j <= n ? j : 0)
}
function owners(   i, j, k) {      # O[else]: the if or assert it belongs to. S[else]: first token of the branch in front of it
  for (i = 1; i <= n; i++) {
    if (T[i] == "if" && T[i + 1] == "(" && P[i + 1]) k = P[i + 1]
    else if (T[i] == "assert") { for (j = i + 1; j < i + 4 && T[j] != "("; j++) continue; if (T[j] != "(" || !P[j]) continue; k = P[j]; if (T[k + 1] == "else") { O[k + 1] = i; S[k + 1] = 0; continue } }
    else continue
    if ((j = statement_end(k + 1)) && T[j + 1] == "else") { O[j + 1] = i; S[j + 1] = k + 1 }
  }
}
function directive(i, j) { for (; i <= j; i++) if (T[i] ~ /^`(ifdef|ifndef|else|elsif|endif|define)$/) return 1; return 0 }

# Where does the code go on when the check did not fail? i, j: first and last token of the message or of the statement around it
# HOW: else (a new branch after token AT), wrap (the statement AT..TO), assert (after token AT), none. COND: the condition. FROM: where the check begins
function passed_branch(i, j,   p, q, k) {
  HOW = "none"; COND = ""; AT = TO = 0; FROM = i
  for (;;) {
    p = i - 1; q = (T[p] == ")" ? P[p] - 1 : 0)
    if (q > 0 && T[q] == "if") {
      COND = source_text(q + 2, p - 1); FROM = q
      if (T[j + 1] == "else") { AT = j + 2; TO = statement_end(AT); if (TO) HOW = "wrap" } else { HOW = "else"; AT = j }
      if (HOW != "none" && directive(q, TO ? TO : j + 1)) HOW = "none"
      if (HOW == "else" || T[AT] == "if") { while (T[q - 1] == "else" && T[O[q - 1]] == "if") q = O[q - 1]; if (T[q - 1] ~ /^(unique0?|priority)$/) HOW = "none" }      # a new else would silence its own check
      return }
    if (T[p] == "else" && (p in O)) {
      FROM = O[p]; k = O[p]; while (T[k] != "(") k++; COND = "not (" source_text(k + 1, P[k] - 1) ")"
      if (S[p]) { HOW = "wrap"; AT = S[p]; TO = p - 1 } else { HOW = "assert"; AT = p - 1 }
      if (directive(FROM, j)) HOW = "none"
      return }
    if (q > 0 && ((T[q] in LOOP) || T[q] == "@")) { i = q; continue }
    if ((q > 0 && T[q] !~ /^`/) || T[p] ~ /^(else|forever|do|:)$/) return      # a branch of a case, or a statement this script does not know
    if (!E[i] || T[E[i]] != "begin" || !P[E[i]]) return
    i = E[i]; j = P[i]; if (T[j + 1] == ":") j += 2
    if (T[i - 1] == ":" && T[i - 2] ~ /^[A-Za-z_]/ && T[i - 3] ~ /^([;]|begin|end|else|[)])$/) i -= 2      # name : begin
  }
}
function find_ids(s,   x, r) { r = ""; while (match(s, PATTERN)) { x = substr(s, RSTART, RLENGTH); if (!index(" " r " ", " " x " ")) r = r (r == "" ? "" : " ") x; s = substr(s, RSTART + RLENGTH) } return r }
function neighbourhood(i, j,   l, s) {      # the lines from token i to token j and the comment above them
  while (T[i - 1] == ")" && (T[P[i - 1] - 1] in LOOP)) i = P[i - 1] - 1
  s = ""; for (l = L[i]; l <= L[j]; l++) s = s " " line[l]
  for (l = L[i] - 1; l > 0 && line[l] ~ /^[ \t]*(\/\/|\/\*|\*)/; l--) s = line[l] " " s
  return s
}
function join(a, b,   x, i, m) { m = split(b, x, " "); for (i = 1; i <= m; i++) if (!index(" " a " ", " " x[i] " ")) a = a (a == "" ? "" : " ") x[i]; return a }

# ---------------------------------------------------------------- Changes ----
# Insert at (line, column) instead of len characters. rank: 1 after a token, 2 in front of a token, 3 the token itself; the inner statement (larger from) first
function change(l, c, rank, from, len, text) { nc++; XL[nc] = l; XC[nc] = c; XR[nc] = rank; XF[nc] = from; XD[nc] = len; XT[nc] = text; HERE[l] = HERE[l] " " nc }
function before(a, b) { if (XC[a] != XC[b]) return XC[a] < XC[b]; if (XR[a] != XR[b]) return XR[a] < XR[b]; return XF[a] > XF[b] }
function changed(l,   a, m, i, j, x, out, pos) {
  m = split(HERE[l], a, " ")
  for (i = 2; i <= m; i++) for (j = i; j > 1 && before(a[j], a[j - 1]); j--) { x = a[j]; a[j] = a[j - 1]; a[j - 1] = x }
  out = ""; pos = 1; for (i = 1; i <= m; i++) { x = a[i]; out = out substr(line[l], pos, XC[x] - pos) XT[x]; pos = XC[x] + XD[x] }
  return out substr(line[l], pos)
}

END {
  pairs(); owners(); m = 0
  # The messages. MA: its first token, MZ: the closing bracket, ME: last token of the statement
  for (i = 1; i <= n; i++) {
    if (!(T[i] in KIND) || T[i + 1] != "(" || !P[i + 1] || T[i - 1] ~ /^(\.|void|function|task)$/) continue
    m++; MA[m] = i; MZ[m] = P[i + 1]; ME[m] = (T[i] !~ /^`/ && T[MZ[m] + 1] == ";" ? MZ[m] + 1 : MZ[m]); PLACE[m] = L[i] (++count[L[i]] > 1 ? "/" count[L[i]] : "")
    na = 1; X[m, 1] = i + 2; for (j = i + 2; j < MZ[m]; j++) { if (T[j] == "(" || T[j] == "[" || T[j] == "{") j = P[j]; else if (T[j] == ",") { Y[m, na] = j - 1; X[m, ++na] = j + 1 } }
    Y[m, na] = MZ[m] - 1; NA[m] = na
    WHAT[m] = KIND[T[i]]; if (!CLASS[i] || na < 2) WHAT[m] = "outside"
  }
  for (k = 1; k <= m; k++) {
    passed_branch(MA[k], ME[k]); HOWS[k] = HOW; ATS[k] = AT; TOS[k] = TO; FROMS[k] = FROM; CONDS[k] = COND
    if (WHAT[k] != "error" && WHAT[k] != "fatal") HOWS[k] = "-"
  }
  if (MODE == "list" || MODE == "show") {
    for (k = 1; k <= m; k++) {
      if (WHAT[k] == "outside") continue
      found = (MODE == "list" ? find_ids(neighbourhood(FROMS[k], MZ[k])) : ID[PLACE[k]])
      if (MODE == "show" && HOWS[k] != "-" && found != "" && counted_by_info(k)) HOWS[k] = "info"
      cond = CONDS[k]; text = source_text(X[k, 2], Y[k, 2]); gsub(/\t/, " ", cond)
      printf "%s\t%s\t%s\t%s\t%s\t%s\n", PLACE[k], WHAT[k], HOWS[k], (cond == "" ? "-" : cond), (text == "" ? "-" : text), (found == "" ? "-" : found)
    }
    exit
  }
  for (k = 1; k <= m; k++) {
    ids = ID[PLACE[k]]; if (WHAT[k] == "outside" || ids == "") continue
    i = MA[k]; change(L[i], C[i], 3, i, length(T[i]), "`req_" WHAT[k]); change(L[i + 1], C[i + 1], 3, i, 1, "(\"" ids "\", ")
    if (T[i] !~ /^`/) {      # uvm_report_error(id, text, verbosity, file, line); as a macro
      want = (WHAT[k] == "info" ? 3 : 2)
      if (NA[k] > want) for (l = L[Y[k, want]]; l <= L[MZ[k]]; l++) {
        from = (l == L[Y[k, want]] ? last_col(Y[k, want]) + 1 : 1); to = (l == L[MZ[k]] ? C[MZ[k]] - 1 : length(line[l])); if (to >= from) change(l, from, 3, i, to - from + 1, "") }
      if (NA[k] < want) change(L[MZ[k]], C[MZ[k]], 2, i, 0, ", UVM_MEDIUM")
      if (ME[k] > MZ[k]) change(L[ME[k]], C[ME[k]], 3, i, 1, "")
    }
    if (HOWS[k] == "-" || HOWS[k] == "none" || counted_by_info(k)) continue
    key = HOWS[k] " " ATS[k]; if (!(key in G)) { order[++ng] = key; GF[key] = FROMS[k]; GT[key] = TOS[k] } G[key] = join(G[key], ids)
  }
  for (g = 1; g <= ng; g++) {
    key = order[g]; split(key, W, " "); at = W[2] + 0; pass = "`req_passed(\"" G[key] "\")"
    if (W[1] == "else") change(L[at], last_col(at) + 1, 1, GF[key], 0, " else " pass)
    else if (W[1] == "assert") change(L[at], last_col(at) + 1, 1, GF[key], 0, " " pass)
    else { change(L[at], C[at], 2, at, 0, "begin " pass " "); change(L[GT[key]], last_col(GT[key]) + 1, 1, at - 0.5, 0, " end") }
  }
  for (l = 1; l <= NR; l++) {
    if (nc && n && l == L[1] && !have_include()) print "`include \"req_macros.svh\"" (line[l] ~ /\r$/ ? "\r" : "")
    print (l in HERE ? changed(l) : line[l])
  }
}
function have_include(   i) { for (i = 1; i < n; i++) if (T[i] == "`include" && index(T[i + 1], "req_macros.svh")) return 1; return 0 }
function counted_by_info(k,   j, x, i, y) {      # the branch of the passed check has a message that names one of its requirements
  if (HOWS[k] != "wrap") return 0
  for (j = 1; j <= m; j++) if (WHAT[j] == "info" && MA[j] >= ATS[k] && MA[j] <= TOS[k] && ID[PLACE[j]] != "") {
    y = split(ID[PLACE[k]], x, " "); for (i = 1; i <= y; i++) if (index(" " ID[PLACE[j]] " ", " " x[i] " ")) return 1 }
  return 0
}
DV_END_OF_FILE
put 'tools/req_ids.sh' 41044af12d1d84f0cdf9b48df3bce0d33557afd90c11e782f588072a3fbed59b <<'DV_END_OF_FILE'
#!/usr/bin/env bash
# req_ids.sh <file>   puts the requirement IDs into the messages of an existing checker, so that its logs show which requirement was checked.
#                     Which message belongs to which requirement is in code_drafts/<name>.ids. The command /add-req-ids fills it in, or you do.
#   1. shows every check below its requirement; you decide whether that is right
#   2. changes only the messages (tb/dv_common/req_macros.svh) and counts the checks that pass. The script does this, not a model.
#      Conditions, limits and expected values stay as they are. The old file goes to log/archive/
# req_ids.sh --list <file> [<Req ID>...]   makes the list, for the command /add-req-ids. Without IDs: the requirements that fit the file best
. "$(dirname "$0")/common.sh"
make=0; [ "${1:-}" != --list ] || { make=1; shift; }
f=${1:-}; [ -n "$f" ] && [ "${f#-}" = "$f" ] || { sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'; exit 1; }
[ -f "$f" ] || die '%s does not exist' "$f"
case "$f" in *dv_common/*) die 'the common layer has the IDs already: %s' "$f" ;; esac
shift; name=$(basename "$f"); ids="code_drafts/${name%.*}.ids"; mkdir -p code_drafts log/archive
tmp=$(mktemp -d) || exit 1; trap 'rm -rf "$tmp"' EXIT
messages() { MODE="$1" IDS="${2:-}" PATTERN="$REQ_PATTERN" awk -f tools/req_ids.awk "$f"; }

if [ "$make" = 1 ]; then
  for_model
  if ! grep -q -x "sha256: $(sha "$f")" "$ids" 2>/dev/null; then      # a list for this file that is already filled in stays
    messages list > "$tmp/list"; [ -s "$tmp/list" ] || die 'there is no UVM message inside a class in %s. An assertion in a module uses dv_counter::sva_fail, see tb/dv_common/dv_counter.svh' "$f"
    { printf '# Which requirement does each message of %s belong to? Used by tools/req_ids.sh\n' "$f"
      printf '# After the line number: one or more requirement IDs, "-" if the message does not report a check of a requirement, "?" if it is not clear\nsha256: %s\n\n' "$(sha "$f")"
      awk -F'\t' '{ printf "%s: %s | %s | %s | %s\n", $1, ($6 == "-" ? "?" : $6), $2, ($4 == "-" ? "no condition" : "if " $4), substr($5, 1, 160) }' "$tmp/list"; } > "$ids"
  fi
  if [ $# -gt 0 ]; then
    for r in "$@"; do [ -f "req/$r.txt" ] || { echo "req/$r.txt does not exist"; continue; }; printf 'Requirement %s: %s\n' "$r" "$(one_line < "req/$r.txt")"; done
  else      # the requirements that share the rarest words with the file: names of signals and registers, numbers, words of the messages
    echo 'Requirements that have the most in common with this file, best first (words of the file, the rare ones count more). The right one can be missing:'
    for r in req/*.txt; do [ -f "$r" ] && printf '%s\t%s\n' "$(basename "$r" .txt)" "$(one_line < "$r")"; done > "$tmp/reqs"
    awk -F'\t' '
      function words(s, W,   w) { split("", W); s = tolower(s); while (match(s, /[a-z][a-z0-9]*|[0-9]+(\.[0-9]+)?/)) { w = substr(s, RSTART, RLENGTH); s = substr(s, RSTART + RLENGTH); if (length(w) > 2 || w ~ /^[0-9][0-9]/) W[w] = 1 } }
      FILENAME == ARGV[1] { words($0, w); for (x in w) code[x] = 1; next }
      { id[++n] = $1; text[n] = $2; words($2, w); for (x in w) { df[x]++; if (x in code) hit[n] = hit[n] " " x } }
      END { for (i = 1; i <= n; i++) { m = split(hit[i], w, " "); s = 0; for (j = 1; j <= m; j++) if (df[w[j]] < 0.3 * n || n < 8) s += 1 / df[w[j]]; if (s > 0) printf "%.4f\t%s: %s\n", s, id[i], text[i] } }' "$f" "$tmp/reqs" |
      sort -t"$(printf '\t')" -k1,1rn -k2,2 | head -15 | cut -f2-
  fi
  printf '\nThe list to fill in: %s\n' "$ids"; cat "$ids"
  exit 0
fi

[ -f "$ids" ] || die 'there is no list for this file. In OpenCode: %s' "/add-req-ids $f"
grep -q -x "sha256: $(sha "$f")" "$ids" || die '%s was made for another state of the file. Delete it and make it again: %s' "$ids" "/add-req-ids $f"
tr -d '\r' < "$ids" | grep -E '^[0-9]+(/[0-9]+)?:' | sed -E 's/^([0-9\/]+):[[:space:]]*([^|]*).*/\1\t\2/; s/[[:space:],]+$//; s/([A-Za-z0-9])[ ,]+/\1 /g' | awk -F'\t' '$2 != "-" && $2 != "?" && $2 != ""' > "$tmp/ids"
[ -s "$tmp/ids" ] || die 'no message in %s has a requirement ID' "$ids"
messages show "$tmp/ids" > "$tmp/show"; errors=0
while IFS=$'\t' read -r place r; do
  grep -q "^$place	" "$tmp/show" || { say 'ERROR: there is no message in line %s of %s' "$place" "$f"; errors=1; }
  for x in $r; do
    if ! printf '%s' "$x" | grep -q -x -E -- "$REQ_PATTERN"; then say "ERROR: line %s: '%s' is not a requirement ID" "$place" "$x"; errors=1
    elif [ ! -f "req/$x.txt" ]; then say 'ERROR: line %s: %s does not exist' "$place" "req/$x.txt"; errors=1; fi
  done
done < "$tmp/ids"
[ "$errors" = 0 ] || die 'correct these first: %s' "$ids"

show() {  # <place> <kind> <condition> <text>
  local at; at=$(printf '%-6s' "$1")
  case "$2" in
    info) say '    %s passed' "$at" ;;
    warning) say '    %s warning, gets the ID but is not counted' "$at" ;;
    *) if [ "$3" = - ]; then say '    %s error, without a condition around it' "$at"; else say '    %s error if %s' "$at" "${3:0:150}"; fi ;;
  esac
  printf '           %s\n' "${4:0:150}"
}
for r in $(cut -f2 "$tmp/ids" | tr ' ' '\n' | sort -u); do
  printf '\n%s\n  | %s\n' "$r" "$(one_line < "req/$r.txt")"
  while IFS=$'\t' read -r place kind how cond text found; do
    case " $found " in *" $r "*) ;; *) continue ;; esac
    show "$place" "$kind" "$cond" "$text"
    [ "$how" != none ] || { printf '           '; say 'counted only when it fails. By hand, where the code goes on if it passes: %s' "\`req_passed(\"$found\")"; }
  done < "$tmp/show"
done
printf '\n'; none=$(awk -F'\t' '$6 == "-" && ($2 == "error" || $2 == "fatal") { print $1 }' "$tmp/show" | paste -sd, - | sed 's/,/, /g')
[ -z "$none" ] || say 'Errors that stay without a requirement, lines: %s' "$none"
unclear=$(tr -d '\r' < "$ids" | grep -E '^[0-9]+(/[0-9]+)?:[[:space:]]*\?' | cut -d: -f1 | paste -sd, - | sed 's/,/, /g')
[ -z "$unclear" ] || say 'Not decided yet (? in the list), lines: %s' "$unclear"
by_person; say 'Does each check belong to the requirement above it? [y/n]'; read -r answer
case " $(local_text 'y yes') " in *" $(printf '%s' "${answer:-none}" | tr 'A-Z' 'a-z') "*) ;; *) echo; say 'Nothing was changed. To correct it: %s' "$ids"; exit 1 ;; esac

messages apply "$tmp/ids" > "$tmp/new"; [ -s "$tmp/new" ] || die '%s could not be changed' "$f"
old="log/archive/$name.$(date +%Y%m%d_%H%M%S)"; cp "$f" "$old"; cat "$tmp/new" > "$f"; rm -f "$ids"
say '%s: %s message(s) name their requirement now. The file before it: %s' "$f" "$(wc -l < "$tmp/ids")" "$old"
say 'Compile it: %s. To see the changes: %s' './compile.sh' "diff $old $f"
csv_read checker_locks.csv 2>/dev/null | awk -F'\t' -v f="$f" '$2 == f { print $1 }' | sort -u | while IFS= read -r c; do say 'It was locked, lock it again after a look at the changes: %s' "tools/lock.sh \"$c\" \"<evidence>\" $f"; done
# shellcheck disable=SC2086
grep -rq 'dv_counter::report' $TB_DIRS --include='*.sv' --include='*.svh' --exclude-dir=dv_common 2>/dev/null ||
  say 'One line is missing in report_phase of your own base test, then the numbers of each requirement are at the end of every log: %s' 'dv_common_pkg::dv_counter::report();'
exit 0
DV_END_OF_FILE
put 'tools/req_log.awk' 031aee36acae70fc272d7bc107820a35da8ae0fb51921ab2346ad64c8ef15fe8 <<'DV_END_OF_FILE'
# req_log.awk: which requirement was checked in which log. Called by req_log.sh.
# Input: for each log a line "\001<path>", then its lines that matter as "<line number>:<text>" (grep -n)
# Output, one line for each requirement and checker of a log: requirement, log, test, seed, checker, checks, failed, result of the log, line of the
# first check, line of the first error that names the requirement, in the test case (yes, no, -), counted by (counter: the lines CHECKS_REQ at the end of the log, messages: the messages that name the requirement)
# and for each log of a test a line "\002<path>", tab, "PASS" or "FAIL", tab, number of requirements in it. The test of a checker (ct_*) says nothing
# about the design and is left out
# Environment: PATTERN (format of the requirement IDs), KNOWN (file with the requirement IDs of the project, one per line; empty: all are accepted)
BEGIN { PATTERN = ENVIRON["PATTERN"]; OFS = "\t"; if (ENVIRON["KNOWN"] != "") while ((getline s < ENVIRON["KNOWN"]) > 0) { known[s] = 1; has_known = 1 } }
function last_number(s) { sub(/[ \t]+$/, "", s); sub(/.*[^0-9]/, "", s); return s + 0 }
function clear() { split("", first); split("", total); split("", bad); split("", order); split("", listed); split("", errors); split("", infos); split("", at); split("", wrong_at); split("", from); split("", named); split("", counted); split("", sum); nk = nn = 0; test = seed = "-"; e = f = -1; summary = tool = 0; result = ""; has_list = 0 }
function key(r, c, n) { k = r "\t" c; if (!(k in first)) { first[k] = n; order[++nk] = k } return k }
function finish(   i, k, p, r, c, n, state) {
  if (log_ == "" || test ~ /^ct_/ || (test == "-" && !summary && !nk)) return
  state = (result != "" ? result : (summary && e == 0 && f == 0 && !tool ? "PASS" : "FAIL"))
  for (i = 1; i <= nk; i++) {
    k = order[i]; split(k, p, "\t"); r = p[1]; if (!(r in counted)) { counted[r] = 1; n++ } sum[r] += bad[k]
    if (!(k in total)) total[k] = "1 or more"      # no totals in the log: it did not get to its end, or nobody calls report()
    print r, log_, test, seed, p[2], total[k], bad[k] + 0, state, first[k], (bad[k] && (r in wrong_at) ? wrong_at[r] : "-"), (has_list ? ((r in listed) ? "yes" : "no") : "-"), "counter"
  }
  for (i = 1; i <= nn; i++) {      # named in messages only, or more errors than the counters know of
    r = named[i]; c = errors[r] + infos[r]; if (r in counted) { c = errors[r] - sum[r]; if (c <= 0) continue } else n++
    print r, log_, test, seed, from[r], c, (r in counted ? c : errors[r] + 0), state, at[r], (r in wrong_at ? wrong_at[r] : "-"), (has_list ? ((r in listed) ? "yes" : "no") : "-"), "messages"
  }
  print "\002" log_, state, n + 0
}
function component(s) { if (match(s, /@[ \t]*[0-9.]+[ \t]*[munpf]?s?[ \t]*:[ \t]*[^ \t]+/)) { s = substr(s, RSTART, RLENGTH); sub(/.*[ \t:]/, "", s); return s } return "-" }
/^\001/ { finish(); clear(); log_ = substr($0, 2); next }
{ sub(/\r$/, ""); i = index($0, ":"); n = substr($0, 1, i - 1) + 0; s = substr($0, i + 1) }
s ~ /^## / {      # written by run_seed
  if (s ~ /^## Test case *: /) { test = s; sub(/^[^:]*: */, "", test) }
  else if (s ~ /^## Seed *: /) { seed = s; sub(/^[^:]*: */, "", seed) }
  else if (s ~ /^## Result *: /) { result = s; sub(/^[^:]*: */, "", result); sub(/ .*/, "", result) }
  else if (s ~ /^## Requirements *: /) { x = s; sub(/^[^:]*: */, "", x); m = split(x, a, " "); for (i = 1; i <= m; i++) { listed[a[i]] = 1; has_list = 1 } }
  next }
{ sub(/^#[ \t]*/, "", s) }
(i = index(s, "[DV_COUNT] FIRST_CHECK ")) { if (split(substr(s, i + 23), a, " ") >= 2) key(a[1], a[2], n); next }
(i = index(s, "[DV_COUNT] CHECKS_REQ ")) {
  x = substr(s, i + 22); if (split(x, a, " ") < 2) next
  i = index(a[2], "="); if (!i) next
  k = key(a[1], substr(a[2], 1, i - 1), n); total[k] = substr(a[2], i + 1) + 0; bad[k] = (match(x, /FAILED=[0-9]+/) ? substr(x, RSTART + 7, RLENGTH - 7) + 0 : 0); next }
index(s, "[DV_COUNT]") { next }
s ~ /--- UVM Report Summary ---/ { summary = 1; next }
s ~ /^UVM_ERROR[ \t]*:[ \t]*[0-9]+[ \t]*$/ { e = last_number(s); next }
s ~ /^UVM_FATAL[ \t]*:[ \t]*[0-9]+[ \t]*$/ { f = last_number(s); next }
s ~ /\[RNTST\] Running test / { if (test == "-") { test = s; sub(/.*Running test /, "", test); sub(/[^A-Za-z0-9_].*/, "", test) } next }
s ~ /^\*\* (Error|Fatal)/ || s ~ /^(\[[0-9]+\] )?%Error/ { tool++; next }
s ~ /^Errors: [0-9]+/ { x = s; sub(/^Errors: /, "", x); if (x + 0 > 0) tool++; next }
s ~ /[Ss][Vv]_?[Ss][Ee][Ee][Dd]/ { if (seed == "-" && match(s, /[Ss][Vv]_?[Ss][Ee][Ee][Dd][ \t=:]+[0-9]+/)) { seed = substr(s, RSTART, RLENGTH); sub(/.*[^0-9]/, "", seed) } }
s ~ /^UVM_(INFO|ERROR|FATAL|WARNING)/ && match(s, PATTERN) {
  x = s; split("", seen)
  while (match(x, PATTERN)) { r = substr(x, RSTART, RLENGTH); x = substr(x, RSTART + RLENGTH); if ((r in seen) || (has_known && !(r in known))) continue; seen[r] = 1
    if (!(r in at)) { at[r] = n; from[r] = component(s); named[++nn] = r }
    if (s ~ /^UVM_(ERROR|FATAL)/) { if (!errors[r]++) wrong_at[r] = n } else if (s ~ /^UVM_INFO/) infos[r]++ } }
END { finish() }
DV_END_OF_FILE
put 'tools/req_log.sh' e89907a6e8a186189fc905423bb60d17e0fdbcbb761e73545bb1fefe9ed7c4b1 <<'DV_END_OF_FILE'
#!/usr/bin/env bash
# req_log.sh                        which log checked which requirement: the last run of each test and the newest official run -> log/req_log.csv (Excel)
# req_log.sh <log or folder...>     the same for other logs, for example of your existing regression -> log/req_log_other.csv
# req_log.sh <Req ID or test...>    shows the logs of a requirement, or the requirements of a test
#   Everything comes from the logs: the numbers of the checkers (lines CHECKS_REQ). If a log has none, the messages that name a requirement are
#   counted: UVM_INFO as passed, UVM_ERROR and UVM_FATAL as failed ("messages" in the last column).
# Option -o <file>: where the list goes
. "$(dirname "$0")/common.sh"
HEADER='req;log;test;seed;checker;checks;failed;result_of_the_log;line_of_the_first_check;line_of_the_first_error;listed_in_the_test_case;counted_by'
case "${1:-}" in -h|--help) sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;; esac
out=''; [ "${1:-}" != -o ] || { out=$2; shift 2; }
tmp=$(mktemp -d) || exit 1; trap 'rm -rf "$tmp"' EXIT
mkdir -p log
ask=''; for a in "$@"; do if [ ! -e "$a" ]; then ask="$ask $a"; fi; done      # names of requirements and tests, not files
[ -z "$ask" ] || set --
if [ $# -eq 0 ]; then
  newest=$(ls -d official/*/ 2>/dev/null | tail -1); out=${out:-log/req_log.csv}
  # shellcheck disable=SC2086
  { find log -mindepth 2 -maxdepth 2 -name 'seed_*.log' ! -path 'log/archive/*' 2>/dev/null | sort; [ -z "$newest" ] || find "$newest" -name '*.log' | sort; } > "$tmp/logs"
else
  out=${out:-log/req_log_other.csv}
  for f in "$@"; do if [ -d "$f" ]; then find "$f" -type f \( -name '*.log' -o -name '*.txt' -o -name '*.out' -o -name 'transcript*' \) | sort; else printf '%s\n' "$f"; fi; done > "$tmp/logs"
fi
for r in req/*.txt; do [ -f "$r" ] && basename "$r" .txt; done > "$tmp/known"
matters='^## |\[DV_COUNT\]|\[RNTST\] Running test |--- UVM Report Summary ---|^#?[[:space:]]*UVM_(ERROR|FATAL)|^#?[[:space:]]*\*\* (Error|Fatal)|%Error|^#?[[:space:]]*Errors: [0-9]|[Ss][Vv]_?[Ss][Ee][Ee][Dd]'
while IFS= read -r f; do printf '\001%s\n' "$f"; grep -a -n -E "$matters|$REQ_PATTERN" "$f"; done < "$tmp/logs" |
  PATTERN="$REQ_PATTERN" KNOWN="$tmp/known" awk -f tools/req_log.awk > "$tmp/all"
grep -a "^$(printf '\002')" "$tmp/all" | tr -d '\002' > "$tmp/runs"; grep -a -v "^$(printf '\002')" "$tmp/all" | sort -t"$(printf '\t')" -k1,1 -k2,2 -k5,5 > "$tmp/rows"

if [ -n "$ask" ]; then
  for a in $ask; do
    a=$(tc_name "$a"); A="$a" awk -F'\t' '$1 == ENVIRON["A"] || $3 == ENVIRON["A"]' "$tmp/rows" > "$tmp/hit"
    [ -s "$tmp/hit" ] || { say '%s: no log checks it' "$a"; continue; }
    printf '%s\n' "$a"
    while IFS=$'\t' read -r r f test _ checker checks bad state line wrong own _; do
      [ "$bad" = 0 ] || [ "$wrong" = - ] || line=$wrong
      [ "$own" != no ] || state="$state, $(say 'not the subject of this test case')"
      say '  %s  %s:%s  %s check(s) by %s, %s failed, log: %s' "$([ "$r" = "$a" ] && printf '%s' "$test" || printf '%s' "$r")" "$f" "$line" "$checks" "$checker" "$bad" "$state"
    done < "$tmp/hit"
  done
  exit 0
fi

cut -f1 "$tmp/rows" | sort -u > "$tmp/checked"; none=''; n_none=0
while IFS= read -r r; do grep -q -x -F -- "$r" "$tmp/checked" && continue; if no_test "$r"; then printf '%s\tNOT BY A TEST\n' "$r"; else printf '%s\tNO LOG\n' "$r"; fi; done < "$tmp/known" > "$tmp/gaps"
n_none=$(grep -c 'NO LOG$' "$tmp/gaps"); none=$(grep 'NO LOG$' "$tmp/gaps" | cut -f1 | head -10 | tr '\n' ' ')
sort -t"$(printf '\t')" -k1,1 -k2,2 -k5,5 "$tmp/rows" "$tmp/gaps" | csv_write "$out" "$HEADER"
say '%s log(s) of tests, %s requirement(s) were checked in them' "$(wc -l < "$tmp/runs")" "$(grep -c -v -x NO_REQ "$tmp/checked")"
[ "$n_none" = 0 ] || say 'Requirements that no log checks: %s: %s' "$n_none" "$none$([ "$n_none" -le 10 ] || echo "(+$((n_none - 10)))")"
silent=$(awk -F'\t' '$3 == 0 { n++; if (n <= 3) s = s " " $1 } END { if (n) print n "\t" s }' "$tmp/runs")
[ -z "$silent" ] || say 'Logs that do not name any requirement: %s, for example:%s. To put the IDs into the messages of a checker, in OpenCode: %s' "$(printf '%s' "$silent" | cut -f1)" "$(printf '%s' "$silent" | cut -f2)" '/add-req-ids <file>'
awk -F'\t' '$7 > 0 && !(($1, $2) in s) { s[$1, $2] = 1; if (++n <= 5) print $1 "\t" $2 ":" ($10 == "-" ? $9 : $10) }' "$tmp/rows" | while IFS=$'\t' read -r r f; do say 'Failed check of %s: %s' "$r" "$f"; done
say 'The list: %s' "$out"
DV_END_OF_FILE
put 'tools/scan_old.sh' fc75703ba45536ee29849adf1bef3025dcc18445ddcd45bcb60e6c2be5b71d3f <<'DV_END_OF_FILE'
#!/usr/bin/env bash
# scan_old.sh <folder...>: inventory of existing tests (class, Req ID, use of force, most used tasks and sequences)
. "$(dirname "$0")/common.sh"
[ $# -ge 1 ] || die 'Usage: %s' 'tools/scan_old.sh <folder...>'
g=$(mktemp -d) || exit 1; trap 'rm -rf "$g"' EXIT
find "$@" -type f \( -name '*.sv' -o -name '*.svh' \) 2>/dev/null | sort > "$g/files"
[ -s "$g/files" ] || die 'there is no .sv or .svh file below %s' "$*"
echo "## Files ($(wc -l < "$g/files"))"; echo "file | class | parent class | lines | lines with force/backdoor | lines not in English | Req ID"
while IFS= read -r f; do
  strip_comments "$f" code > "$g/code"; cat "$g/code" >> "$g/all"
  printf '%s | %s | %s | %s | %s | %s\n' "$f" \
    "$(awk 'match($0, /(^|[ \t])class[ \t]+[A-Za-z0-9_]+/) { x = substr($0, RSTART, RLENGTH); sub(/.*class[ \t]+/, "", x); u = "-"; if (match($0, /extends[ \t]+[A-Za-z0-9_:]+/)) { u = substr($0, RSTART, RLENGTH); sub(/extends[ \t]+/, "", u) } print x " | " u; v = 1; exit } END { if (!v) print "- | -" }' "$g/code")" \
    "$(wc -l < "$f")" \
    "$(grep -a -n -E '(^|[^A-Za-z0-9_$])(force|release)([^A-Za-z0-9_$]|$)|uvm_hdl_|UVM_BACKDOOR|\.(peek|poke)[ \t]*\(' "$g/code" | cut -d: -f1 | head -5 | tr '\n' ' ')" \
    "$(as_utf8 "$f" | turkish | wc -l)" \
    "$(grep -a -oE "$REQ_PATTERN" "$f" | sort -u | head -8 | tr '\n' ' ')"
done < "$g/files"
count() { sort | uniq -c | sort -rn | head -"$1" | awk '{ n = $1; $1 = ""; printf "%6d %s\n", n, $0 }'; }
echo; echo "## Most used tasks and functions (how many times)"
grep -a -oE '[A-Za-z_][A-Za-z0-9_.]*[ \t]*\(' "$g/all" | tr -d ' \t(' | grep -v -E '^(if|for|foreach|while|repeat|case|casex|casez|function|task|new|super\..*|assert|return|wait|fork|begin|int|bit|logic|disable|randomize|with|inside|class|extends|type_id.*|.*::.*)$' | count 40
echo; echo "## Sequence starts"
grep -a -oE '`uvm_do[a-z_]*[ \t]*\([ \t]*[A-Za-z0-9_]+|[A-Za-z0-9_]+\.start[ \t]*\([^)]*\)' "$g/all" | tr -s ' \t' ' ' | count 25
echo; echo "## Sequence and transaction types in use"
grep -a -oE '[A-Za-z0-9_]+(_seq|_sequence|_txn|_transaction|_item)([^A-Za-z0-9_]|$)' "$g/all" | grep -oE '[A-Za-z0-9_]+' | count 25
DV_END_OF_FILE
put 'tools/scan_vip.sh' 9ccc950fc7f7c4603f668a620e1a7f06457aaba1fdbe04fe9419da4ca47da77c <<'DV_END_OF_FILE'
#!/usr/bin/env bash
# scan_vip.sh <vip folder>              lists the classes that look like transactions
# scan_vip.sh <vip folder> <class...>   time functions, fields, other functions and parent classes of a class
# scan_vip.sh <vip folder> <file...>    VIP classes used in these files (e.g. the existing subscriber)
# With VIP_INDEX and VIP_SOURCES (tools/vip.sh class) the lists of vip_text/ are used instead of reading the folder again.
# Only reads, changes nothing. It does not open encrypted parts, it says that they are encrypted.
. "$(dirname "$0")/common.sh"
LIMIT=60                                             # at most this many fields and this many functions per class
[ $# -ge 1 ] || { sed -n '2,5p' "$0" | sed 's/^# //'; exit 1; }
V=${1%/}; shift
[ -d "$V" ] || die 'the folder %s does not exist or is not visible from this machine' "$V"
g=$(mktemp -d) || exit 1; trap 'rm -rf "$g"' EXIT

# -------------------------------------------------------------- Class index --
if [ -s "${VIP_INDEX:-}" ]; then V='the VIP folders'; cp "$VIP_INDEX" "$g/index"; tr '\n' '\0' < "$VIP_SOURCES" > "$g/files"; else
find -L "$V" -type f \( -name '*.sv' -o -name '*.svh' -o -name '*.svp' -o -name '*.svhp' -o -name '*.v' -o -name '*.vh' -o -name '*.vp' -o -name '*.svi' \) \
  -print0 2>/dev/null > "$g/files"
[ -s "$g/files" ] || die 'there is no SystemVerilog file below %s' "$V"
xargs -0 grep -HnaE '^[[:space:]]*(virtual[[:space:]]+)?class[[:space:]]+[A-Za-z_]' < "$g/files" 2>/dev/null | tr -d '\r' | grep -av '\\[[:space:]]*$' |      # a line that ends with \ is inside a macro
  awk '{ i = index($0, ":"); d = substr($0, 1, i - 1); r = substr($0, i + 1); i = index(r, ":"); n = substr(r, 1, i - 1); s = substr(r, i + 1)
         sub(/^[ \t]*(virtual[ \t]+)?class[ \t]+((automatic|static)[ \t]+)?/, "", s); ad = s; sub(/[^A-Za-z0-9_].*/, "", ad)
         if (ad !~ /^uvm_/) print ad "\t" d "\t" n }' > "$g/index"
fi
[ -s "$g/index" ] || die 'no class definition below %s. The files may be fully encrypted or a compiled library' "$V"

encrypted() { grep -qaiE '^[[:space:]]*`(pragma[[:space:]]+protect|protected|protect)' "$1"; }

# <file> <line>: header and members of a class. U <parent>, F <function>, A <field>, G <local or protected member>
members() {
  tail -n +"$2" "$1" | strip_comments - code | awk '
    function trim(x) { gsub(/[ \t]+/, " ", x); sub(/^ /, "", x); sub(/ $/, "", x); return x }
    function no_macro(x,   k, depth, c) {                 # a macro without a semicolon sticks to the next declaration
      x = trim(x)
      while (x ~ /^`[A-Za-z_]/) {
        sub(/^`[A-Za-z_][A-Za-z0-9_]* ?/, "", x)
        if (x ~ /^\(/) { depth = 0; for (k = 1; k <= length(x); k++) { c = substr(x, k, 1); if (c == "(") depth++; else if (c == ")" && !--depth) break }; x = trim(substr(x, k + 1)) }
      }
      return x }
    function declaration(x,   pre) {
      x = no_macro(x); if (x == "") return
      if (!header) { header = 1; u = x; if (sub(/^.*[^A-Za-z0-9_]extends /, "", u)) print "U\t" u; else print "U\t-"; return }
      pre = x; sub(/(function|task)([^A-Za-z0-9_].*|$)/, "", pre)
      if (x ~ /^((extern|static|virtual|local|protected|pure) )*(function|task) /) {
        if (pre !~ /extern|pure/) body = 1
        print (pre ~ /local|protected/ ? "G" : "F") "\t" x; return }
      if (x ~ /^(typedef|import|export|parameter|localparam|constraint|static constraint|extern constraint|extern static constraint)( |$)/) return
      print (x ~ /^((rand|randc|static|const|var) )*(local|protected) /) ? "G\t" x : "A\t" x }
    function word_end() {
      if (w == "") return
      if (w == "endclass" && !body) { finished = 1 }
      else if (body && (w == "endfunction" || w == "endtask")) { body = 0; s = ""; label = 1 }
      else if (group && w == "endgroup") { group = 0; s = ""; label = 1 }
      else if (!body && w == "covergroup") group = 1
      w = "" }
    /^[ \t]*`define/ || macro { macro = ($0 ~ /\\[ \t]*$/); next }
    /^[ \t]*`(ifdef|ifndef|elsif|else|endif|include|undef|timescale|pragma|resetall|default_nettype|line|protect)/ { next }
    { r = $0 " "; n = length(r)
      for (i = 1; i <= n && !finished; i++) {
        c = substr(r, i, 1)
        if (label == 1) { if (c ~ /[ \t]/) continue; if (c == ":") { label = 2; continue } label = 0 }
        if (label == 2) { if (c ~ /[ \t]/) continue; label = 3 }
        if (label == 3) { if (c ~ /[A-Za-z0-9_]/) continue; label = 0 }
        if (c ~ /[A-Za-z0-9_$`]/) { w = w c; if (!body && !group) s = s c; continue }
        word_end(); if (finished) break
        if (body || group) continue
        if (label == 1) { if (c == ":") label = 2; continue }
        if (c == ";" && !par && !brace) { declaration(s); s = ""; continue }
        s = s c
        if (c == "(") par++; else if (c == ")") par--; else if (c == "{") brace++
        else if (c == "}") { brace--; if (!brace && no_macro(s) ~ /^((extern|static) )*constraint /) s = "" }
      }
      if (finished) exit }'
}

TIMES='(^|_)(end|begin|start|stop|first|last)(_|$)|time|durat|delay|gap|period|latency|stamp'
other=${TR['names of time functions']:-}; TIMES="$TIMES${other:+|$other}"      # in-house VIPs can have names that are not English
print_class() {  # <name> <depth>
  local name=$1 depth=$2 n file line parent
  if grep -qxF -- "$name" "$g/printed" 2>/dev/null; then [ "$depth" = 0 ] || { echo; echo "### $name (parent class): see above"; }; return; fi
  printf '%s\n' "$name" >> "$g/printed"
  n=$(awk -F'\t' -v a="$name" '$1 == a' "$g/index" | sort -u | tee "$g/defs" | wc -l)
  if [ "$n" = 0 ]; then echo; echo "## $name"; echo "definition: NOT FOUND below $V"; return; fi
  IFS=$'\t' read -r _ file line < "$g/defs"
  members "$file" "$line" > "$g/members"
  parent=$(sed -n 's/^U\t//p' "$g/members" | head -1)
  echo; [ "$depth" = 0 ] && echo "## $name" || echo "### $name (parent class)"
  echo "definition: $file:$line"; echo "extends: $parent"
  [ "$n" -gt 1 ] && { echo "WARNING: $n definitions with this name, the first one is shown. Check which one is compiled:"; cut -f2,3 "$g/defs" | tr '\t' ':' | sed 's/^/  /' | head -8; }
  encrypted "$file" && echo "WARNING: this file has an encrypted part, some fields or functions may be missing in the list"
  # Name of a member: before "(" in a function, the last word in a field
  Z="$TIMES" awk -F'\t' '
    function no_params(x,   i, k, depth, c) {             # drops the #(...) parameters of the type
      while ((i = match(x, /# ?\(/))) {
        depth = 0; for (k = i; k <= length(x); k++) { c = substr(x, k, 1); if (c == "(") depth++; else if (c == ")" && !--depth) break }
        x = substr(x, 1, i - 1) " " substr(x, k + 1) }
      return x }
    $1 == "F" || $1 == "A" {
      a = no_params($2); if ($1 == "F") sub(/ ?\(.*/, "", a); else { sub(/ ?=.*/, "", a); while (sub(/ ?\[[^]]*\]$/, "", a)) ; sub(/ ?,.*/, "", a) }
      t = a; sub(/.*[^A-Za-z0-9_$]/, "", a)
      z = (tolower(a) ~ ENVIRON["Z"] || t ~ /(^| )(time|realtime)( |$)/) && a != "new"
      print (z ? "Z" : $1) "\t" a "\t" substr($2, 1, 220) }' "$g/members" > "$g/sorted"
  cut -f2 "$g/sorted" >> "$g/names"
  section() { local n; n=$(grep -c "^$1	" "$g/sorted"); [ "$n" -gt 0 ] || return 0; echo "$2 ($n):"; grep "^$1	" "$g/sorted" | cut -f3 | head -"$3" | sed 's/^/  /'; [ "$n" -le "$3" ] || echo "  ... $((n - $3)) more"; }
  section Z 'may be related to time' 40
  if [ "$depth" = 0 ]; then section A 'fields' $LIMIT; section F 'other functions' $LIMIT; else section A 'fields' 20; section F 'other functions' 20; fi
  n=$(grep -c '^G' "$g/members"); [ "$n" = 0 ] || echo "local/protected members not shown: $n (an adapter cannot reach them)"
  parent=$(printf '%s' "$parent" | sed -e 's/[ #(].*//' -e 's/.*:://')
  case "$parent" in
    -|'') ;;
    uvm_sequence_item|uvm_transaction|ovm_sequence_item|ovm_transaction) echo "time functions inherited from $parent: get_begin_time(), get_end_time(). They return -1 if the VIP does not call begin_tr/end_tr" ;;
    uvm_*|ovm_*) ;;
    *) [ "$depth" -ge 4 ] || print_class "$parent" $((depth + 1)) ;;
  esac
}
time_units() {
  echo; echo "## Time unit declarations in the folder (number of files)"
  xargs -0 grep -haoE '^[[:space:]]*(`timescale[[:space:]]+[0-9]+[[:space:]]*[munpf]?s[[:space:]]*/[[:space:]]*[0-9]+[[:space:]]*[munpf]?s|timeunit[^;]*;)' < "$g/files" 2>/dev/null |
    tr -s ' \t\r' ' ' | sed 's/^ //' | sort | uniq -c | sort -rn | head -6 | grep . ||
    echo "  none: the unit comes from -timescale in the compile command or from a file compiled earlier"
}

# ----------------------------------------------------------------- List -----
if [ $# -eq 0 ]; then
  grep -iE '^[^	]*(txn|trans|item|packet|pkt|frame|msg|message|transfer|xfer|word|data)' "$g/index" | sort -u > "$g/candidates" || cp "$g/index" "$g/candidates"
  echo "## $V: $(cut -f1 "$g/index" | sort -u | wc -l) classes, $(cut -f1 "$g/candidates" | sort -u | wc -l) look like a transaction"
  awk -F'\t' '{ print $1 " | " $2 ":" $3 }' "$g/candidates" | head -200
  [ "$(wc -l < "$g/candidates")" -le 200 ] || echo "... the list is cut, give a smaller subfolder"
  exit 0
fi

classes=''; n_files=0
for a in "$@"; do
  if [ -f "$a" ]; then n_files=$((n_files + 1)); continue; fi
  case "$a" in *[!A-Za-z0-9_]*) die '%s does not exist' "$a" ;; *) classes="$classes $a" ;; esac
done
if [ "$n_files" -gt 0 ] && [ -n "$classes" ]; then die 'give either files or class names, not both:%s' "$classes"; fi

# --------------------------------------------------- From existing files ----
if [ "$n_files" -gt 0 ]; then
  for f in "$@"; do strip_comments "$f" code; done > "$g/code"
  grep -oE '[A-Za-z_][A-Za-z0-9_]*' "$g/code" | sort -u > "$g/words"
  sed -n -E 's/^[[:space:]]*(virtual[[:space:]]+)?class[[:space:]]+([A-Za-z0-9_]+).*/\2/p' "$g/code" | sort -u > "$g/own"
  # The file may use the VIP class through a typedef
  # shellcheck disable=SC2086
  { printf '%s\0' "$@"; find $TB_DIRS -type f \( -name '*.sv' -o -name '*.svh' \) -print0 2>/dev/null; cat "$g/files"; } |
    xargs -0 grep -hE -A6 '^[[:space:]]*typedef[[:space:]]+[A-Za-z_]' 2>/dev/null | tr '\r\n' '  ' | tr ';' '\n' |
    sed -n -E 's/^.*typedef[[:space:]]+([A-Za-z0-9_:]+)([^A-Za-z0-9_:].*)?[^A-Za-z0-9_]([A-Za-z0-9_]+)[[:space:]]*$/\3	\1/p' | sed 's/	.*::/	/' | sort -u > "$g/typedef"
  awk -F'\t' 'NR == FNR { k[$1] = 1; next } $1 in k { print $1 "\t" $2 }' "$g/words" "$g/typedef" > "$g/aliases"
  { cat "$g/words"; cut -f2 "$g/aliases"; } | sort -u | grep -vxF -f "$g/own" |
    awk -F'\t' 'NR == FNR { v[$1] = 1; next } $1 in v' "$g/index" - > "$g/found"
  [ -s "$g/found" ] || die 'no class that is defined below %s is used in %s. If the transaction type is defined in another file, add that file' "$V" "$*"
  while IFS=$'\t' read -r alias original; do grep -qxF -- "$original" "$g/found" && echo "typedef: $alias = $original"; done < "$g/aliases"
  while IFS= read -r name; do print_class "$name" 0; done < "$g/found"
  pattern=$(sort -u "$g/names" | grep -vE '^(new|.{0,2})$' | head -400 | tr '\n' '|'); pattern=${pattern%|}
  if [ -n "$pattern" ]; then
    echo; echo "## How these files use them today"
    grep -nE "\\.($pattern)([^A-Za-z0-9_]|\$)|[\$]cast" "$@" /dev/null | tr -d '\r' | tr -s ' \t' ' ' | cut -c1-200 | head -40 | sed 's/^/  /' | grep . || echo "  no line uses a member of the VIP"
  fi
  # Port that the subscriber is connected to
  # shellcheck disable=SC2086
  while IFS= read -r name; do
    for i in $(grep -rhE --include='*.sv' --include='*.svh' "^[[:space:]]*$name([[:space:]]*#[[:space:]]*\\(.*\\))?[[:space:]]+[A-Za-z0-9_]+[[:space:]]*(\\[[^]]*\\])?[[:space:]]*;" $TB_DIRS 2>/dev/null | sed -E -e 's/[[:space:]]*(\[[^]]*\])?[[:space:]]*;.*//' -e 's/.*[^A-Za-z0-9_]//' | sort -u); do
      grep -rnE --include='*.sv' --include='*.svh' "connect.*[^A-Za-z0-9_]$i([^A-Za-z0-9_]|\$)" $TB_DIRS 2>/dev/null
    done
  done < "$g/own" | tr -d '\r' | tr -s ' \t' ' ' | sort -u | head -10 > "$g/connected"
  [ -s "$g/connected" ] && { echo; echo "## Connected to"; sed 's/^/  /' "$g/connected"; }
else
  for name in $classes; do print_class "$name" 0; done
fi
[ -s "${VIP_INDEX:-}" ] || time_units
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
put 'tools/split_reqs.sh' 5513a5d4f5a7178d4554289a8d89d35a4b84f849f2452e96a92690be2307657b <<'DV_END_OF_FILE'
#!/usr/bin/env bash
# split_reqs.sh <rs.csv>                           shows the first rows with the numbers of the columns
# split_reqs.sh <rs.csv> <ID column> <text column> [<column>=<value>]
#                                                  writes each requirement of the RS to req/<ID>.txt
#   Column: its name in the header or its number. Save as "CSV UTF-8" in Excel; the separator is found automatically.
#   If one cell has the ID and then the text, give the same column twice.
#   <column>=<value>: only these rows are requirements, e.g. "Type=Requirement" if headings and notes have an ID, too.
#   Other columns go to req/<ID>.extra as "header: value" (DAL, verification method...).
#   Rows without an ID (headings, interface definitions, notes) are kept in req/rows.tsv: a requirement often needs them.
#   A script carries the text, not a model, so it stays the same word for word.
#   If the RS is in several lists (one per sheet), run it once for each file.
#   Run it again when the RS changes: it prints the requirements that changed and the test cases they affect.
. "$(dirname "$0")/common.sh"
[ $# -eq 1 ] || [ $# -eq 3 ] || [ $# -eq 4 ] || die 'Usage: %s' 'tools/split_reqs.sh <rs.csv> [<ID column> <text column> [<column>=<value>]]'
[ -f "$1" ] || die '%s does not exist' "$1"
tmp=$(mktemp -d) || exit 1; trap 'rm -rf "$tmp"' EXIT
csv_table "$1" "$tmp/table"
[ $# -ge 3 ] || { for_model; csv_preview "$tmp/table"; exit 0; }
read -r head ki km < <(csv_header "$tmp/table" "$2" "$3") || { csv_preview "$tmp/table"; die "there is no row with the columns '%s' and '%s' among the first 30. The rows above show the columns" "$2" "$3"; }
only=0; value=''
if [ $# -eq 4 ]; then
  case "$4" in ?*=?*) value=${4#*=} ;; *) die 'Usage: %s' 'tools/split_reqs.sh <rs.csv> <ID column> <text column> "<column>=<value>"' ;; esac
  only=$(H="$head" C="${4%%=*}" awk -F'\t' "$AWK_TEXT"'NR == ENVIRON["H"] + 0 { for (i = 1; i <= NF; i++) if (tolower(flat($i)) == tolower(flat(ENVIRON["C"]))) { print i; exit } }' "$tmp/table")
  case "${4%%=*}" in *[!0-9]*) ;; *) only=${4%%=*} ;; esac
  [ -n "$only" ] || die "there is no column '%s'" "${4%%=*}"
fi
list=$(list_name "$1"); mkdir -p "$tmp/req" req log/archive
LIST="$list" H="$head" KI="$ki" KM="$km" TARGET="$tmp/req" OUT="$tmp" ONLY="$only" VALUE="$value" PATTERN="^($REQ_PATTERN)\$" START="^[[(]?($REQ_PATTERN)" awk -F'\t' "$AWK_TEXT"'
  BEGIN { h = ENVIRON["H"] + 0; ki = ENVIRON["KI"] + 0; km = ENVIRON["KM"] + 0; only = ENVIRON["ONLY"] + 0; value = "^(" tolower(ENVIRON["VALUE"]) ")$" }
  NR == h { for (i = 1; i <= NF; i++) name[i] = flat($i) }
  NR <= h { next }
  { id = $ki; m = $km; all = ""
    if (ki == km && match(id, ENVIRON["START"])) {      # "REQ-001: The timer shall ...", "[REQ-001] The timer shall ..."
      id = substr($ki, 1, RLENGTH); m = substr($ki, RLENGTH + 1); sub(/^[[(]/, "", id); sub(/^[])]/, "", m); sub(/^[ \036]*([:.-]|\342\200\223|\342\200\224)?[ \036]+/, "", m)
    } else if (ki == km) id = ""
    for (i = 1; i <= NF; i++) if ($i != "") all = all (all == "" ? "" : " | ") flat($i)
    if (all == "") next
    ok = (id ~ ENVIRON["PATTERN"] && id !~ /\// && m != "" && (!only || tolower(flat($only)) ~ value))
    printf "%s\t%d\t%s\t%s\n", ENVIRON["LIST"], NR, (ok ? id : "-"), (ok ? flat(m) : all) > (ENVIRON["OUT"] "/rows")
    if (!ok) { if (id != "" && !(only && tolower(flat($only)) !~ value)) printf "%d\t%s\t%s\n", NR, cut(flat(id), 60), cut(flat(m), 60) > (ENVIRON["OUT"] "/odd"); next }
    if (id in known) { if (known[id] != flat(m)) print id > (ENVIRON["OUT"] "/twice"); next }
    known[id] = flat(m); f = ENVIRON["TARGET"] "/" id ".txt"; x = m; gsub(/\036/, "\n", x); print x > f; close(f)
    f = ENVIRON["TARGET"] "/" id ".extra"
    for (i = 1; i <= NF; i++) if (i != ki && i != km && i != only && $i != "") print (name[i] == "" ? "column " i : name[i]) ": " flat($i) > f
    print "RS row: " NR > f; close(f) }' "$tmp/table"
touch "$tmp/rows" "$tmp/odd" "$tmp/twice"
while IFS= read -r r; do say 'ERROR: %s is in the list twice with different texts' "$r"; done < "$tmp/twice"
[ -s "$tmp/twice" ] && exit 1
read_n=$(awk -F'\t' '$3 != "-"' "$tmp/rows" | wc -l)
[ "$read_n" -gt 0 ] || { csv_preview "$tmp/table"; die "no requirement found: no cell of the column '%s' matches REQ_PATTERN in settings.sh (%s)" "$2" "$REQ_PATTERN"; }
say '%s requirements read, %s other rows (headings, definitions) kept in %s' "$read_n" "$(awk -F'\t' '$3 == "-"' "$tmp/rows" | wc -l)" 'req/rows.tsv'
head -10 "$tmp/odd" | while IFS=$'\t' read -r n id text; do say "not read as a requirement, row %s: ID='%s' text='%s'" "$n" "$id" "$text"; done
[ "$(wc -l < "$tmp/odd")" -le 10 ] || say '... and %s more rows like this' "$(( $(wc -l < "$tmp/odd") - 10 ))"

new=0; changed=''; removed=''
for f in "$tmp"/req/*.txt; do
  a=$(basename "$f")
  if [ ! -f "req/$a" ]; then new=$((new + 1))
  elif ! cmp -s "$f" "req/$a"; then changed="$changed ${a%.txt}"; fi
done
# The new list replaces the one it is a new version of. No longer in the RS: it was in the old one, and is in no list now
touch req/rows.tsv; csv_replaced req/rows.tsv "$tmp/rows" "$list" > "$tmp/old"
while IFS= read -r o; do [ "$o" = "$list" ] || say '%s replaces %s (most of the requirements are the same)' "$list" "$o"; done < "$tmp/old"
O="$tmp/old" KEEP="$tmp/keep" awk -F'\t' 'BEGIN { while ((getline x < ENVIRON["O"]) > 0) old[x] = 1; printf "" > ENVIRON["KEEP"] }
  $1 in old { if ($3 != "-") print $3; next } { print > ENVIRON["KEEP"] }' req/rows.tsv | sort -u > "$tmp/before"
[ -s req/rows.tsv ] || for f in req/*.txt; do [ -f "$f" ] && basename "$f" .txt; done > "$tmp/before"       # files from before req/rows.tsv was used
while IFS= read -r r; do
  [ -f "$tmp/req/$r.txt" ] || cut -f3 "$tmp/keep" | grep -q -x -F -- "$r" || removed="$removed $r"
done < "$tmp/before"
cat "$tmp/keep" "$tmp/rows" > req/rows.tsv
cp "$tmp"/req/* req/
say 'new: %s, changed: %s, no longer in the list: %s' "$new" "$(printf '%s' "$changed" | wc -w)" "$(printf '%s' "$removed" | wc -w)"
affected() { local y; for y in tc/*/*.yaml; do [ -f "$y" ] && req_ids "$y" | grep -q -x -F -- "$1" && printf ' %s' "$(tc_name "$y")"; done; }
work=0
for r in $changed $removed; do
  a=$(affected "$r"); [ -n "$a" ] && work=1; a=${a:- -}
  f='%s changed. Affected test cases:%s'
  case " $removed " in *" $r "*) f='%s is no longer in the list. Affected test cases:%s'; mv "req/$r.txt" "log/archive/$r.removed_$(date +%Y%m%d).txt"; rm -f "req/$r.extra" ;; esac
  say "$f" "$r" "$a"
  # shellcheck disable=SC2059
  { printf '%s ' "$(now)"; printf "$f\n" "$r" "$a"; } >> log/req_changes.txt
done
stale=''; for y in tc/*/*.yaml; do [ -f "$y" ] && [ -n "$(rs_quoted "$y" stale)" ] && stale="$stale $(tc_name "$y")"; done
if [ -n "$stale" ]; then work=1
  f='a definition row of the RS that is quoted in a test case has changed. Affected test cases:%s'; say "$f" "$stale"
  # shellcheck disable=SC2059
  { printf '%s ' "$(now)"; printf "$f\n" "$stale"; } >> log/req_changes.txt
fi
[ "$work" = 0 ] || say 'To rework the affected ones: %s' './reject.sh <tc> R10 "requirement changed"'
n=$(cat req/*.txt 2>/dev/null | turkish | wc -l)
[ "$n" = 0 ] || say 'NOTE: %s line(s) of the requirement texts are not in English. They are copied as they are into test cases and review packets.' "$n"
[ -z "$LIBRARY" ] || tools/library.sh compare
if vp_there; then tools/split_vp.sh --compare; else say 'Next: %s' 'tools/split_vp.sh <vp.csv>'; fi
exit 0
DV_END_OF_FILE
put 'tools/split_vp.sh' d54464154da529f752c4434df3d9e48587c4a24c677cb45ae7398a6fc64f4f14 <<'DV_END_OF_FILE'
#!/usr/bin/env bash
# split_vp.sh <vp.csv>                                             shows the first rows with the numbers of the columns
# split_vp.sh [--fill] <vp.csv> <test column> <requirement column>  reads the VP, compares it with the RS -> vp/gaps.csv
#   Test column: its name in the header, its number, or "=NAME" if the whole file is one test.
#   An empty test cell means "same test as above" (merged cells). --fill: an empty requirement cell also means "same as above".
#   One test cell can hold several tests (one per line, or test IDs with commas), one requirement cell several IDs.
#   "REQ-001, 002" and "REQ-001..005" are expanded only to IDs that are in the RS, and this is listed.
#   vp/<test>.txt gets the text of each test, word for word. If the VP is in several lists, run it once for each file.
# split_vp.sh --compare                                            compares what was read before with the RS again
. "$(dirname "$0")/common.sh"
fill=0; [ "${1:-}" = --fill ] && { fill=1; shift; }
[ $# -eq 1 ] || [ $# -eq 3 ] || die 'Usage: %s' 'tools/split_vp.sh [--fill] <vp.csv> [<test column> <requirement column>]'
tmp=$(mktemp -d) || exit 1; trap 'rm -rf "$tmp"' EXIT
if [ "$1" != --compare ]; then
  [ -f "$1" ] || die '%s does not exist' "$1"
  csv_table "$1" "$tmp/table"
  [ $# -eq 3 ] || { for_model; csv_preview "$tmp/table"; exit 0; }
fi
for f in req/*.txt; do [ -f "$f" ] && f=${f#req/} && printf '%s\n' "${f%.txt}"; done > "$tmp/ids"
[ -s "$tmp/ids" ] || die 'the RS comes first, the VP is compared with it: %s' 'tools/split_reqs.sh <rs.csv> <ID column> <text column>'
mkdir -p vp log; touch vp/rows.tsv vp/notes.tsv

if [ "$1" != --compare ]; then
  one=''; a=$2; case "$2" in =?*) one=${2#=}; a=$3 ;; esac
  read -r head kt kr < <(csv_header "$tmp/table" "$a" "$3") || { csv_preview "$tmp/table"; die "there is no row with the columns '%s' and '%s' among the first 30. The rows above show the columns" "$2" "$3"; }
  list=$(list_name "$1"); : > "$tmp/notes"
  LIST="$list" H="$head" KT="$kt" KR="$kr" ONE="$one" FILL="$fill" IDS="$tmp/ids" NOTES="$tmp/notes" PATTERN="^($REQ_PATTERN)" ANY="$REQ_PATTERN" awk -F'\t' "$AWK_TEXT"'
    # the same letters and numbers: REQ_DEMO_1 = REQ-DEMO-001
    function norm(x,   w, out) { x = toupper(x); while (match(x, /[0-9]+|[A-Z]+/)) { w = substr(x, RSTART, RLENGTH); x = substr(x, RSTART + RLENGTH)
        if (w ~ /^[0-9]/) { sub(/^0+/, "", w); w = "#" w } out = out w } return out }
    function front(id) { match(id, /[0-9]+$/); return RSTART ? substr(id, 1, RSTART - 1) : "" }
    function last_number(id) { return match(id, /[0-9]+$/) ? substr(id, RSTART) + 0 : -1 }
    function take(id) { if (!(id in got)) { got[id] = 1; found = found (found == "" ? "" : " ") id } }
    function note(kind, what, hint) { noted[NR] = 1; printf "%s\t%d\t%s\t%s\t%s\t%s\n", ENVIRON["LIST"], NR, test, kind, what, hint > ENVIRON["NOTES"] }
    function expand(a, b, what,   p, i, all) {      # IDs of the RS with the same front part and a number from a to b
      p = front(last); if (b < a || b - a > 1000) return 0
      for (i = a; i <= b; i++) if ((p, i) in number) { take(number[p, i]); all = all " " number[p, i] }
      if (all == "") return 0
      note("EXPANDED", what, substr(all, 2)); return 1
    }
    function read_ids(cell,   s, w, i, gap, range, dots, rest) {
      split("", got); found = ""; last = ""; range = dots = 0; gap = ""; s = cell; gsub(/\[|\]/, " ", s)
      while (s != "") {
        if (match(s, /^[ ,;:\/&+|()\036]+/)) { gap = gap substr(s, 1, RLENGTH); s = substr(s, RLENGTH + 1); continue }
        if (last != "" && match(s, /^(\.\.+|\342\200\246|\342\200\223|\342\200\224|-|~|to |TO |thru |through |until )/)) { range = 1; dots = (s ~ /^(\.|\342\200\246)/); s = substr(s, RLENGTH + 1); continue }
        if (match(s, ENVIRON["PATTERN"]) && RLENGTH > 0) {
          w = substr(s, 1, RLENGTH); s = substr(s, RLENGTH + 1)
          if (!(w in rs)) for (i = length(w) - 1; i > 0; i--) if (substr(w, i + 1, 1) ~ /[-_.]/ && substr(w, 1, i) in rs) { s = substr(w, i + 1) s; w = substr(w, 1, i); break }     # REQ-001-005
          if (w in rs) { if (!range || front(w) != front(last) || !expand(last_number(last), last_number(w), last " - " w)) take(w); last = w }
          else if (norm(w) in near) { take(near[norm(w)]); note("WRITTEN DIFFERENTLY", w, near[norm(w)]); last = near[norm(w)] }
          else { note("NOT IN RS", w, ""); last = w }
          range = dots = 0; gap = ""; continue
        }
        if (last != "" && (range || gap ~ /[,;\/&+\036]/) && s ~ /^[0-9]/) {      # REQ-001, 002 or REQ-001..005, but not "REQ-001, 10 clock cycles"
          rest = s; sub(/\036.*/, "", rest); if (match(rest, ENVIRON["ANY"])) rest = substr(rest, 1, RSTART - 1); gsub(/ (and|ve) /, " ", rest)
          match(s, /^[0-9]+/); w = substr(s, 1, RLENGTH); s = substr(s, RLENGTH + 1)
          if (rest !~ /^[-0-9 ,;\/&+.~]*$/ && !dots) { if (range || length(w) == length(last) - length(front(last))) note("NOT READ", last (range ? " - " : ", ") w, ""); last = "" }
          else if (!expand(range ? last_number(last) : w + 0, w + 0, last (range ? ".." : ", ") w)) note("NOT READ", last (range ? ".." : ", ") w, "")
          if (last != "" && (front(last), w + 0) in number) last = number[front(last), w + 0]
          range = dots = 0; gap = ""; continue
        }
        if (!match(s, /^[^ ,;:\/&+|()\036]+/)) RLENGTH = 1
        w = substr(s, 1, RLENGTH); s = substr(s, RLENGTH + 1); range = dots = 0
        if (w == "and" || w == "ve") { gap = gap ","; continue }
        if (w ~ /[0-9]/ && norm(w) in near) { take(near[norm(w)]); note("WRITTEN DIFFERENTLY", w, near[norm(w)]); last = near[norm(w)] } else last = ""
        gap = ""
      }
      if (found == "" && cell ~ /[A-Za-z0-9]/ && cell !~ /^([Nn]\/?[Aa]|[Nn]one|[Yy]ok|TB[DC])$/ && !(NR in noted)) note("NOT READ", cut(flat(cell), 80), "")
      return found
    }
    function read_tests(cell,   n, i, a, ok) {      # fills name_of[1..count]. Several tests: one per line, or test IDs separated by commas
      ok = 1; n = split(cell, a, /[ ]*\036[ \036]*/); for (i = 1; i <= n; i++) if (a[i] !~ /^[A-Za-z0-9_.-]+$/) ok = 0
      if (n < 2 || !ok) { ok = 1; n = split(cell, a, /[ ]*[,;][ \036]*/); for (i = 1; i <= n; i++) if (a[i] !~ /^[A-Za-z0-9_.-]+$/ || a[i] !~ /[0-9_]/) ok = 0 }
      if (n < 2 || !ok) { count = 1; name_of[1] = flat(cell); return }
      count = n; for (i = 1; i <= n; i++) name_of[i] = a[i]
    }
    BEGIN { while ((getline x < ENVIRON["IDS"]) > 0) { rs[x] = 1; near[norm(x)] = x; if (front(x) != "") number[front(x), last_number(x)] = x }
            h = ENVIRON["H"] + 0; kt = ENVIRON["KT"] + 0; kr = ENVIRON["KR"] + 0; one = ENVIRON["ONE"] }
    NR == h { for (i = 1; i <= NF; i++) name[i] = flat($i) }
    NR <= h { next }
    { text = ""; for (i = 1; i <= NF; i++) if ($i != "" && (one != "" || i != kt)) text = text (text == "" ? "" : "\035") (name[i] == "" ? "column " i : name[i]) ": " $i
      t = (one != "" ? one : $kt); if (t == "" && text == "") next
      if (t != "") { read_tests(t); test = name_of[1] }
      ids = read_ids($kr); if (ids == "" && ENVIRON["FILL"] == 1 && $kr == "") ids = before; before = ids
      if (test == "") { if (ids != "") note("NOT READ", "a requirement without a test: " ids, ""); next }
      for (i = 1; i <= count; i++) printf "%s\t%d\t%s\t%s\t%s\n", ENVIRON["LIST"], NR, name_of[i], (ids == "" ? "-" : ids), text }' "$tmp/table" > "$tmp/rows"
  awk -F'\t' '$4 != "-" { f = 1 } END { exit !f }' "$tmp/rows" || { csv_preview "$tmp/table"; die "no requirement of the RS was found in the column '%s'. Compare the IDs above with the names of the files below req/" "$3"; }
  csv_replaced vp/rows.tsv "$tmp/rows" "$list" > "$tmp/old"
  while IFS= read -r o; do [ "$o" = "$list" ] || say '%s replaces %s (most of the tests are the same)' "$list" "$o"; done < "$tmp/old"; printf '%s\n' "$list" >> "$tmp/old"
  for f in rows notes; do { O="$tmp/old" awk -F'\t' 'BEGIN { while ((getline x < ENVIRON["O"]) > 0) old[x] = 1 } !($1 in old)' "vp/$f.tsv"; cat "$tmp/$f"; } > "$tmp/all"; cat "$tmp/all" > "vp/$f.tsv"; done

  # One file per test. A row with nothing but a name in the test column is a heading, not a test
  rm -f vp/*.txt; : > vp/tests.tsv; : > vp/map.tsv
  SEVERAL="$(cut -f1 vp/rows.tsv | sort -u | wc -l)" awk -F'\t' "$AWK_TEXT"'
    !($3 in seen) { seen[$3] = 1; name[++n] = $3 }
    { if ($5 != "" || $4 != "-") full[$3] = 1
      k = split($4, a, " "); for (i = 1; i <= k; i++) if (a[i] != "-" && !(($3, a[i]) in has)) { has[$3, a[i]] = 1; reqs[$3] = reqs[$3] " " a[i]; print $3 "\t" a[i] > "vp/map.tsv" }
      x = $5; gsub(/\036/, "\n  ", x); gsub(/\035/, "\n", x); body[$3] = body[$3] "--- " rows("VP", $1, $2) "\n" x "\n" }
    END { for (i = 1; i <= n; i++) { t = name[i]; if (!(t in full)) continue
        f = t; gsub(/[^A-Za-z0-9_.-]+/, "_", f); f = substr(f, 1, 60); if (f !~ /[A-Za-z0-9]/) f = "test_" i; while (tolower(f) in used) f = f "_2"; used[tolower(f)] = 1
        print t "\t" f ".txt" > "vp/tests.tsv"
        f = "vp/" f ".txt"; printf "VP test: %s\nRequirements listed in the VP:%s\n%s", t, (reqs[t] == "" ? " none" : reqs[t]), body[t] > f; close(f) } }' vp/rows.tsv
fi
vp_there || die 'no VP was read yet: %s' 'tools/split_vp.sh <vp.csv>'

# ------------------------------------------------------- Comparison -------
for y in tc/*/*.yaml; do [ -f "$y" ] && for r in $(req_ids "$y"); do printf '%s\t%s\n' "$r" "$(tc_name "$y")"; done; done > "$tmp/tc"
while IFS= read -r r; do no_test "$r" && printf '%s\n' "$r"; done < "$tmp/ids" > "$tmp/no_test"
touch req/rows.tsv
IDS="$tmp/ids" TC="$tmp/tc" NO="$tmp/no_test" ANY="$REQ_PATTERN" SEVERAL="$(cut -f1 vp/rows.tsv | sort -u | wc -l)" awk -F'\t' "$AWK_TEXT"'
  function row(l, n) { return rows("VP", l, n) }
  function words(x, set,   n, a, i, c) { split("", set); n = split(tolower(x), a, /[^a-z0-9\200-\377]+/); for (i = 1; i <= n; i++) if (a[i] != "" && !(a[i] in set)) { set[a[i]] = 1; c++ } return c + 0 }
  function only(x, set,   n, w, i, s, seen) { n = split(tolower(x), w, /[^a-z0-9\200-\377]+/); for (i = 1; i <= n; i++) if (w[i] != "" && !(w[i] in set) && !(w[i] in seen)) { seen[w[i]] = 1; s = s " " w[i] } return s == "" ? " -" : cut(s, 120) }
  function around(w, n, at,   i, s) { for (i = (at > 3 ? at - 3 : 1); i <= n && i <= at + 3; i++) s = s (s == "" ? "" : " ") w[i]; return "\047" (at > 4 ? "... " : "") s (at + 3 < n ? " ..." : "") "\047" }
  function first_difference(x, y,   a, b, n, m, i) {      # the words around the first place where the two texts are not the same
    x = flat(x); y = flat(y); sub(/^[^A-Za-z0-9\200-\377]+/, "", x); sub(/^[^A-Za-z0-9\200-\377]+/, "", y); n = split(x, a, " "); m = split(y, b, " ")
    for (i = 1; i <= n && i <= m; i++) if (plain(a[i]) != plain(b[i])) break
    return "RS: " around(a, n, i) " / VP: " around(b, m, i)
  }
  function no_ids(x) { while (match(x, ENVIRON["ANY"])) x = substr(x, 1, RSTART - 1) " " substr(x, RSTART + RLENGTH); return x }
  function plain(x) { x = tolower(x); gsub(/[^a-z0-9\200-\377]+/, "", x); return x }
  function one_typo(a, b,   i, n, m) {      # one character changed, added or left out, or two neighbors swapped
    n = length(a); m = length(b); if (n > m) return one_typo(b, a)
    if (m - n > 1) return 0
    i = 1; while (i <= n && substr(a, i, 1) == substr(b, i, 1)) i++
    if (n < m) return substr(a, i) == substr(b, i + 1)
    return substr(a, i + 1) == substr(b, i + 1) || (substr(a, i, 1) == substr(b, i + 1, 1) && substr(a, i + 1, 1) == substr(b, i, 1) && substr(a, i + 2) == substr(b, i + 2))
  }
  function similar(x,   i, k, one) { for (i = 1; i <= n; i++) if (!(id[i] in in_vp) && one_typo(x, id[i])) { k++; one = id[i] } return k == 1 ? ", maybe " one " is meant (it is not in the VP)" : "" }
  function out(o, kind, req, test, where, detail, todo) { printf "%d\t%s\t%s\t%s\t%s\t%s\t%s\n", o, kind, req, test, where, detail, todo }
  BEGIN { while ((getline x < ENVIRON["IDS"]) > 0) { rs[x] = 1; id[++n] = x }
          while ((getline x < ENVIRON["NO"]) > 0) no_test[x] = 1
          while ((getline x < ENVIRON["TC"]) > 0) { split(x, f, "\t"); tc[f[1]] = tc[f[1]] " " f[2] } }
  FILENAME == "req/rows.tsv" { if ($3 != "-") text[$3] = $4; next }
  FILENAME == "vp/map.tsv"   { in_vp[$2] = 1; count[$1]++; next }
  FILENAME == "vp/notes.tsv" {
    # what was read earlier can fit the RS now, for example after a requirement was added to the RS
    if ($4 == "NOT IN RS" && $5 in rs) { out(4, "NOT READ", $5, $3, row($1, $2), "the ID is in the RS now", "read the VP again: tools/split_vp.sh"); next }
    if ($4 == "NOT IN RS" || $4 == "NOT READ") trouble[$3] = 1
    if ($4 == "NOT IN RS")           out(2, $4, $5, $3, row($1, $2), "this ID is not in the RS" similar($5), "correct the ID in the VP, or the requirement was removed from the RS")
    if ($4 == "NOT READ")            out(4, $4, "", $3, row($1, $2), $5, "write the IDs in full in the VP")
    if ($4 == "WRITTEN DIFFERENTLY") out(6, $4, $6, $3, row($1, $2), $5 " was read as " $6, "write the ID in the VP as in the RS")
    if ($4 == "EXPANDED")            out(7, $4, "", $3, row($1, $2), $5 " was read as " $6, "is this right?")
    next }
  FILENAME == "vp/tests.tsv" { if (!($1 in count) && !($1 in trouble)) out(5, "NO REQUIREMENT", "", $1, "", "no requirement is listed under this test", "add the requirement in the VP, or it is not a test"); next }
  FILENAME == "vp/rows.tsv" {      # a copy of the requirement text in the VP that is no longer the same as in the RS
    if ($4 == "-" || $4 ~ / / || !($4 in text)) next
    k = split($5, part, "\035"); t = no_ids(text[$4]); nr = words(t, R)
    for (i = 1; i <= k; i++) { v = part[i]; sub(/^[^:]*: /, "", v); v = no_ids(v); nv = words(v, V); if (nv < 5 || plain(v) == plain(t)) continue
      same = 0; for (w in V) if (w in R) same++
      if (same < 0.7 * nr || same < 0.7 * nv) continue                    # not a copy of the text
      a = only(t, V); b = only(v, R); if ((same < 0.9 * nr || same < 0.9 * nv) && a b !~ /[0-9]| not( |$)/) continue
      out(3, "TEXT DIFFERS", $4, $3, row($1, $2), first_difference(t, v), "the RS counts: correct the VP and look at the test") } }
  END { for (i = 1; i <= n; i++) if (!(id[i] in in_vp) && !(id[i] in no_test)) out(1, "NOT IN VP", id[i], "", "", cut(text[id[i]], 300), (id[i] in tc ? "test case:" tc[id[i]] : "draft a test case: tools/draft.sh " id[i])) }
' req/rows.tsv vp/map.tsv vp/notes.tsv vp/tests.tsv vp/rows.tsv > "$tmp/all" || die 'the comparison did not run to its end'
sort -s -t"$(printf '\t')" -k1,1n "$tmp/all" > "$tmp/gaps"
cut -f2- "$tmp/gaps" | csv_write vp/gaps.csv 'kind;req;vp_test;where;detail;what_to_do'

of() { awk -F'\t' -v k="$1" '$2 == k' "$tmp/gaps"; }
count() { of "$1" | wc -l; }
names() { of "$1" | awk -F'\t' -v c="$2" '!($c in s) { s[$c] = 1; if (++n <= 12) printf " %s", $c } END { if (n > 12) printf " ..." }'; }
say 'RS: %s requirements. VP: %s tests with %s of these requirements' "$(wc -l < "$tmp/ids")" "$(wc -l < vp/tests.tsv)" "$(cut -f2 vp/map.tsv | sort -u | wc -l)"
[ ! -s "$tmp/no_test" ]             || say 'Not verified by a test (NO_TEST in settings.sh), not looked for in the VP: %s' "$(wc -l < "$tmp/no_test")"
[ "$(count 'NOT IN VP')" = 0 ]      || say 'In the RS but not in the VP: %s:%s' "$(count 'NOT IN VP')" "$(names 'NOT IN VP' 3)"
[ "$(count 'NOT IN RS')" = 0 ]      || say 'In the VP but not in the RS: %s:%s' "$(count 'NOT IN RS')" "$(names 'NOT IN RS' 3)"
[ "$(count 'TEXT DIFFERS')" = 0 ]   || say 'The requirement text in the VP is not the same as in the RS: %s:%s' "$(count 'TEXT DIFFERS')" "$(names 'TEXT DIFFERS' 3)"
[ "$(count 'NOT READ')" = 0 ]       || say 'Cells of the VP that could not be read completely: %s:%s' "$(count 'NOT READ')" "$(names 'NOT READ' 5)"
[ "$(count 'NO REQUIREMENT')" = 0 ] || say 'Tests in the VP without a requirement: %s' "$(count 'NO REQUIREMENT')"
n=$(( $(count 'WRITTEN DIFFERENTLY') + $(count EXPANDED) )); [ "$n" = 0 ] || say 'IDs that were completed or corrected while reading, look at them once: %s' "$n"
say 'All of them with their row: %s' 'vp/gaps.csv'
exit 0
DV_END_OF_FILE
put 'tools/technique.sh' 8730890c8f18935679171fae1227691479ce1965c9eeb5e5bcf2b88c15b8a041 <<'DV_END_OF_FILE'
#!/usr/bin/env bash
# technique.sh                    the techniques the AI knows, how often each was used, and those that wait for your approval
# technique.sh show <name>        one of them
# technique.sh approve [<name>]   checks and shows what the AI has written down (code_drafts/techniques/) and stores it after your yes
# technique.sh edit <name>        puts a technique back into code_drafts/techniques/, to change it by hand or with /learn. Then approve it again
# technique.sh forget <name> "<reason in English>"   the AI does not use it any more
#
# A technique is a way of doing things that comes back: how the last data of a packet is found, how a test waits for it... A model remembers
# nothing between two sessions, so this is its memory: it writes a technique down (/learn, or by itself when it meets one), a person approves
# it, and from then on its situation ("use when") is in the list of skills that every session sees: .opencode/skills/technique-<name>/. The
# model opens it when a task is like that. Accepted and rejected tests that used it are added to it as experience.
# Stored in LIBRARY/techniques/ for all projects, or in techniques/ of the project if LIBRARY is empty in settings.sh.
# Used by the scripts and commands: sync, list, where <name...>, when <name>, request <tc>, stamp <tc>, of <test> [full], remarks <test>,
# used <tc> <accepted|rejected> [<code> <text>]
. "$(dirname "$0")/common.sh"
cmd=${1:-}; [ $# -gt 0 ] && shift
M=$TECHNIQUES; X="$M/experience.tsv"; D=code_drafts/techniques; S=.opencode/skills
tmp=$(mktemp -d) || exit 1; trap 'rm -rf "${tmp:?}"' EXIT

plain_name() { local a=${1##*/}; a=${a%.md}; printf '%s' "${a#technique-}"; }
known() { [ -n "$1" ] && [ -f "$M/$1.md" ]; }
good_name() { [ "${#1}" -le 40 ] && [[ $1 =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]]; }
names() { local f n; for f in "$M"/*.md; do n=$(plain_name "$f"); [ -f "$f" ] && good_name "$n" && echo "$n"; done; }
there_is() { known "$1" || die "there is no technique '%s'. The names: %s" "$1" "$(names | tr '\n' ' ')"; }
head_of() {  # <file> <key>: value of a line above the first section. It can go on in the next lines
  K="$2" awk '{ sub(/\r$/, ""); gsub(/\*\*/, "") } /^<!--/ { skip = 1 } skip { if (/-->/) skip = 0; next } /^## / { exit } /^(# |---)/ { k = ""; next } { sub(/^- +/, "") }
    match($0, /^[A-Za-z][A-Za-z ]*:/) { k = tolower(substr($0, 1, RLENGTH - 1)); v = substr($0, RLENGTH + 1); if (k == ENVIRON["K"]) s = v; next }
    k == ENVIRON["K"] && /[^ \t]/ { s = s " " $0 }
    END { gsub(/[ \t]+/, " ", s); sub(/^ /, "", s); sub(/ $/, "", s); if (s ~ /^".*"$/) s = substr(s, 2, length(s) - 2); print s }' "$1"
}
body_of() { awk '{ sub(/\r$/, "") } /^## / { on = ($0 !~ /^## (Experience|Removed)/) } on' "$1"; }
code_of() {  # <file> <place or "*">: the code of a section
  P="$2" awk '{ sub(/\r$/, "") } /^## / { on = (/^## Code:/ && (ENVIRON["P"] == "*" || index(tolower($0), "code: " ENVIRON["P"]) > 0)); next } /^[ \t]*```/ { inside = !inside; next } on && inside' "$1"
}
calls_of() {  # <file> <place>: names of what the code calls
  code_of "$1" "$2" | sed 's|//.*||' | grep -oE '[A-Za-z_$`<][A-Za-z0-9_<>]*[[:space:]]*\(' | tr -d ' \t(' | grep -v -x -E 'if|for|while|repeat|case|wait|foreach|forever|\$.*|`.*|data_t|addr_t|int' | sort -u
}
own_calls() { calls_of "$1" test | grep -v -x -E 'bus_(write|read)|check_.*|wait_cycles|do_reset|set_input|get_output'; }      # those that make the technique
as_pattern() { sed 's/<[^>]*>/[A-Za-z0-9_]+/g'; }      # clear_<if>_end -> clear_[A-Za-z0-9_]+_end
experience() {  # <name>: what happened to the tests that used it
  N="$1" awk -F'\t' '$2 != ENVIRON["N"] { next } $5 == "accepted" { if (!(($3, $4) in a)) { a[$3, $4] = 1; n++ } next } { r[++m] = "- " $4 " (" $3 "): " $6 ": " $7 }
    END { if (!n && !m) exit; print "\n## Experience"; if (n) print "Used in " n " accepted test(s)."
      if (m) { print "Tests that used it and were rejected. Do not repeat these mistakes:"; for (i = m; i > 0 && i > m - 5; i--) print r[i] } }' "$X" 2>/dev/null
}
description() { local w; w=$(head_of "$1" words); w=${w%.}; printf 'Use when %s.%s' "$(head_of "$1" 'use when' | sed 's/\.$//')" "${w:+ Words: $w.}"; }
skill() {  # <name>: the file that OpenCode shows to the model
  local f="$M/$1.md"
  printf -- '---\nname: technique-%s\ndescription: "%s"\n---\n' "$1" "$(description "$f" | sed 's/\\/\\\\/g; s/"/\\"/g')"
  printf '# Technique %s\n\nA way this team does things, approved by %s on %s. ' "$1" "$(head_of "$f" 'approved by')" "$(head_of "$f" 'approved on')"
  # shellcheck disable=SC2016
  printf 'It shows the way, it is no source of values or of expected results: they come from the requirement and the test case. Replace every name in `<...>` by the one of this project, and look whether it exists. Read the traps. If a test uses it, write `// Technique : %s` below its `// Req` line.\n\n' "$1"
  body_of "$f"; experience "$1"
}
sync() {  # the skills of this project are a copy of what is stored. If that cannot be reached, the copy stays
  local n f d
  if [ -n "$LIBRARY" ] && [ -d techniques ]; then      # from the time before there was a library, or when it could not be reached
    if ls techniques/*.md > /dev/null 2>&1 && mkdir -p "$M"; then
      for f in techniques/*.md; do
        if [ ! -e "$M/${f##*/}" ]; then mv "$f" "$M/"
        elif cmp -s "$f" "$M/${f##*/}"; then rm -f "${f:?}"
        else say 'Note: the library has another technique with this name, not taken over: %s' "$f"; fi
      done
    fi
    if [ -d "$M" ] && [ -f techniques/experience.tsv ]; then cat techniques/experience.tsv >> "$X" && rm -f techniques/experience.tsv; fi
    if [ -d "$M" ] && ls techniques/removed/*.md > /dev/null 2>&1; then mkdir -p "$M/removed"; mv techniques/removed/*.md "$M/removed/"; fi
    rmdir techniques/removed techniques 2>/dev/null
  fi
  [ -d "$M" ] || return 0
  for n in $(names); do
    d="$S/technique-$n"; skill "$n" > "$tmp/skill"; cmp -s "$tmp/skill" "$d/SKILL.md" 2>/dev/null || { mkdir -p "$d"; cat "$tmp/skill" > "$d/SKILL.md"; }
  done
  for d in "$S"/technique-*/; do
    [ -d "$d" ] || continue; n=${d%/}; n=${n##*/technique-}
    known "$n" || { rm -f "$S/technique-${n:?}/SKILL.md"; rmdir "$S/technique-${n:?}" 2>/dev/null; }
  done
}
when_of() { local f; f=$(technique_file "$1") && { head_of "$f" 'use when' | grep . || head_of "$f" description | sed 's/^Use when //'; }; }
list() { local d n; for d in "$S"/technique-*/SKILL.md; do [ -f "$d" ] || continue; n=${d%/SKILL.md}; n=${n##*/technique-}; printf -- '- %s: %s\n' "$n" "$(when_of "$n")"; done; }
of_test() { sed -n 's|^[[:space:]]*// *Technique *: *||p' "$1" 2>/dev/null | head -1 | technique_names; }      # <test>: the techniques its header names

KEYWORDS=' begin end if else for foreach forever while repeat do case casez endcase default break continue return function endfunction task endtask class endclass extends virtual protected local static automatic const extern pure new null this super input output inout ref int integer bit byte logic reg wire time realtime real string void event unsigned signed shortint longint posedge negedge or and not wait fork join join_any join_none disable assert property sequence assign initial always always_ff always_comb interface endinterface module endmodule modport clocking endclocking typedef enum struct packed parameter localparam import package inside rand randc constraint unique priority iff mailbox semaphore process size push_back push_front pop_front pop_back delete insert exists num first last next get put try_get peek write read name triggered await self kill raise_objection drop_objection get_full_name get_name get_type_name type_id create build_phase connect_phase run_phase check_phase report_phase phase parent us ns ms ps '
invented() {  # <file>: names in its code that are neither in the files it names as source, nor generalized, nor marked as new
  local w f
  code_of "$1" '*' | grep -oE '// *source: *[^ :]+' | sed 's/.*source: *//' | sort -u > "$tmp/sources"; [ -s "$tmp/sources" ] || return 0
  while IFS= read -r f; do [ ! -f "$f" ] || cat "$f"; done < "$tmp/sources" | grep -oE '[A-Za-z_][A-Za-z0-9_]*' > "$tmp/there"
  [ -s "$tmp/there" ] || return 0
  cat prompt/tasks.svh prompt/constants.svh 2>/dev/null | grep -oE '[A-Za-z_][A-Za-z0-9_]*' >> "$tmp/there"
  code_of "$1" '*' | grep -v '// *NEW' | sed -e 's|//.*||' -e 's/"[^"]*"//g' -e 's/[A-Za-z0-9_]*<[^>]*>[A-Za-z0-9_]*/ /g' -e "s/'[hdbo][0-9A-Fa-f_xz]*/ /g" | grep -oE '[A-Za-z_][A-Za-z0-9_]*' | sort -u |
    while IFS= read -r w; do
      case "$KEYWORDS" in *" $w "*) continue ;; esac; case "$w" in uvm_*|UVM_*|?) continue ;; esac
      grep -q -x -F -- "$w" "$tmp/there" || printf '%s ' "$w"
    done
}
like() {  # <file>: the stored technique that has the most in common with it, if it is a lot
  local n; for n in $(names); do [ "$n" = "$(plain_name "$1")" ] || printf '%s\t%s %s\n' "$n" "$(head_of "$M/$n.md" 'use when')" "$(head_of "$M/$n.md" words)"; done |
  Q="$(head_of "$1" 'use when') $(head_of "$1" words)" awk -F'\t' '
    function words(s, W,   n, a, i, k) { split("", W); n = split(tolower(s), a, /[^a-z0-9]+/); k = 0
      for (i = 1; i <= n; i++) if ((length(a[i]) > 3 || a[i] ~ /^(spi|i2c|can|irq|axi|apb)$/) && !(a[i] in W)) { W[a[i]] = 1; k++ } return k }
    BEGIN { nq = words(ENVIRON["Q"], q) } { n = words($2, w); c = 0; for (x in w) if (x in q) c++; j = c / (n + nq - c + 0.001); if (j > best) { best = j; b = $1 } } END { if (best >= 0.4) print b }'
}
errors=0; missing=''
E() { errors=$((errors + 1)); printf '  '; say "$@"; }
W() { printf '  '; say "$@"; }
check() {  # <file>
  local f=$1 n hit x t; n=$(plain_name "$f"); errors=0; missing=''
  good_name "$n" || E 'ERROR: the name has only small letters, digits and "-", at most 40: %s' "$n"
  x=$(head_of "$f" name); [ -z "$x" ] || [ "$(plain_name "$x")" = "$n" ] || E "ERROR: 'name: %s' is not the name of the file" "$x"
  x=$(head_of "$f" 'use when'); [ "$(printf '%s' "$x" | wc -w)" -ge 5 ] || E "ERROR: 'use when' has to describe the situation in one sentence"
  [ -n "$(head_of "$f" words)" ] || E "ERROR: 'words' is empty: other words for the same situation, with commas"
  x=$(description "$f"); if [ "${#x}" -gt 1000 ]; then E "ERROR: 'use when' and 'words' together are longer than 1000 characters"
    elif [ "${#x}" -gt 500 ]; then W "WARNING: 'use when' and 'words' have %s characters together. The AI reads them in every session: one sentence and a few words are enough" "${#x}"; fi
  for x in '## How it works' '## Traps'; do grep -q -i "^$x" "$f" || E "ERROR: the section '%s' is missing" "$x"; done
  grep -q '^## Code:' "$f" || W 'WARNING: there is no code. A technique without an example is hard to follow'
  hit=$(as_utf8 "$f" | turkish_lines 3); [ -z "$hit" ] || E 'ERROR: write it in English, line %s' "$(printf '%s' "$hit" | head -1)"
  ! code_of "$f" '*' | LC_ALL=C grep -q '[^ -~	]' || E 'ERROR: the code has a character that is not ASCII'
  x=$({ head_of "$f" 'use when'; body_of "$f"; } | grep -oE "$REQ_PATTERN" | sort -u | head -3 | tr '\n' ' '); [ -z "$x" ] || W 'WARNING: Req IDs of one project do not belong into a technique: %s' "$x"
  code_of "$f" test > "$tmp/test"
  if [ -s "$tmp/test" ]; then
    sed 's/<[^>]*>/X/g' "$tmp/test" > "$tmp/part.svh"
    ./check.sh "$tmp/part.svh" > "$tmp/forbidden" || E 'ERROR: this is forbidden in a generated test, put it into a task of the base test: %s' "$(head -1 "$tmp/forbidden" | sed 's/^[^:]*:[0-9]*: //')"
    x=$(sed 's|//.*||' "$tmp/test" | grep -m1 -E '(^|[^A-Za-z0-9_])(vif|wait[[:space:]]*\(|@[[:space:]]*[A-Za-z(]|#[[:space:]]*[0-9(])' | sed 's/^ *//')
    [ -z "$x" ] || E 'ERROR: a test only calls tasks. Put this into a task of the base test, with an upper limit for the wait: %s' "$x"
    for x in $(calls_of "$f" test); do task_names | grep -q -x -E -- "$(printf '%s' "$x" | as_pattern)" || missing="${missing:+$missing }$x"; done
  fi
  code_of "$f" '*' | grep -oE '// *source: *[^ :]+' | sed 's/.*source: *//' | sort -u > "$tmp/named"
  [ -s "$tmp/named" ] || W 'WARNING: no source is named (// source: file:line). Was this seen in a file, or only described?'
  x=$(while IFS= read -r t; do [ -f "$t" ] || printf '%s ' "$t"; done < "$tmp/named"); [ -z "$x" ] || W 'WARNING: this source does not exist here: %s' "$x"
  x=$(invented "$f"); [ -z "$x" ] || W 'WARNING: names in the code that are not in the files named as source. New, or made up? %s' "$x"
  x=$(like "$f"); [ -z "$x" ] || W 'WARNING: this is close to a technique that is there already: %s. If it is the same, change that one: %s' "$x" "tools/technique.sh edit $x"
  [ "$(wc -c < "$f")" -le 16000 ] || W 'WARNING: %s characters. Keep it short, the model reads all of it' "$(wc -c < "$f")"
}

case "$cmd" in
'')
  sync; n=0
  for t in $(names); do
    n=$((n + 1)); r=$(N="$t" awk -F'\t' '$2 == ENVIRON["N"] { if ($5 == "accepted") a[$3, $4] = 1; else r++ } END { for (x in a) n++; print n + 0, r + 0 }' "$X" 2>/dev/null); r=${r:-0 0}
    say '%s: used in %s accepted test(s), %s rejected' "$t" "${r% *}" "${r#* }"; printf '    %s\n' "$(head_of "$M/$t.md" 'use when')"
  done
  if [ -n "$LIBRARY" ] && [ ! -d "$LIBRARY" ] && ls "$S"/technique-*/SKILL.md > /dev/null 2>&1; then say 'Note: the library cannot be reached: %s. The AI works with the copies in .opencode/skills' "$LIBRARY"; exit 0; fi
  [ "$n" -gt 0 ] || say 'The AI knows no technique yet. In OpenCode: %s' '/learn <how you do it, in your own words> <files where it is used>'
  for f in "$D"/*.md; do [ -f "$f" ] && say 'Waits for your approval: %s' "tools/technique.sh approve $(plain_name "$f")"; done
  exit 0 ;;

show) t=$(plain_name "${1:-}"); there_is "$t"; for_model; cat "$M/$t.md"; experience "$t"; exit 0 ;;

approve)
  by_person; if [ $# -gt 0 ]; then set -- "$D/$(plain_name "$1").md"; else set -- "$D"/*.md; fi
  [ -f "$1" ] || die 'there is nothing to approve: %s does not exist. The AI writes it with %s' "$1" '/learn'
  bad=0
  for f in "$@"; do
    t=$(plain_name "$f"); body_of "$f" > "$tmp/body"
    echo "===== $t"; say 'Use when: %s' "$(head_of "$f" 'use when')"; say 'Words: %s' "$(head_of "$f" words)"; printf '\n'; cat "$tmp/body"; printf '\n'
    if known "$t"; then
      say 'It replaces the one that is there. The difference:'
      { head_of "$M/$t.md" 'use when'; head_of "$M/$t.md" words; body_of "$M/$t.md"; } > "$tmp/old"
      { head_of "$f" 'use when'; head_of "$f" words; cat "$tmp/body"; } | diff "$tmp/old" - | grep '^[<>]' | cut -c1-200; printf '\n'
    fi
    check "$f"; if [ "$errors" != 0 ]; then echo; say 'Not stored, correct these first: %s' "$f"; bad=1; continue; fi
    printf '\n'; say 'Does your team do it this way? The AI will use it from now on. [y/n]'; read -r answer
    case " $(local_text 'y yes') " in *" $(printf '%s' "${answer:-none}" | tr 'A-Z' 'a-z') "*) ;; *) echo; say 'Not stored. To correct it: %s' "$f"; continue ;; esac
    mkdir -p "$M" || die '%s cannot be written' "$M"
    if known "$t"; then mkdir -p "$M/removed"; cp "$M/$t.md" "$M/removed/$t.$(date +%Y%m%d_%H%M%S).md"; fi      # the version before this one
    { printf 'name: %s\nuse when: %s\nwords: %s\napproved by: %s\napproved on: %s\nproject: %s\n\n' "$t" "$(head_of "$f" 'use when')" "$(head_of "$f" words)" "$(person)" "$(date +%F)" "$(project_name)"; cat "$tmp/body"; } > "$tmp/new"
    cat "$tmp/new" > "$M/$t.md" || die '%s cannot be written' "$M"
    rm -f "${f:?}"; sync; say 'Stored: %s. Every OpenCode session that is started from now on knows it' "$M/$t.md"
    [ -z "$missing" ] || say 'A test needs tasks for it that are not in prompt/tasks.svh yet: %s. In OpenCode: %s' "$missing" "/use-technique $t <interface>"
  done
  exit "$bad" ;;

edit)
  t=$(plain_name "${1:-}"); there_is "$t"; [ ! -e "$D/$t.md" ] || die '%s is there already' "$D/$t.md"
  mkdir -p "$D"; grep -v -E '^(approved by|approved on|project):' "$M/$t.md" > "$D/$t.md"
  say 'Change it, then: %s' "tools/technique.sh approve $t"; printf '%s\n' "$D/$t.md"; exit 0 ;;

forget)
  by_person; t=$(plain_name "${1:-}"); there_is "$t"; [ -n "${2:-}" ] || die 'Usage: %s' 'tools/technique.sh forget <name> "<reason in English>"'; need_english "$2"
  gone="$M/removed/$t.$(date +%Y%m%d_%H%M%S).md"; mkdir -p "$M/removed"; mv "$M/$t.md" "$gone" || die '%s cannot be written' "$M"
  printf '\n## Removed\n%s, %s: %s\n' "$(now)" "$(person)" "$2" >> "$gone"; sync; say 'The AI does not use %s any more. It was kept: %s' "$t" "$gone"; exit 0 ;;

sync) sync; exit 0 ;;
when) when_of "$1"; exit 0 ;;
list) sync > /dev/null; list | grep . || echo '(none yet)'; exit 0 ;;      # for the request to a model that chooses one
of)  # <test> [full]
  for t in $(of_test "$1"); do
    if [ -z "${2:-}" ]; then echo "$t"
    elif known "$t"; then echo "$t (approved by $(head_of "$M/$t.md" 'approved by') on $(head_of "$M/$t.md" 'approved on'))"
    else echo "$t ($(technique_file "$t" > /dev/null || echo 'not ')approved)"; fi
  done
  exit 0 ;;

where)  # <name...>, for the model: where signals, tasks and classes occur in the testbench and the tests. Never in the RTL
  for_model; dirs=''
  for d in $TB_DIRS tests $OLD_TESTS; do [ -d "$d" ] && ! holds_rtl "$d" && dirs="$dirs $d"; done
  [ -n "$dirs" ] || { echo 'There is no folder to search in: TB_DIRS and OLD_TESTS in settings.sh'; exit 0; }
  for w in "$@"; do
    w=$(printf '%s' "$w" | tr -cd 'A-Za-z0-9_'); [ "${#w}" -ge 3 ] || continue
    # shellcheck disable=SC2086
    grep -rniI --include='*.sv' --include='*.svh' --include='*.svi' --include='*.v' --exclude-dir=rejected --exclude-dir=.svn -F -e "$w" $dirs 2>/dev/null | tr -d '\r' | sort -t: -k1,1 -k2,2n -u > "$tmp/hits"
    if [ ! -s "$tmp/hits" ]; then echo "== $w: not found in$dirs"; continue; fi
    n=$(wc -l < "$tmp/hits"); echo "== $w: $n line(s) in $(cut -d: -f1 "$tmp/hits" | sort -u | wc -l) file(s)"
    # The lines that set it, wait for it or define it say the most, comments the least
    awk -F: '{ s = $0; sub(/^[^:]*:[^:]*:[ \t]*/, "", s); l = tolower(s)
        k = (l ~ /^\/\// ? 3 : (l ~ /[^=!<>]=[^=]|<=|wait|@|->/ || l ~ /(^|[^a-z0-9_])(class|task|function|logic|event|bit)[^a-z0-9_]/) ? 1 : 2); print k "\t" $1 ":" $2 ": " substr(s, 1, 160) }' "$tmp/hits" | sort -s -k1,1n | cut -f2- | head -20
    [ "$n" -le 20 ] || echo "(+$((n - 20)) more, in: $(cut -d: -f1 "$tmp/hits" | sort | uniq -c | sort -rn | head -8 | awk '{ printf "%s%s (%s)", (NR > 1 ? ", " : ""), $2, $1 }'))"
  done
  exit 0 ;;

request)  # <tc>: part of the request to the model that writes the test
  d=$(tc_find "$1") || exit 0; chosen=0
  for t in $(tc_techniques "tc/$d/$1.yaml"); do
    f="$S/technique-$t/SKILL.md"; [ -f "$f" ] || continue; chosen=1
    echo; echo "TECHNIQUE of this test case: $t. Do the step it is for in this way. The rules of the uvm-test skill count first."; echo '---'
    awk 'n < 2 && /^---$/ { n++; next } n >= 2' "$f"; echo '---'
  done
  if [ "$chosen" = 0 ] && ls "$S"/technique-*/SKILL.md > /dev/null 2>&1; then
    echo; echo 'TECHNIQUES of this team, and when to use them. If one fits a step of this test case, load the skill technique-<name> before you write. If none fits, do not force one.'; list
  fi
  exit 0 ;;

stamp)  # <tc>: a technique the test case names stands in the header of the test, also if the model forgot it
  d=$(tc_find "$1") || exit 0; f="tests/generated/$1.svh"; [ -f "$f" ] || exit 0
  x=$({ tc_techniques "tc/$d/$1.yaml"; of_test "$f"; } | sort -u | while IFS= read -r t; do technique_file "$t" > /dev/null && echo "$t"; done | paste -sd, - | sed 's/,/, /g')
  L="${x:+// Technique : $x}" awk '{ sub(/\r$/, "") } /^[ \t]*\/\/ *Technique *:/ { next } { l[++n] = $0; if (n < 12 && /^\/\/ *(Req|VP test|Library) *:/) at = n }
    END { if (ENVIRON["L"] != "" && !at) print ENVIRON["L"]; for (i = 1; i <= n; i++) { print l[i]; if (i == at && ENVIRON["L"] != "") print ENVIRON["L"] } }' "$f" > "$tmp/t"
  cmp -s "$tmp/t" "$f" || cat "$tmp/t" > "$f"; exit 0 ;;

remarks)  # <test>: what the reviewer has to know about the techniques in its header. In English, for the review packet
  for t in $(of_test "$1"); do
    f=$(technique_file "$t") || { echo "The header names a technique that nobody has approved: $t"; continue; }
    x=$(own_calls "$f" | as_pattern | paste -sd'|' -)
    [ -z "$x" ] || strip_comments "$1" code | grep -q -E "(^|[^A-Za-z0-9_])($x)[[:space:]]*\(" || echo "The header names the technique $t, but the code does not call $(own_calls "$f" | paste -sd' ' - | sed 's/ / or /g')"
    N="$t" awk -F'\t' '$2 == ENVIRON["N"] && $5 == "rejected" { n++; last = $4 " (" $3 "), " $6 ": " $7 } END { if (n) print "Technique " ENVIRON["N"] ": " n " test(s) that used it were rejected before, the last one: " last }' "$X" 2>/dev/null
  done
  exit 0 ;;

used)  # <tc> <accepted|rejected> [<code> <text>]
  tc_find "$1" > /dev/null || exit 0
  case "$2:${3:-}:${4:-}" in rejected:R[1238]\ *|*:'requirement changed'*) exit 0 ;; esac      # the requirement, the test case or the checker was wrong, not the way
  for t in $(of_test "tests/generated/$1.svh"); do
    technique_file "$t" > /dev/null || continue
    [ -d "$M" ] || { mkdir -p techniques; X=techniques/experience.tsv; }      # the library cannot be reached: sync takes it over later
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$(now)" "$t" "$(project_name)" "$1" "$2" "${3:--}" "$(printf '%s' "${4:--}" | one_line)" >> "$X"
  done
  sync; exit 0 ;;

*) sed -n '2,7p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;;
esac
DV_END_OF_FILE
put 'tools/trace.sh' afa1ae43eeff7245af9121c7f3506883e3a868eda515efd7d32987e506376e17 <<'DV_END_OF_FILE'
#!/usr/bin/env bash
# trace.sh: matrix requirement -> VP -> test case -> test -> result -> logs (log/trace.csv, opens in Excel) and what is still open.
#           vp/update.csv: what has to be added to the VP because of the approved test cases.
. "$(dirname "$0")/common.sh"
HEADER='req;listed_in_the_vp_under;test_case;state;vp_test;test_file;last_run;result;checks;rtl;accepted_by;acceptance_date;independent_reviewer;review_record;logs_with_a_check_of_the_requirement'
UPDATE='vp_test;req;what;steps;expected_result;test_case;state'
rm -f log/trace.csv vp/update.csv; open=0; none=''; not_in_vp=0; by_other=0; total=0; finished=0
last_result() { csv_read log/results.csv 2>/dev/null | awk -F'\t' -v t="$1" '
  $2 == t { s[$4] = $5; k[$4] = $9; date = $1; rtl = $11 }
  END { for (i in s) { n++; if (s[i] == "PASS") p++; if (min == "" || k[i] + 0 < min) min = k[i] + 0 } if (n) printf "%s\t%d/%d passed\t%s\t%s", date, p, n, min, rtl; else printf "\t\t\t" }'; }
tools/req_log.sh > /dev/null 2>&1      # log/req_log.csv
logs_of() { csv_read log/req_log.csv 2>/dev/null | R="$1" T="$2" awk -F'\t' '$1 == ENVIRON["R"] && $3 == ENVIRON["T"] && $2 ~ /^log\// { if (!($2 in n)) log_[++m] = $2; n[$2] += $6 }
  END { for (i = 1; i <= m; i++) s = s (i > 1 ? ", " : "") log_[i] " (" n[log_[i]] " checks)"; print s }'; }      # <req> <tc>
last_field() { csv_read "$1" 2>/dev/null | awk -F'\t' -v t="$2" -v a="$3" '$2 == t { x = $a } END { printf "%s", x }'; }
for f in req/*.txt; do
  [ -f "$f" ] || die 'the folder req/ is empty. First run: %s' 'tools/split_reqs.sh'
  r=$(basename "$f" .txt); total=$((total + 1)); found=0; all_done=1; in_vp=''
  if vp_there; then in_vp=$(vp_of "$r" | paste -sd'|' - | sed 's/|/ | /g'); [ -n "$in_vp" ] || no_test "$r" || { in_vp='NOT IN THE VP'; not_in_vp=$((not_in_vp + 1)); }; fi
  for y in tc/*/*.yaml; do
    [ -f "$y" ] || continue
    req_ids "$y" | grep -q -x -F -- "$r" || continue
    found=1; tc=$(tc_name "$y"); d=$(basename "$(dirname "$y")"); [ "$d" = 'done' ] || all_done=0
    s=$(last_result "$tc"); t=''; [ -f "tests/generated/$tc.svh" ] && t="tests/generated/$tc.svh"
    csv_add log/trace.csv "$HEADER" "$r" "$in_vp" "$tc" "$d" "$(yaml_get "$y" vp_test | one_line)" "$t" "$(printf '%s' "$s" | cut -f1)" "$(printf '%s' "$s" | cut -f2)" "$(printf '%s' "$s" | cut -f3)" \
      "$(printf '%s' "$s" | cut -f4)" "$(last_field log/accepted.csv "$tc" 4)" "$(last_field log/accepted.csv "$tc" 1)" "$(last_field log/independent_review.csv "$tc" 3)" "$(last_field log/independent_review.csv "$tc" 4)" "$(logs_of "$r" "$tc")"
  done
  if [ "$found" = 0 ] && no_test "$r"; then by_other=$((by_other + 1)); csv_add log/trace.csv "$HEADER" "$r" "$in_vp" 'NOT BY A TEST' '' '' '' '' '' '' '' '' '' '' '' ''
  elif [ "$found" = 0 ]; then none="$none $r"; csv_add log/trace.csv "$HEADER" "$r" "$in_vp" 'NO TEST CASE' '' '' '' '' '' '' '' '' '' '' '' ''
  elif [ "$all_done" = 1 ]; then finished=$((finished + 1)); fi
done
say 'Requirements: %s, with all test cases done: %s, without a test case: %s' "$total" "$finished" "$(printf '%s' "$none" | wc -w)"
[ -n "$none" ] && say 'Without a test case:%s' "$none"
[ "$by_other" = 0 ] || say 'Not verified by a test (NO_TEST in settings.sh): %s' "$by_other"
for y in tc/*/*.yaml; do
  [ -f "$y" ] || continue
  for r in $(req_ids "$y"); do [ -f "req/$r.txt" ] || { say 'Requirement that is not in the list: %s (%s)' "$r" "$(tc_name "$y")"; open=1; }; done
done
for t in tests/generated/*.svh; do
  [ -f "$t" ] || continue; tc=$(basename "$t" .svh); tc_find "$tc" > /dev/null 2>&1 || { say 'Test without a test case: %s' "$t"; open=1; }
done
lines() { yaml_get "$y" "$1" | sed 's/^[ ]*- *//' | tr '\t' ' ' | paste -sd "$(printf '\036')" -; }      # one cell with line breaks
if vp_there; then      # approved test cases that the VP does not have yet, sorted by the test of the VP
  for y in tc/*/*.yaml; do
    [ -f "$y" ] || continue; case "$y" in tc/draft/*) continue ;; esac
    s=$(vp_state "$y"); case "$s" in NEW) what='new test'; ids=$(req_ids "$y") ;; MISSING*) what='add the requirement to this test'; ids=${s#MISSING} ;; *) continue ;; esac
    t=$(yaml_get "$y" vp_test | one_line)
    for r in $ids; do
      printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "${t#NEW }" "$r" "$what" "$(lines stimulus)" "$(lines expected)" "$(tc_name "$y")" "$(basename "$(dirname "$y")")"
    done
  done | sort > log/.vp_update
  n=$(wc -l < log/.vp_update); csv_write vp/update.csv "$UPDATE" < log/.vp_update; rm -f log/.vp_update
  say 'Requirements that are not in the VP: %s. Rows to add to the VP: %s (%s)' "$not_in_vp" "$n" 'vp/update.csv'
fi
say 'Matrix: %s' 'log/trace.csv'; exit "$open"
DV_END_OF_FILE
put 'tools/triage.awk' 9f8bdf93ba47dddd9af1a6693c6a4214e41197157d159a56aff47754707687b2 <<'DV_END_OF_FILE'
# triage.awk: groups failing runs by their first error. Called by triage.sh, needs no labels in the messages: UVM prints the file and
# the full name of the component on every line, whatever the ID is (many testbenches use get_full_name() as ID).
#
# Same group = same file (without the line number, it moves when the code changes), same component (index of an array left out), same text
# without its values. Values are numbers, times and data; an address, a register or a channel is no value but a place, see below.
#
# Input, for each run: a line "\001<test> <run> <requirements> <log> <reason>" (tabs), then the lines of the log around the first error
# Environment: PATTERN (format of the requirement IDs), DECISIONS (earlier decisions, one row each), ME (name of this project)
# Output, one line per group, sorted: group, tests, number of runs, requirements, component, file, message of the example, test and log of
# the example, places in the message, earlier decision, normalized text without and with the places
function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
function base(p) { sub(/.*[\/\\]/, "", p); return p }
function component(c) {      # agent[0] and agent[2] are the same component, the number of a sequence says nothing
  gsub(/\[[0-9]+\]/, "[*]", c); if ((i = index(c, "@@"))) { x = substr(c, i); gsub(/[0-9]+/, "#", x); c = substr(c, 1, i - 1) x } return c }

# Takes a text apart into words, numbers and the rest. T: token, K: w word, n number, x number with unknown bits, r requirement, p rest
function tokens(s, T, K,   n, t, u) {
  n = 0; split("", T); split("", K)
  while (s != "") {
    if (PATTERN != "" && match(s, "^(" PATTERN ")") && RLENGTH > 0) { t = substr(s, 1, RLENGTH); s = substr(s, RLENGTH + 1); T[++n] = t; K[n] = "r"; if (!(t in REQ)) { REQ[t] = 1; reqs = reqs " " t } }
    else if (match(s, /^([0-9]*\047[sS]?[hHdDbBoO][ ]*[0-9A-Fa-fxXzZ_?]+|0[xX][0-9A-Fa-fxXzZ_?]+)/)) {
      t = substr(s, 1, RLENGTH); s = substr(s, RLENGTH + 1); u = t; sub(/^([0-9]*\047[sS]?[hHdDbBoO][ ]*|0[xX])/, "", u); T[++n] = tolower(u); K[n] = (u ~ /[xXzZ?]/ ? "x" : "n") }
    else if (match(s, /^[0-9][0-9_]*(\.[0-9]+)?([eE][-+]?[0-9]+)?/) || (s ~ /^[-+][0-9]/ && (n == 0 || (K[n] == "p" && index(" \t=:([,", T[n]))) && match(s, /^[-+][0-9][0-9_]*(\.[0-9]+)?([eE][-+]?[0-9]+)?/))) {      # "-12" after a space is a negative number
      t = substr(s, 1, RLENGTH); u = substr(s, RLENGTH + 1)
      if (match(u, /^ ?([munpf]s|s|[kKMG]?Hz|m?V|m?A|%)/) && substr(u, RLENGTH + 1, 1) !~ /[A-Za-z0-9_]/) s = substr(u, RLENGTH + 1)      # "999 ns" and "1.0 us"
      else if (match(s, /^[0-9A-Za-z_]+/) && RLENGTH > length(t)) { t = substr(s, 1, RLENGTH); s = substr(s, RLENGTH + 1); if (t !~ /^[0-9A-Fa-f_]+$/) { T[++n] = t; K[n] = "w"; continue } }
      else s = u
      T[++n] = tolower(t); K[n] = "n" }
    else if (match(s, /^[A-Za-z_$][A-Za-z0-9_$]*/)) { t = substr(s, 1, RLENGTH); s = substr(s, RLENGTH + 1); T[++n] = t; K[n] = "w" }
    else { T[++n] = substr(s, 1, 1); K[n] = "p"; s = substr(s, 2) }
  }
  return n
}
function separator(t) { return t ~ /^[ \t,;|_-]$/ }
function near(T, K, n, i, d,   j) { for (j = i + d; j >= 1 && j <= n && K[j] == "p" && separator(T[j]); j += d) continue; return (j < 1 || j > n ? 0 : (K[j] == "n" || index("[](){}=:", T[j]) || (d < 0 && tolower(T[j]) in VALUE))) }
function hex_words(T, K, n,   i, again) {      # "a5 ff be 3": data printed without 0x. Words like "be" and "a" only count as data next to a number or where a value is expected
  for (again = 1; again <= 2; again++) for (i = 1; i <= n; i++) if (K[i] == "w" && T[i] ~ /^[0-9A-Fa-f]+$/ && length(T[i]) <= 16)
    if (T[i] ~ /[0-9]/ || (length(T[i]) > 1 && !(tolower(T[i]) in WORD)) || near(T, K, n, i, -1) || near(T, K, n, i, 1)) K[i] = "n"
}
function norm(T, K, n, keep,   i, j, s, last, w) {      # keep: with the places (address, register, channel...)
  s = last = ""
  for (i = 1; i <= n; i++) {
    if (K[i] == "p" && T[i] ~ /[ \t]/) { if (s !~ / $/ && s != "") s = s " "; continue }
    if (K[i] == "w") {
      w = T[i]; last = tolower(w); sub(/_?[0-9]+$/, "", last)
      if (keep || !(last in PLACE)) { if (!(last in PLACE)) sub(/_[0-9]+$/, "_#", w) } else sub(/_?[0-9]+$/, "#", w)      # seq_17: a number that was given out
      s = s w; continue }
    if (K[i] == "r") { s = s "<req>"; last = ""; continue }
    if (K[i] == "x") { s = s "X"; last = ""; continue }
    if (K[i] == "n") {
      if (last in PLACE) { if (keep) { w = T[i]; sub(/^0+/, "", w); s = s (w == "" ? "0" : w); PLACES = PLACES (PLACES == "" ? "" : " ") last "=" T[i] } else s = s "#"; last = ""; continue }
      sub(/ $/, "", s); if (s !~ /#$/) s = s "#"; last = ""      # a list of numbers is one, its length can differ
      while (i < n && ((K[i + 1] == "p" && separator(T[i + 1])) || K[i + 1] == "n")) { for (j = i + 1; j <= n && K[j] == "p" && separator(T[j]); j++) continue; if (j <= n && K[j] == "n") i = j; else break }
      continue }
    s = s T[i]; if (T[i] !~ /[=:(\[ @]/) last = ""
  }
  return trim(s)
}
function error_line(s) { return s ~ /^UVM_(ERROR|FATAL)([^A-Za-z0-9_]|$)/ && s !~ /^UVM_(ERROR|FATAL)[ \t]*:[ \t]*[0-9]+[ \t]*$/ || s ~ /^\*\* (Error|Fatal)/ || s ~ /^(\[[0-9]+\] )?%Error/ }

function finish_run(   i, s, n, t, id, d, j, ctx, k, field, at) {
  if (!have) return
  file = comp = label = ""; time = -1; text = ""; reqs = ""; split("", REQ)
  for (i = 1; i <= nl && !error_line(L[i]); i++) if (match(L[i], /\[MISCMP\] Miscompare for [^:]+/)) { field = substr(L[i], RSTART + 24, RLENGTH - 24); at = L[i] }
  if (i > nl) { text = reason; file = "-" }
  else if (L[i] ~ /^UVM_/) {
    s = L[i]; sub(/^UVM_(ERROR|FATAL)(\(UVM_[A-Z]+\))?[ \t]*/, "", s)
    if (match(s, /^[^ \t]+\([0-9]+\)[ \t]+/)) { file = substr(s, 1, RLENGTH); s = substr(s, RLENGTH + 1); sub(/\([0-9]+\)[ \t]+$/, "", file); file = base(file) }
    if (match(s, /^@[ \t]*[0-9.]+[ \t]*[munpf]?s?[ \t]*:[ \t]*/)) {
      t = substr(s, 1, RLENGTH); s = substr(s, RLENGTH + 1); gsub(/[^0-9.]/, "", t); time = t + 0
      match(s, /^[^ \t]+/); comp = substr(s, 1, RLENGTH); s = trim(substr(s, RLENGTH + 1))
      if (substr(s, 1, 1) == "[") { d = 0; for (j = 1; j <= length(s); j++) { t = substr(s, j, 1); if (t == "[") d++; if (t == "]" && !--d) break } id = substr(s, 2, j - 2); s = trim(substr(s, j + 1)) }
    } else if (match(s, /uvm_test_top[A-Za-z0-9_.@]*(\[[0-9]+\][A-Za-z0-9_.@]*)*/)) comp = substr(s, RSTART, RLENGTH)      # another report server: at least the component is there
    text = s
    # The message can start on the next line, or its first line is only a title
    for (j = i + 1; j <= nl && j <= i + 4 && L[j] !~ /^(UVM_|\*\* |%Error|---)/ && split(text, k, /[ \t]+/) < 4; j++) text = trim(text " " trim(L[j]))
    if (field != "" && text !~ /[0-9]/) text = text " (" field ")"      # "compare failed" says less than the field that UVM named before it
    while (comp != "" && (j = index(text, comp))) text = trim(substr(text, 1, j - 1) substr(text, j + length(comp)))
    if (id != "" && id != comp && id !~ /[.]/) label = id
    sub(/^[:,. -]+/, "", text)
  } else {      # message of the simulator, also an assertion: "** Error: ..." and in the next line "Time: ... Scope: ... File: ... Line: ..."
    s = L[i]; if (match(s, /^\[[0-9]+\] /)) { time = substr(s, 2, RLENGTH - 3) + 0; s = substr(s, RLENGTH + 1) }
    sub(/^(\*\* (Error|Fatal)[^:]*|%Error[^:]*):[ \t]*/, "", s)
    if (match(s, /^[^ :()]+(\([0-9]+\)|:[0-9]+(:[0-9]+)?):[ \t]*/)) { file = substr(s, 1, RLENGTH); s = substr(s, RLENGTH + 1); sub(/[:(].*/, "", file); file = base(file) }
    if (match(s, /Assertion failed in [^ :]+:?[ \t]*/)) { t = substr(s, RSTART + 20, RLENGTH - 20); comp = trim(t); sub(/:$/, "", comp); s = trim(substr(s, 1, RSTART - 1) "Assertion failed " substr(s, RSTART + RLENGTH)) }
    text = s
    for (j = i + 1; j <= nl && j <= i + 2; j++) {
      if (match(L[j], /Scope: [^ ]+/)) comp = substr(L[j], RSTART + 7, RLENGTH - 7)
      if (match(L[j], /File: [^ ]+/)) file = base(substr(L[j], RSTART + 6, RLENGTH - 6))
      if (match(L[j], /Time: [0-9.]+/)) time = substr(L[j], RSTART + 6, RLENGTH - 6) + 0
      if (L[j] ~ /Scope:|File:|Time:/) break }
  }
  if (file == "") file = "-"
  if (comp == "") comp = "-"
  if (file == test ".svh" || file == test ".sv") file = "<test>"      # every generated test has its own file
  gsub(/"/, "\047", text)      # the lists are CSV files
  while (test != "" && (j = index(text, test))) text = substr(text, 1, j - 1) "<test>" substr(text, j + length(test))
  n = tokens(text, T, K); hex_words(T, K, n)
  R++; PLACES = ""; exact[R] = norm(T, K, n, 1); places[R] = PLACES; general[R] = norm(T, K, n, 0)
  where[R] = file "\t" component(comp) "\t" label; r_file[R] = file; r_comp[R] = component(comp); r_text[R] = text; r_time[R] = time; r_test[R] = test; r_run[R] = run; r_req[R] = trim(req reqs); r_log[R] = log_file
}
BEGIN {
  FS = "\t"; PATTERN = ENVIRON["PATTERN"]
  n = split("addr address adr offset reg register irq ch chan channel port lane slave master", a, " "); for (i = 1; i <= n; i++) PLACE[a[i]] = 1
  n = split("a be bad bed bee add ad dad fed fee feed dead deaf deed face faced fade faded added decade cafe cab", a, " "); for (i = 1; i <= n; i++) WORD[a[i]] = 1
  n = split("expected actual exp act got want received observed read wrote", a, " "); for (i = 1; i <= n; i++) VALUE[a[i]] = 1
  while ((getline l < ENVIRON["DECISIONS"]) > 0) if (split(l, a, "\t") >= 9) { D++; for (i = 1; i <= 10; i++) { sub(/^ /, "", a[i]); dec[D, i] = a[i] } }
}
/^\001/ { finish_run(); have = 1; nl = 0; test = substr($1, 2); run = $2; req = $3; log_file = $4; reason = $5; next }
{ sub(/\r$/, ""); sub(/^#[ \t]?/, ""); sub(/^[ \t]+/, ""); L[++nl] = $0 }
END {
  finish_run()
  # How many tests have the same text, and is the place a fixed one (a register) or one that changes from seed to seed (a random address)
  for (r = 1; r <= R; r++) { g = where[r] "\t" general[r]; e = g "\t" exact[r]
    if (!((g, r_test[r]) in st)) { st[g, r_test[r]] = 1; tests_of[g]++ } if (!((g, exact[r]) in se)) { se[g, exact[r]] = 1; texts_of[g]++ }
    if ((g, r_test[r]) in first && first[g, r_test[r]] != exact[r]) varies[g] = 1; first[g, r_test[r]] = exact[r] }
  for (r = 1; r <= R; r++) { g = where[r] "\t" general[r]; split_it = (!(g in varies) && (texts_of[g] <= 3 || tests_of[g] >= 2 * texts_of[g])); k = g "\t" (split_it ? exact[r] : "")
    if (!(k in no)) { no[k] = ++G; key[G] = k; one[G] = split_it; best[G] = r } g = no[k]; group[r] = g; runs[g]++
    if (r_time[r] >= 0 && (r_time[best[g]] < 0 || r_time[r] < r_time[best[g]])) best[g] = r      # the shortest way to the error
    if (!((g, r_test[r]) in s1)) { s1[g, r_test[r]] = 1; nt[g]++; list[g] = list[g] (list[g] == "" ? "" : " ") r_test[r] }
    n = split(r_req[r], a, " "); for (i = 1; i <= n; i++) if (!((g, a[i]) in s2)) { s2[g, a[i]] = 1; rq[g] = rq[g] (rq[g] == "" ? "" : " ") a[i] }
    if (!one[g] && places[r] != "" && !((g, places[r]) in s3) && ++np[g] <= 6) { s3[g, places[r]] = 1; pl[g] = pl[g] (pl[g] == "" ? "" : ", ") places[r] } }
  for (m = 1; m <= G; m++) { b = 0; for (g = 1; g <= G; g++) if (!(g in out) && (!b || nt[g] > nt[b] || (nt[g] == nt[b] && runs[g] > runs[b]))) b = g
    out[b] = 1; r = best[b]; found = 0; was = ""
    # Decisions: date, class, note, person, file, component, text without places, text with places, project, all places
    for (d = 1; d <= D; d++) if (dec[d, 5] == r_file[r] && dec[d, 7] == general[r]) {
      same = (dec[d, 9] == ENVIRON["ME"] && dec[d, 6] == r_comp[r]); q = (same ? (dec[d, 8] == exact[r] || dec[d, 10] == "all" ? 3 : 2) : 1)
      if (q >= found) { found = q; was = dec[d, 1] "\036" dec[d, 2] "\036" dec[d, 3] "\036" dec[d, 9] } }
    printf "G%d\t%s\t%d\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n", m, list[b], runs[b], (rq[b] == "" ? "-" : rq[b]), r_comp[r], r_file[r], (r_text[r] == "" ? "-" : r_text[r]), r_test[r] " " r_run[r], r_log[r], (pl[b] == "" ? "-" : pl[b]),
      (found ? found "\036" was : "-"), (general[r] == "" ? "-" : general[r]), (exact[r] == "" ? "-" : exact[r]), (one[b] ? "one" : "all") }
}
DV_END_OF_FILE
put 'tools/triage.sh' defc003c9a1229ada48816e816a649d660c60d35c7bfa3e8d5f5c4c83dfd608c <<'DV_END_OF_FILE'
#!/usr/bin/env bash
# triage.sh                      groups the failing tests (tc/fail, tc/not_compiled) by their first error -> log/groups.csv
# triage.sh <log or folder...>   the same for the logs of other simulations, for example of your existing regression
# triage.sh decide <G1 or test> <rtl|test|checker|requirement|infrastructure> "<note in English>"
#                                stores your decision in fail_decisions.csv. If the same error comes again, it is shown next to it
# Only UVM_ERROR, UVM_FATAL and errors of the simulator count, no info and no warning. The messages need no label, see triage.awk.
# No model is involved. A decision is only a note: a test that fails stays failed, the same message can have another cause.
# Used by the scripts: --about <tc> (what a model has to know about the group of a test)
. "$(dirname "$0")/common.sh"
LIST_OF_GROUPS=log/groups.csv; HEADER='group;tests;runs;requirements;component;file;message;example;log;places;earlier;text;text with places;scope'
DECISIONS=fail_decisions.csv; HEADER_D='date;class;note;person;file;component;text;text with places;project;scope;example'
CLASSES='rtl test checker requirement infrastructure'
ME=$(project_name)
tmp=$(mktemp -d) || exit 1; trap 'rm -rf "$tmp"' EXIT
mkdir -p log

around_error() {  # <log>: the lines around the first error. Nothing if there is none
  local n; n=$(grep -a -n -m3 -E '^#?[[:space:]]*(UVM_(ERROR|FATAL)[^A-Za-z0-9_]|\*\* (Error|Fatal)|(\[[0-9]+\] )?%Error)' "$1" | grep -a -v -m1 -E '^[0-9]+:#?[[:space:]]*UVM_(ERROR|FATAL)[[:space:]]*:[[:space:]]*[0-9]+[[:space:]]*$' | cut -d: -f1)
  [ -n "$n" ] && sed -n "$((n > 8 ? n - 8 : 1)),$((n + 8))p" "$1" | cut -c1-600
}
run_line() { printf '\001%s\t%s\t%s\t%s\t%s\n' "$1" "$2" "${3:--}" "$4" "$5"; }      # <test> <run> <requirements> <log> <reason if the log has no error>
our_runs() {  # the failing runs of this flow
  local y tc d req seed result reason
  for y in tc/fail/*.yaml; do
    [ -f "$y" ] || continue; tc=$(tc_name "$y"); d="log/$tc"; req=$(req_ids "$y" | tr '\n' ' ')
    while IFS=$'\t' read -r seed result _ _ _ _ reason; do
      [ "$result" != PASS ] || continue
      run_line "$tc" "seed $seed" "$req" "$d/seed_$seed.log" "$reason"; around_error "$d/seed_$seed.log" 2>/dev/null
    done < "$d/result.tsv" 2>/dev/null
  done
  for y in tc/not_compiled/*.yaml; do
    [ -f "$y" ] || continue; tc=$(tc_name "$y")
    run_line "$tc" compile "$(req_ids "$y" | tr '\n' ' ')" "log/$tc/compile.txt" 'does not compile'; around_error "log/$tc/compile.txt" 2>/dev/null
  done
}
other_runs() {  # <log or folder...>. Counts on file descriptor 3: a line for each log, "good" or "bad"
  local f test text
  for f in "$@"; do if [ -d "$f" ]; then find "$f" -type f \( -name '*.log' -o -name '*.txt' -o -name '*.out' -o -name 'transcript*' \) | sort; else printf '%s\n' "$f"; fi; done |
  while IFS= read -r f; do
    test=$(grep -a -m1 -o -E '\[RNTST\] Running test [A-Za-z0-9_]+' "$f" | sed 's/.* //'); text=$(around_error "$f")
    if [ -z "$text" ]; then      # no error line: a UVM run without a summary did not end
      if [ -z "$test" ] || tail -c 100000 "$f" | grep -a -q -e '--- UVM Report Summary ---'; then echo good >&3; continue; fi
    fi
    echo bad >&3; run_line "${test:-$(basename "$f")}" '' - "$f" 'no UVM summary: it crashed or timed out'; [ -z "$text" ] || printf '%s\n' "$text"
  done
}
group() {  # stdin: runs and their lines -> $tmp/groups
  local f; { csv_read "$DECISIONS"; for f in "${LIBRARY:-/none}"/decisions/*.csv; do [ "$(basename "$f" .csv)" = "$ME" ] || csv_read "$f"; done; } > "$tmp/decisions" 2>/dev/null
  PATTERN="$REQ_PATTERN" DECISIONS="$tmp/decisions" ME="$ME" awk -f tools/triage.awk > "$tmp/groups"
}
earlier() {  # <field "earlier" of triage.awk>: one line, with say
  local how date class note project; IFS=$'\036' read -r how date class note project <<< "$1"
  case "$how" in
    3) say '    earlier decision on this error, %s: %s, %s' "${date%% *}" "$class" "$note" ;;
    2) say '    earlier decision on the same message at another address, %s: %s, %s' "${date%% *}" "$class" "$note" ;;
    1) say '    earlier decision on the same message in another component or project (%s), %s: %s, %s' "$project" "${date%% *}" "$class" "$note" ;;
  esac
}
show() {  # the groups on the screen, and as a list
  local g tests runs comp file text example log places was n
  while IFS=$'\t' read -r g tests runs _ comp file text example log places was _; do
    n=$(printf '%s' "$tests" | wc -w); [ "$comp" != - ] || comp=''; [ "$file" != - ] || file=''; printf '\n'
    say '%s: %s test(s), %s run(s)%s' "$g" "$n" "$runs" "${comp:+ | $comp}${file:+ ($file)}"; printf '    %s\n' "${text:0:160}"
    [ "$places" = - ] || say '    different places in the message: %s' "$places"
    [ "$n" = 1 ] || say '    tests: %s' "$(printf '%s' "$tests" | cut -d' ' -f1-8)$([ "$n" -le 8 ] || echo " (+$((n - 8)))")"
    say '    look at this one: %s, %s' "${example% }" "$log"; [ "$was" = - ] || earlier "$was"
  done < "$tmp/groups"
  local line; while IFS= read -r line; do was=$(printf '%s' "$line" | cut -f11); [ "$was" = - ] || was=$(SCREEN_OUT=0; earlier "$was" | sed 's/^ *//')
    printf '%s\n' "$line" | W="$was" awk 'BEGIN { FS = OFS = "\t" } { $11 = ENVIRON["W"]; print }'; done < "$tmp/groups" | csv_write "$LIST_OF_GROUPS" "$HEADER"
}

case "${1:-}" in
decide)
  by_person; [ $# -eq 4 ] || die 'Usage: %s' "tools/triage.sh decide <G1 or test> <${CLASSES// /|}> \"<note in English>\""
  case " $CLASSES " in *" $3 "*) ;; *) die "unknown class '%s'. One of: %s" "$3" "$CLASSES" ;; esac
  [ -n "${4// /}" ] || die 'the evidence note cannot be empty'
  need_english "$4"; [ -s "$LIST_OF_GROUPS" ] || die '%s does not exist' "$LIST_OF_GROUPS"
  row=$(csv_read "$LIST_OF_GROUPS" | N="$(tc_name "$2")" awk -F'\t' '$1 == ENVIRON["N"] || index(" " $2 " ", " " ENVIRON["N"] " ") { print; exit }')
  [ -n "$row" ] || die "there is no group or test '%s' in %s" "$2" "$LIST_OF_GROUPS"
  cell() { printf '%s' "$row" | cut -f"$1" | sed 's/^ //'; }
  add() { csv_add "$1" "$HEADER_D" "$(now)" "$dec_class" "$dec_note" "$(person)" "$(cell 6)" "$(cell 5)" "$(cell 12)" "$(cell 13)" "$ME" "$(cell 14)" "$(cell 8)"; }
  dec_class=$3 dec_note=$4; add "$DECISIONS"
  [ -z "$LIBRARY" ] || { mkdir -p "$LIBRARY/decisions" && add "$LIBRARY/decisions/$ME.csv"; }
  say 'Stored for %s (%s test(s)): %s, %s' "$(cell 1)" "$(cell 2 | wc -w)" "$3" "$4"
  exit 0 ;;
--about)
  our_runs | group; tc=$(tc_name "$2")
  N="$tc" awk -F'\t' 'index(" " $2 " ", " " ENVIRON["N"] " ")' "$tmp/groups" | while IFS=$'\t' read -r _ tests _ reqs comp file text _ _ places was _; do
    others=$(printf '%s\n' "$tests" | tr ' ' '\n' | grep -v -x -F -- "$tc" | tr '\n' ' ')
    echo "First error: $text (component $comp, file $file)"
    if [ -n "$others" ]; then echo "The same first error in other tests: $others(requirements: $reqs)"; else echo 'No other failing test has the same first error.'; fi
    [ "$places" = - ] || echo "Different places in the message: $places"
    # shellcheck disable=SC2034
    [ "$was" = - ] || { SCREEN_OUT=0; earlier "$was" | sed 's/^ *//; s/^e/E/'; echo 'This is a decision of a person on an earlier failure. The same message can have another cause: check whether the evidence of this run fits it.'; }
  done
  exit 0 ;;
-*) sed -n '2,8p' "$0" | sed 's/^# //'; exit 1 ;;
'')
  our_runs > "$tmp/runs"; group < "$tmp/runs"
  [ -s "$tmp/groups" ] || { say 'No test in tc/fail or tc/not_compiled'; exit 0; }
  say '%s failing test(s) in %s group(s)' "$(grep -a "$(printf '\001')" "$tmp/runs" | cut -f1 | sort -u | wc -l)" "$(wc -l < "$tmp/groups")" ;;
*)
  for f in "$@"; do [ -e "$f" ] || die '%s does not exist' "$f"; done
  other_runs "$@" 3> "$tmp/count" > "$tmp/runs"; group < "$tmp/runs"
  say '%s log(s): %s without an error, %s with an error in %s group(s)' "$(wc -l < "$tmp/count")" "$(grep -c good "$tmp/count")" "$(grep -c bad "$tmp/count")" "$(wc -l < "$tmp/groups")"
  [ -s "$tmp/groups" ] || exit 0 ;;
esac
show; printf '\n'; say 'The list: %s' "$LIST_OF_GROUPS"
say 'When you know the cause: %s' 'tools/triage.sh decide G1 rtl "<note in English>"'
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
put 'tools/vip.sh' 6138ebdf70c2f52210d05c6a2a60d70d2a242ed42c8697d4a0c493d318ae4110 <<'DV_END_OF_FILE'
#!/usr/bin/env bash
# vip.sh index            turns the documents below VIP_DIRS (settings.sh) into text and lists the names in the sources: vip_text/
#                         Run it once, and again when the VIP changes. Only new and changed documents are converted.
# vip.sh find <word...>   searches the documents, the sources and the examples of the VIP. The model uses this, too:
#                         it finds the right page for its task and reads only that page.
# vip.sh class <name>     fields, functions and parent classes of a VIP class
# vip.sh list             the documents with their number of pages
# Only reads the VIP folders. vip_text/ is a copy of the vendor documents: do not commit it.
. "$(dirname "$0")/common.sh"
T=vip_text
[ -n "$VIP_DIRS" ] || {
  [ "${1:-}" = index ] || { echo "No VIP folder is set (VIP_DIRS in settings.sh is empty), so there is nothing to search. Use only the code of the project."; exit 0; }
  die 'VIP_DIRS is empty in settings.sh. Write the folders of the VIP there: documents, sources, examples'; }

for d in $VIP_DIRS; do
  [ -e "$d" ] || die '%s does not exist' "$d"
  ! holds_rtl "$d" || die 'VIP_DIRS must not contain the RTL: %s' "$d"
done

# ------------------------------------------------------- Text of a file ----
letters() {  # joined letters, invisible characters inside names, typographic spaces, quotes, dashes and signs: plain ASCII
  sed -e 's/\xef\xac\x80/ff/g' -e 's/\xef\xac\x81/fi/g' -e 's/\xef\xac\x82/fl/g' -e 's/\xef\xac\x83/ffi/g' -e 's/\xef\xac\x84/ffl/g' \
      -e 's/\xef\xbb\xbf//g' -e 's/\xc2\xad//g' -e 's/\xe2\x80[\x8b-\x8d]//g' -e 's/\xe2\x81\xa0//g' -e 's/\xc2\xa0/ /g' -e 's/\xe2\x80\xaf/ /g' \
      -e "s/\xe2\x80[\x98\x99]/'/g" -e 's/\xe2\x80[\x9c\x9d]/"/g' -e 's/\xe2\x80[\x90-\x95]/-/g' -e 's/\xe2\x88\x92/-/g' -e 's/\xe2\x80\xa6/.../g' \
      -e 's/\xe2\x80\xa2/*/g' -e 's/\xe2\x86\x92/->/g' -e 's/\xe2\x86\x90/<-/g' -e 's/\xe2\x89\xa4/<=/g' -e 's/\xe2\x89\xa5/>=/g' -e 's/\xe2\x89\xa0/!=/g' \
      -e 's/\xc3\x97/x/g' -e 's/\xc2\xb5/u/g' -e 's/\xce\xbc/u/g' -e 's/\xc2\xb1/+-/g'
}
pdf_text() {  # <file.pdf>: text with a line "=== page N" in front of each page
  if command -v pdftotext > /dev/null; then pdftotext -layout -enc UTF-8 "$1" - 2> "$g/err"
  elif command -v mutool > /dev/null; then mutool draw -q -F txt "$1" 2> "$g/err"
  elif command -v gs > /dev/null; then gs -q -dNOPAUSE -dBATCH -dSAFER -sDEVICE=txtwrite -sOutputFile=- "$1" 2> "$g/err"
  else return 3; fi |
  letters |
  # A line at the top or the bottom that is on every third page or more is the running header or footer: it would match every search.
  # It is the same on each page, or its first or last number runs with the page
  awk 'function first(x, p,   a) { if (!match(x, /[0-9]+/)) return x; a = substr(x, RSTART, RLENGTH); return substr(x, 1, RSTART - 1) "<" (a - p) ">" substr(x, RSTART + RLENGTH) }
    function last(x, p,   a, b) { if (!match(x, /[0-9]+[^0-9]*$/)) return x; a = b = substr(x, RSTART); sub(/[^0-9]*$/, "", a); return substr(x, 1, RSTART - 1) "<" (a - p) ">" substr(b, length(a) + 1) }
    function count(k, p) { if (on[k] != p) { on[k] = p; seen[k]++ } }
    function plain(x) { gsub(/[ \t]+/, " ", x); sub(/^ /, "", x); return x }
    BEGIN { RS = "\f" }
    { n = split($0, z, "\n"); m = 0; blank = 1
      for (i = 1; i <= n; i++) { sub(/[ \t\r]+$/, "", z[i]); if (z[i] == "") { if (blank) continue; blank = 1 } else blank = 0; t[NR, ++m] = z[i] }
      while (m && t[NR, m] == "") m--
      len[NR] = m; k = 0; for (i = 1; i <= m && k < 3; i++) if (t[NR, i] != "") { k++; edge[NR, i] = 1 }
      k = 0; for (i = m; i >= 1 && k < 3; i--) if (t[NR, i] != "") { k++; edge[NR, i] = 1 }
      for (i = 1; i <= m; i++) if ((NR, i) in edge) { x = plain(t[NR, i]); count("0" x, NR); count("1" first(x, NR), NR); count("2" last(x, NR), NR) } }
    END { for (p = 1; p <= NR; p++) { out = ""
        for (i = 1; i <= len[p]; i++) { x = plain(t[p, i])
          if (NR >= 8 && x != "" && (p, i) in edge && (seen["0" x] * 3 >= NR || seen["1" first(x, p)] * 3 >= NR || seen["2" last(x, p)] * 3 >= NR)) continue
          out = out t[p, i] "\n" }
        if (out ~ /[^ \n]/) printf "=== page %d\n%s", p, out } }'
}
stamp() { { tr '\n' '\0' | xargs -0 stat -L -c '%n %s %Y'; cksum < tools/vip.sh; } | cksum | tr ' ' '-'; }      # of the files in stdin, and of this script
html_text() {  # <folder>: the HTML files in $g/html, "=== page <file> (<title>)" in front of each. Headings become "# text", <pre> keeps its lines
  local f o
  export HTML_ROOT="$1"
  if ! tr '\n' '\0' < "$g/html" | xargs -0 iconv -f UTF-8 -t UTF-8 > /dev/null 2>&1; then       # an old encoding: work on converted copies
    rm -rf "$g/conv"; while IFS= read -r f; do o="$g/conv/${f#"$1"/}"; mkdir -p "${o%/*}"; as_utf8 "$f" > "$o"; done < "$g/html"
    find "$g/conv" -type f | sort > "$g/html"; HTML_ROOT="$g/conv"
  fi
  tr '\n' '\0' < "$g/html" | xargs -0 awk 'BEGIN { RS = "<"
      split("nbsp= |lt=<|gt=>|quot=\"|apos=\047|lsquo=\047|rsquo=\047|ldquo=\"|rdquo=\"|ndash=-|mdash=-|hellip=...|bull=*|middot=*|rarr=->|larr=<-|le=<=|ge=>=|ne=!=|times=x|micro=u|shy=|zwj=|zwnj=", z, "|")
      for (i in z) { k = index(z[i], "="); named[substr(z[i], 1, k - 1)] = substr(z[i], k + 1) } root = length(ENVIRON["HTML_ROOT"]) + 2 }
    function utf(n) { if (n < 32 || n == 160) return " "; if (n == 173 || (n >= 8203 && n <= 8205) || n == 8288 || n == 65279) return ""
      if (n < 128) return sprintf("%c", n); if (n < 2048) return sprintf("%c%c", 192 + int(n / 64), 128 + n % 64)
      if (n < 65536) return sprintf("%c%c%c", 224 + int(n / 4096), 128 + int(n / 64) % 64, 128 + n % 64); return "?" }
    function hex(h,   i, v) { v = 0; h = tolower(h); for (i = 1; i <= length(h); i++) v = v * 16 + index("0123456789abcdef", substr(h, i, 1)) - 1; return v }
    function decode(x,   out, e, n) { if (x !~ /&/) return x
      out = ""
      while (match(x, /&(#[0-9]+|#[xX][0-9a-fA-F]+|[a-zA-Z]+);/)) {
        e = substr(x, RSTART + 1, RLENGTH - 2); out = out substr(x, 1, RSTART - 1); n = -1
        if (e ~ /^#[xX]/) n = hex(substr(e, 3)); else if (e ~ /^#/) n = substr(e, 2) + 0
        if (e == "amp") out = out "&"
        else if (n >= 0) out = out utf(n)
        else if (e in named) out = out named[e]
        else out = out "&" e ";"
        x = substr(x, RSTART + RLENGTH) }
      return out x }
    function put(l) { if (pre) l = "\001" l; if (!marked) { gsub(/[ \t\r\n]+/, " ", title); gsub(/^ | $/, "", title); printf "=== page %s%s\n", name, (title == "" ? "" : " (" substr(title, 1, 80) ")"); marked = 1 } print l }
    function flush(   k) {
      if (pre) sub(/[ \t]+$/, "", s); else gsub(/^ +| +$/, "", s)
      if (pre && s ~ /^#/) s = " " s                                                # a comment in code is not a heading
      if (s ~ /^[ \t|]*$/) { s = ""; return }
      if (head) s = "# " s; if (head == 2) head = 0
      while (length(s) > 160) { k = 160; while (k > 60 && substr(s, k, 1) != " ") k--; if (k <= 60) k = 160; put(substr(s, 1, k)); s = "  " substr(s, k + 1); if (s == "  ") { s = ""; break } }
      if (s != "") put(s); s = "" }
    FNR == 1 { if (NR > 1) flush(); name = substr(FILENAME, root); s = title = skip = ""; marked = comment = head = pre = intitle = 0; tag = attr = ""; text = $0 }
    FNR > 1 {
      if (comment || substr($0, 1, 3) == "!--") { i = index($0, "-->"); comment = !i; if (!i) next; tag = attr = ""; text = substr($0, i + 3) }
      else { i = index($0, ">"); if (!i) next; attr = tag = tolower(substr($0, 1, i - 1)); sub(/[ \t\r\n].*/, "", tag); if (tag !~ /^\//) sub(/\/$/, "", tag); text = substr($0, i + 1) } }
    { if (skip != "") { if (tag == skip && attr !~ /\/$/) depth++; if (tag == "/" skip && --depth == 0) skip = ""; else next }
      if (tag ~ /^(script|style|nav|svg|noscript|template|select)$/) { if (attr !~ /\/$/) { skip = tag; depth = 1; next } }
      if (tag == "title") { intitle = 1; title = title decode(text); next } if (tag == "/title") intitle = 0; if (intitle) { title = title decode(text); next }
      if (tag ~ /^\/?(p|div|br|tr|li|ul|ol|dl|dt|dd|table|pre|hr|blockquote|section|article|header|footer|main|body|h[1-6])$/) flush()
      if (tag ~ /^h[1-6]$/) head = 1; if (tag ~ /^\/h[1-6]$/) head = 0
      if (tag ~ /^(p|div)$/ && attr ~ /class="?[a-z_-]*heading[ _-]?[0-9]/) head = 2                       # headings of older manuals: <p class="pHeading1">
      if (tag == "pre") pre = 1; if (tag == "/pre") pre = 0
      if (tag == "td" || tag == "th") { if (s != "" && s !~ /^ *$/) s = s " | " }
      text = decode(text)
      if (pre) { n = split(text, z, "\n"); for (i = 1; i <= n; i++) { sub(/\r$/, "", z[i]); s = s z[i]; if (i < n) { sub(/[ \t]+$/, "", s); if (s ~ /^#/) s = " " s; if (s != "") put(s); s = "" } } }
      else { gsub(/[ \t\r\n]+/, " ", text); s = s text } }
    END { flush() }' | letters |
  # Lines that are on every third page or more (menus, "Previous", "Returns") would match every search. From their second page on, or
  # if there is a heading with the same words, they get a blank at the end: find skips such lines. Only a long menu, 12 lines or more
  # on most of the pages, is taken out
  awk 'function plain(x) { gsub(/[ \t]+/, " ", x); gsub(/^ | $/, "", x); return x }
    { sub(/[ \t]+$/, ""); if (/^\001/) { $0 = substr($0, 2); code[NR] = 1 } t[NR] = $0 }
    /^=== page / { p++; next } /^# / { out[plain(substr($0, 3))] = 1 } { k = plain($0); if (k != "" && on[k] != p) { on[k] = p; seen[k]++ } }
    END { for (i = 1; i <= NR + 1; i++) { k = plain(t[i]); often = (i <= NR && p >= 8 && t[i] !~ /^=== page /)
        if (often && !(i in code) && seen[k] * 10 >= p * 6) { run[++m] = i; continue }
        for (j = 1; j <= m; j++) { x = plain(t[run[j]]); if (!(x in out)) print t[run[j]]; else if (m < 12) print t[run[j]] " "; out[x] = 1 }
        m = 0; if (i > NR) break
        print t[i] (often && seen[k] * 3 >= p && k in out ? " " : ""); out[k] = 1 } }'
}

case "${1:-}" in
# ------------------------------------------------------------------ Index ---
index)
  g=$(mktemp -d) || exit 1; trap 'rm -rf "$g"' EXIT; mkdir -p "$T/doc"
  only=$(printf '%s' "$VIP_ONLY" | tr -s ' ' '|'); only=${only:-.}
  # shellcheck disable=SC2086
  find -L $VIP_DIRS -type f 2>/dev/null | grep -iE -- "$only" | sort -u > "$g/all"
  [ -s "$g/all" ] || die 'there is no file below %s' "$VIP_DIRS"
  grep -iE '\.(pdf|txt|md|rst)$' "$g/all" | grep -v '/_sources/' | sed 's/^/1\t/' > "$g/docs"
  # The HTML files of a folder become one text. A folder with one or two files goes to the folder above that has some, or is put
  # together with its neighbors: some manuals have a folder for each page. Folders of a search function are left out
  grep -iE '\.html?$' "$g/all" | grep -viE '/(search|javascript|styles|images|_static)/[^/]*$' | while IFS= read -r f; do d=${f%/*}
    case "$d" in */index) [ -d "${d%/*}/search" ] || [ -d "${d%/*}/javascript" ] ;; *) false ;; esac || printf '%s\t%s\n' "$d" "$f"; done |
    awk -F'\t' '{ dir[NR] = $1; file[NR] = $2; if (!($1 in n)) { up = $1; sub(/\/[^\/]*$/, "", up); kids[up]++ } n[$1]++ }
      function group(d,   u) { if (d in to) return to[d]; if (n[d] > 2) return to[d] = d
        u = d; while (sub(/\/[^\/]*$/, "", u)) if (u in n) return to[d] = group(u)
        u = d; sub(/\/[^\/]*$/, "", u); return to[d] = (kids[u] > 1 ? u : d) }
      END { for (i = 1; i <= NR; i++) print group(dir[i]) "\t" file[i] }' | sort -u > "$g/htmlmap"
  cut -f1 "$g/htmlmap" | sort -u | sed 's/^/n\t/' >> "$g/docs"
  grep -iE '\.(sv|svh|svi|svp|svhp|v|vh|vp)$' "$g/all" > "$g/src"
  grep -iE '\.(docx?|chm|ps|rtf|odt|pptx?|xlsx?)$' "$g/all" > "$g/other"
  # <text file> <source>, the names stay the same from run to run
  awk -F'\t' '{ f = $2; sub(/.*\//, "", f); if ($1 == "n") { p = $2; sub(/\/[^\/]*$/, "", p); sub(/.*\//, "", p); f = p "_" f "_html" } else sub(/\.[^.]*$/, "", f)
      gsub(/[^A-Za-z0-9_.-]+/, "_", f); k = tolower(f); if (k in used) f = f "_" (++used[k]); else used[k] = 1; print f ".txt\t" $0 }' "$g/docs" > "$g/plan"
  total=$(wc -l < "$g/plan"); i=0; bad=0; no_pdf=0
  while IFS=$'\t' read -r name kind path; do
    i=$((i + 1)); o="$T/doc/$name"
    if [ "$kind" = n ]; then D="$path" awk -F'\t' '$1 == ENVIRON["D"] { print $2 }' "$g/htmlmap" > "$g/html"; else printf '%s\n' "$path" > "$g/html"; fi
    head="Source: $path"$'\n'"Stamp: $(stamp < "$g/html")"
    [ -s "$o" ] && [ "$(head -2 "$o")" = "$head" ] && continue
    case "$kind,${path,,}" in
      n,*) html_text "$path" > "$g/text" ;;
      *.pdf) command -v pdftotext > /dev/null || command -v mutool > /dev/null || command -v gs > /dev/null || { no_pdf=$((no_pdf + 1)); continue; }
             pdf_text "$path" > "$g/text" ;;
      *) { echo '=== page 1'; as_utf8 "$path" | letters | sed 's/[ \t\r]*$//'; } > "$g/text" ;;
    esac
    if [ "$(grep -v -e '^=== page' -e ' $' "$g/text" | tr -d ' \n' | head -c 200 | wc -c)" -lt 50 ]; then
      if [ "$kind" = n ]; then rm -f "$o"
        if [ "$(wc -l < "$g/html")" -gt 5 ] || [ "$(tr '\n' '\0' < "$g/html" | xargs -0 cat | wc -c)" -gt 8000 ]; then
          bad=$((bad + 1)); say 'no text in the HTML files, a browser loads it with JavaScript. Use the PDF of this document: %s' "$path"; fi
        continue; fi      # a small file with frames or links only is nothing to report
      bad=$((bad + 1)); say 'no text in it (scanned pages, or copying is not allowed): %s' "$path"; rm -f "$o"; continue
    fi
    { printf '%s\n' "$head"; cat "$g/text"; } > "$o"
    say '[%s/%s] %s: %s pages' "$i" "$total" "$name" "$(grep -c '^=== page' "$o")"
  done < "$g/plan"
  # documents that are gone
  for o in "$T"/doc/*.txt; do [ -f "$o" ] && ! cut -f1 "$g/plan" | grep -q -x -F -- "${o##*/}" && rm -f "$o"; done

  # Names that are defined in the sources: kind, name, file, line, text
  tr '\n' '\0' < "$g/src" | xargs -0 -r grep -HnaE '^[[:space:]]*(((extern|static|virtual|local|protected|pure|automatic)[[:space:]]+)*(class|function|task|interface|package|module)[[:space:]]|`define[[:space:]]|typedef[[:space:]].*;)' 2>/dev/null | tr -d '\r' |
  awk '{ i = index($0, ":"); f = substr($0, 1, i - 1); r = substr($0, i + 1); i = index(r, ":"); n = substr(r, 1, i - 1); x = substr(r, i + 1); gsub(/[ \t]+/, " ", x); sub(/^ /, "", x)
      y = x; sub(/ ?\/\/.*/, "", y)
      if (y ~ /^`define /) { kind = "macro"; sub(/^`define /, "", y); sub(/[^A-Za-z0-9_].*/, "", y) }
      else if (y ~ /^typedef /) { kind = "typedef"; sub(/ ?;.*/, "", y); sub(/( ?\[[^]]*\])+$/, "", y); sub(/.*[^A-Za-z0-9_]/, "", y) }
      else { while (sub(/^(extern|static|virtual|local|protected|pure|automatic) /, "", y)) ; kind = y; sub(/ .*/, "", kind); sub(/^[a-z]+ /, "", y); while (sub(/^(automatic|static) /, "", y)) ;
             if (kind == "function" || kind == "task") { sub(/ ?[(;].*/, "", y); sub(/.*[^A-Za-z0-9_]/, "", y) } else sub(/[^A-Za-z0-9_].*/, "", y) }
      if (y != "" && y != "new") print kind "\t" y "\t" f "\t" n "\t" substr(x, 1, 180) }' > "$T/symbols.tsv"
  cp "$g/src" "$T/sources.txt"
  awk -F'\t' '$1 == "class" && $2 !~ /^uvm_/ { print $2 "\t" $3 "\t" $4 }' "$T/symbols.tsv" > "$T/classes.tsv"
  [ ! -s "$g/other" ] || say 'NOT READ, save them as PDF: %s' "$(head -5 "$g/other" | paste -sd' ' -)"
  [ "$no_pdf" = 0 ] || say '%s PDF file(s) were not read: pdftotext is missing (package poppler-utils)' "$no_pdf"
  say 'Documents: %s, not readable: %s. Source files: %s, names in them: %s' "$(find "$T/doc" -name '*.txt' | wc -l)" "$((bad + no_pdf))" "$(wc -l < "$T/sources.txt")" "$(wc -l < "$T/symbols.tsv")"
  say 'Try it: %s' 'tools/vip.sh find <word> <word>'
  exit 0 ;;

# ------------------------------------------------------------------ List ----
list)
  for_model; [ -d "$T/doc" ] || { echo "The documents were not indexed yet: tools/vip.sh index"; exit 0; }
  for o in "$T"/doc/*.txt; do [ -f "$o" ] && printf '%s: %s pages\n' "$o" "$(grep -c '^=== page' "$o")"; done | head -80
  echo "source files: $(wc -l < "$T/sources.txt"), classes: $(wc -l < "$T/classes.tsv")"
  exit 0 ;;

class)
  for_model; [ -s "$T/classes.tsv" ] || { echo "The sources were not indexed yet: tools/vip.sh index"; exit 0; }
  case "${2:-}" in ''|*[!A-Za-z0-9_]*) die 'Usage: %s' 'tools/vip.sh class <name>' ;; esac
  if ! awk -F'\t' -v a="$2" '$1 == a { f = 1 } END { exit !f }' "$T/classes.tsv"; then
    echo "There is no class '$2' in the VIP. Similar names:"; W="$2" awk -F'\t' 'index(tolower($1), tolower(ENVIRON["W"])) || index(tolower(ENVIRON["W"]), tolower($1)) { print "  " $1 " | " $2 ":" $3 }' "$T/classes.tsv" | head -20; exit 0
  fi
  VIP_INDEX="$T/classes.tsv" VIP_SOURCES="$T/sources.txt" tools/scan_vip.sh . "$2"; exit 0 ;;

# ------------------------------------------------------------------ Find ----
find) ;;
*) sed -n '2,8p' "$0" | sed 's/^# //'; exit 1 ;;
esac
shift; for_model
[ -s "$T/sources.txt" ] || [ -d "$T/doc" ] || { echo "The VIP was not indexed yet: tools/vip.sh index"; exit 0; }
g=$(mktemp -d) || exit 1; trap 'rm -rf "$g"' EXIT
printf '%s\n' "$*" | tr 'A-Z' 'a-z' | tr -cs 'a-z0-9_.$`:-' '\n' | awk 'length($0) > 1 && !($0 in s) && !/^(the|and|for|how|with|from|what|does|this|that|are|is|to|of|in|on|an|do)$/ { s[$0] = 1; print }' | head -8 > "$g/words"
[ -s "$g/words" ] || { echo "Usage: tools/vip.sh find <word> <word>, for example: tools/vip.sh find axi4 master write"; exit 1; }
words=$(paste -sd' ' "$g/words")

# found(line): how many of the words are in it, got[k]: which ones. The longest word first, and what it covers does not count
# again: "sequencer" is not also "sequence". A short word only counts at the beginning of a word: "set" is not in "reset"
FOUND='function found(l,   k, c, p, q, m) { c = 0
  for (k = 1; k <= n; k++) { got[k] = q = 0; m = length(w[k])
    while ((p = index(substr(l, q + 1), w[k]))) { p += q; q = p + m - 1; if (m <= 3 && p > 1 && substr(l, p - 1, 1) ~ /[a-z]/) continue
      got[k] = 1; l = substr(l, 1, p - 1) blank[k] substr(l, q + 1) }
    c += got[k] }
  return c }
BEGIN { n = split(ENVIRON["W"], w, " "); for (i = 2; i <= n; i++) for (j = i; j > 1 && length(w[j]) > length(w[j - 1]); j--) { x = w[j]; w[j] = w[j - 1]; w[j - 1] = x }
  for (i = 1; i <= n; i++) { blank[i] = w[i]; gsub(/./, " ", blank[i]) } }'

echo "# Documents (words: $words). Read the place with: read <file>, offset = the line"
grep -liaF -f "$g/words" "$T"/doc/*.txt 2>/dev/null > "$g/hit"
if [ -s "$g/hit" ]; then
  tr '\n' '\0' < "$g/hit" | W="$words" xargs -0 awk "$FOUND"'
    # A page of a PDF or a section of an HTML page counts by how many of the words are close together in it, in 8 lines, and in the
    # best line or the heading. Words elsewhere on the page, in its title or in the name of the document count less. If two places
    # are equal, HTML comes first: it has more detail
    function done(   k, c, r, t, d) { c = r = t = d = 0; for (k = 1; k <= n; k++) { if (near[k]) c++; else if (pn[k]) t++; else if (seen[k]) r++; else if (dn[k]) d++; seen[k] = near[k] = 0 }
      if (c) printf "%d\t%s\t%d\t%s\t%s\t%d of %d words\t%s\n", c * 100 + t * 90 + r * 40 + d * 60 + best * 20 + (hits > 9 ? 9 : hits) + (html ? 15 : 0) - (lists || (lines > 10 && numbers * 2 > lines) ? 60 : 0), file, at, page, title, c + r + t + d, n, substr(line, 1, 170)
      best = top = bl = hits = lines = numbers = 0; line = "" }      # a page where most lines end with a number is the index of the document: it comes later
    FNR == 1 { done(); file = FILENAME; page = title = ""; html = (file ~ /_html(_[0-9]+)?\.txt$/); found(tolower($0)); for (k = 1; k <= n; k++) { dn[k] = got[k]; pn[k] = 0 } next }
    FNR == 2 { next }
    /^=== page / { done(); page = substr($0, 10); title = ""; first = 1; found(tolower(page)); for (k = 1; k <= n; k++) pn[k] = got[k]
      x = tolower(page); lists = (x ~ /^(index|menu|toc|contents|search|genindex|annotated|classes|hierarchy|inherits|functions|globals|files|namespace|modindex|all)[a-z0-9_-]*\.html?/ || x ~ /(_source|-members|_members)\.html?/); next }
    / $/ { next }                                                                          # a line that is on many pages
    /\.\.\.\.|\. \. \. / { next }                                                          # table of contents
    /^# / { done(); title = substr($0, 3, 70) }
    /^ *([0-9]+(\.[0-9]+)+|Chapter [0-9]+|Appendix [A-Z])\.? +[A-Z]/ { title = $0; gsub(/[ \t]+/, " ", title); sub(/^ /, "", title); title = substr(title, 1, 70) }
    /[^ ]/ { lines++ } /[^ ].*[ .,][0-9]+$/ { numbers++ }
    { c = found(tolower($0)); if (!c) next; hits += c; w8 = 0; for (k = 1; k <= n; k++) { if (got[k]) seen[k] = FNR; if (seen[k] && seen[k] > FNR - 8) w8++ }
      if (/^# /) { c += 0.5; if (first) for (k = 1; k <= n; k++) if (got[k]) pn[k] = 1; first = 0 }
      if (!bl || FNR - bl >= 8 || c >= bc) { bl = FNR; bc = c; bt = $0 }                    # the best line of these 8 is shown
      if (w8 * 100 + bc * 20 > top) { top = w8 * 100 + bc * 20; best = bc; line = bt; gsub(/[ \t]+/, " ", line); at = bl; for (k = 1; k <= n; k++) near[k] = (seen[k] && seen[k] > FNR - 8) } }
    /^# / { first = 0 }
    END { done() }' | sort -t"$(printf '\t')" -k1,1nr -k2,2 -k3,3n | awk -F'\t' '!($7 in s) && ++c[$2] <= ($2 ~ /_html/ ? 8 : 5) && ++d[$2, $4] <= 3 { s[$7] = 1; print }' | head -12 > "$g/best"
  awk -F'\t' '{ printf "%s:%s  page %s%s, %s:%s\n", $2, $3, $4, ($5 == "" ? "" : ", \"" $5 "\""), $6, " " $7 }' "$g/best"
  echo "Original of each document:"; cut -f2 "$g/best" | sort -u | while IFS= read -r o; do printf '  %s = %s\n' "${o##*/}" "$(sed -n '1s/^Source: //p' "$o")"; done
elif [ -z "$(ls "$T/doc")" ]; then echo "  no document was indexed, tell the user"
else echo "  nothing found"; fi

echo; echo "# Names defined in the sources (more about a class: tools/vip.sh class <name>)"
W="$words" awk -F'\t' "$FOUND"'
  { a = tolower($2); c = found(a); if (!c) next
    e = d = 0; for (k = 1; k <= n; k++) { name[k] = got[k]; if (a == w[k]) e = 1 }
    p = tolower($3); found(p); for (k = 1; k <= n; k++) if (got[k] && !name[k]) d++
    printf "%d\t%d\t%d\t%s:%s: %s\t%s\n", c * 30 + d * 10 + e * 20 + ($1 == "class") * 5, (p ~ /\/docs?\//), length(a), $3, $4, $5, $5 }' "$T/symbols.tsv" 2>/dev/null |
  sort -t"$(printf '\t')" -k1,1nr -k2,2n -k3,3n | awk -F'\t' '!($5 in s) { s[$5] = 1; print $4 }' | head -15 | grep . || echo "  nothing found"

echo; echo "# Used in examples and tests of the VIP"
grep -iE '/[^/]*(example|demo|tutorial|sample|test)[^/]*/' "$T/sources.txt" > "$g/examples" 2>/dev/null || cp "$T/sources.txt" "$g/examples"      # no such folder: all sources
tr '\n' '\0' < "$g/examples" | timeout 30 xargs -0 -r grep -HniaF -f "$g/words" 2>/dev/null | head -20000 |
  W="$words" awk "$FOUND"'
    { i = index($0, ":"); r = substr($0, i + 1); x = tolower(substr(r, index(r, ":") + 1)); if (x ~ /^[ \t]*(\/\/|\*|\/\*|`(include|ifndef|ifdef|define|endif|uvm_(component|object)))/) next
      c = found(x); gsub(/[ \t]+/, " "); sub(/^ /, "", x); if (c && !(x in s)) { s[x] = 1; print c "\t" substr($0, 1, 260) } }' |
  sort -t"$(printf '\t')" -k1,1nr -s | head -10 | cut -f2 | grep . || echo "  nothing found"
DV_END_OF_FILE
put 'tools/weekly.sh' 1d3a4192e7ba7f68e138dac294cae9fb0a32e4df6edd3a428d72d95674b9ec11 <<'DV_END_OF_FILE'
#!/usr/bin/env bash
# weekly.sh [days]: figures and rejects of the last 7 (or given) days. This is the input for improving the rules.
. "$(dirname "$0")/common.sh"
days=${1:-7}; from=$(date -d "-$days days" '+%Y-%m-%d %H:%M:%S')
period() { csv_read "$1" 2>/dev/null | awk -F'\t' -v e="$from" '$1 >= e'; }
ratio() { awk -v a="$1" -v b="$2" -v none="$NO_DATA" 'BEGIN { if (b > 0) printf "%d%% (%d/%d)", 100 * a / b + 0.5, a, b; else printf "%s", none }'; }
NO_DATA='no data'; [ "$SCREEN_OUT" = 1 ] && NO_DATA=$(local_text "$NO_DATA")
accepted=$(period log/accepted.csv | wc -l); rejected=$(period log/rejected.csv | wc -l)
say '=== Last %s days (%s)' "$days" "$(now)"
say 'Accepted tests          : %s' "$accepted"
say 'Reject rate             : %s' "$(ratio "$rejected" $((accepted + rejected)))"
first=$(period log/compile.csv | awk -F'\t' '!seen[$2 FS $3]++ { n++; if ($4 == "compiled") c++ } END { print c + 0, n + 0 }')
# shellcheck disable=SC2086
say 'Compiled at first try   : %s' "$(ratio $first)"
say 'Found after the review  : %s' "$(period log/rejected.csv | awk -F'\t' '$9 == "independent_review" || $9 == "done"' | wc -l)"
say 'Minutes per test        : %s' "$(period log/time.csv | awk -F'\t' -v none="$NO_DATA" '{ s[$3] += $4; t[$2] = 1; sum += $4 } END { for (i in t) n++
  if (!n) { printf "%s", none; exit }
  printf "%.1f (%d tc:", sum / n / 60, n; for (a in s) printf " %s %.1f", a, s[a] / n / 60; printf ")" }')"
[ "$rejected" -gt 0 ] || exit 0
echo; say 'Reasons for rejection:'
period log/rejected.csv | awk -F'\t' '{ s[$4]++ } END { for (k in s) printf "%3d  %s\n", s[k], k }' | sort -rn
echo; say 'Where to look:'
period log/rejected.csv | awk -F'\t' '{ split($4, p, " "); k = p[1]
  if (k ~ /^R[123]$/) a[".opencode/commands/tc.md"]++; else if (k ~ /^R[4569]$/) a[".opencode/skills/uvm-test/SKILL.md"]++; else if (k == "R8") a["checker"]++; else a["-"]++ }
  END { for (i in a) printf "%3d  %s\n", a[i], i }' | sort -rn
again=$(period log/rejected.csv | awk -F'\t' '{ s[$4]++ } END { for (k in s) if (s[k] >= 2) printf "%s, ", k }')
[ -n "$again" ] && { echo; say 'Two or more times: %s. For a new rule, in OpenCode: %s' "${again%, }" '/summarize-rejects'; }
exit 0
DV_END_OF_FILE
put 'tools/yaml_check.sh' 1b7963877c5ae304fbcc49047a6372899b4270f97f4f4cd2d0374a62ecd138e9 <<'DV_END_OF_FILE'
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
put 'tr/gunluk_kontrol_listesi.md' c274e1a2bd8f5674a5d48504cb697c07d3bca4ef23adc01c8b5f4dc77d1863eb <<'DV_END_OF_FILE'
# Günlük kontrol listesi

## Sabah: gece ne oldu (`cat tr/ozet.txt`, İngilizcesi `log/summary.txt`)

- [ ] `DURDU` satırı varsa önce onu çöz: model, lisans, bozulan kilit ya da izinsiz yazma.
- [ ] **forbidden**: `log/<tc>/check.txt`. Modelin hatasıysa `./reject.sh <tc> R9 "..."`. Force gerçekten gerekiyorsa task'ı wrapper'a sen yaz, gerekçesini ve Req ID'sini kilit notuna geç.
- [ ] **missing**: `log/<tc>/missing.txt`. Bir tekniğin task'ı eksikse özet `/use-technique ...` komutunu yazar. Task ya da sabiti ekle, `tools/lock.sh common "..." <dosya>`, sonra `mv tc/missing/<tc>.yaml tc/approved/`.
- [ ] **not_compiled**: `log/<tc>/compile.txt`. Küçük hatayı elle düzelt, `./nightly.sh --rerun <tc>`. Aynı hata 2 testte varsa skill'e kural olarak yaz.
- [ ] **fail**: özetin sonunda kalan testler ilk hatalarına göre gruplu (`G1: 4 test ...`). Her gruptan bir teste bak: OpenCode'da `/analyze-fail <tc>`, sonra kararı sen ver:

| Karar | Yapılacak |
| --- | --- |
| RTL bug'ı | `/write-defect <tc>`, Excel'e işle. Test case fail'de kalır, RTL düzelince `./nightly.sh --rerun <tc>` |
| Test hatası | `./reject.sh <tc> R4` (uyaran), `R5` (sahte check) ya da `R6` (yer/zaman) |
| Checker hatası | `./reject.sh <tc> R8`, checker'ı düzelt, kilitle, onu kullanan bütün testleri yeniden koş |
| Requirement sorunu | `./reject.sh <tc> R2 "..."`, soruyu requirement sahibine gönder |
| Beklenen değer yanlış | `./reject.sh <tc> R1 "..."`. Değeri sırf test geçsin diye değiştirme |

- [ ] Sebebi bulunca kaydet: `tools/triage.sh decide G1 rtl "Reset value of PERIOD is wrong, DR-12"` (sınıflar: `rtl`, `test`, `checker`, `requirement`, `infrastructure`). Aynı hata tekrar gelince yanında bu not çıkar. Sadece nottur, testi geçirmez.

Tırnak içindeki açıklama kayda giriyor: İngilizce yaz, script Türkçeyi kabul etmez.

## İnceleme: kafan tazeyken, tek oturumda en fazla 6-8 paket

- [ ] `reviews/<tc>.md`: önce sadece requirement'ı oku, beklenen sonucu kendin söyle, sonra bölüm 2 ile karşılaştır.
- [ ] En üstteki uyarıların (WARNINGS) her birine cevabın olsun. `NEW` varsa benzer bir ister daha önce görülmedi: o testi en dikkatli sen oku, kodda `// OWN SOLUTION:` satırlarına bak.
- [ ] Bölüm 3 ve 4: koşul gerçekten kuruluyor mu, check doğru anda mı?
- [ ] Listeyi işaretle, notunu İngilizce yaz, `./accept.sh <tc> <dakika>` ya da `./reject.sh <tc> <kod> "<açıklama>" <dakika>`.

Paketteki 4 maddenin Türkçesi: beklenen sonuç requirement'tan geliyor · uyaran requirement'taki koşulu gerçekten kuruyor · check doğru sinyale/değere doğru anda bakıyor · sınır ve hata durumları kapsanıyor.

## Yeni iş: gece için kuyruk doldur

- [ ] Önce VP'de olmayanlar: `tools/draft.sh --not-in-vp`. Sonra kalanlar: `tools/draft.sh --limit 10` ya da tek tek `/tc <REQ>`.
- [ ] Her taslak için `/tc-audit <tc>`. `VP DIFFERENCE` yazan soruda RS'e bak: RS haklıysa VP'yi düzelt, sonra `open_questions` alanını boşalt.
- [ ] `req/library.csv` (kütüphane açıksa): hangi ister tanıdık, hangisi `NEW`, tanıdıkların farkı ne.
- [ ] Açık soruları gönder, cevaplananları `./approve.sh <tc>` ile onayla.
- [ ] `waiting_checker` boş değilse checker'ı yaz, `/test-checker <isim> <Req ID'ler>` ile sınama listesini çıkar, `tools/checker_test.sh "subscriber <isim>"` ile dene, geçince kilitle.

## Akşam, çıkmadan

- [ ] `svn update`, `svn status`, kabul edilenleri commit et (komutlar `tr/kurulum.md` bölüm 7'de).
- [ ] `tmux new -s night`, içinde `./nightly.sh --dry-run`. `PROVA TAMAM` gördüysen `./nightly.sh`, sonra Ctrl-b d.
- [ ] VM'de ve VM'in koştuğu bilgisayarda uyku kapalı.

## Haftada bir

- [ ] `tools/technique.sh`: onay bekleyen teknik var mı? Elle yazdığın bir testte yeni bir yol kullandıysan `/learn <ne yaptığın> <test dosyası>`.
- [ ] `tools/weekly.sh`, `/summarize-rejects`. Beğendiğin kuralı skill'e ekle, `version` değerini 1 artır.
- [ ] `tools/req_log.sh`: hiçbir log'da kontrol edilmeyen requirement kaldı mı? Liste `log/req_log.csv`: hangi log hangi requirement'ı kaç kez kontrol etmiş.
- [ ] `tools/trace.sh`: test case'i olmayan requirement kaldı mı? `vp/update.csv` satırlarını VP'ye işle.
- [ ] RS ya da VP güncellendiyse yeni CSV'yi yeniden oku (`split_reqs.sh`, `split_vp.sh`). Etkilenen test case'leri script yazar.
- [ ] `tools/lang_check.sh`: kanıtta Türkçe kalmış mı?
DV_END_OF_FILE
put 'tr/kurulum.md' 7506a7518665fe6c8772b3e2b177d91311b7cec20732ff3f49e799aca040be09 <<'DV_END_OF_FILE'
# Kurulum ve kullanım (Türkçe)

Bu klasör (`tr/`) sadece senin için: ekran mesajlarının Türkçesi, rehber, günlük liste, sabah özeti (`ozet.txt`). Kanıt sayılan hiçbir dosya buna bağlı değildir. SVN'e koymak zorunda değilsin (bölüm 7).

## 1. Kurulum (VM'de)

```bash
git clone https://github.com/veyselaras/dv_automation ~/dv_automation
bash ~/dv_automation/selftest/run.sh       # script'ler bu makinede çalışıyor mu. Sonda "0 FAILED" görmelisin, gerçek projeye dokunmaz
cd /proje/yolu                             # projenin en üst klasörü: tasarım da testler de içinde
bash ~/dv_automation/tools/setup.sh .      # projeye kurar, sonra ayarları tek tek sorar. Çoğunda Enter yeter, sonda PROVA TAMAM görmelisin
```

`setup.sh` dört şey sorar: model sunucusu (bu makinedeki OpenCode ayarından kendisi bulur), tasarım ve testbench klasörleri (tasarım AI'a kapanır, **listeyi okumadan Enter'a basma**), testi başlattığın klasör ile komut, son olarak bir deneme derlemesi. Cevapları `opencode.json` ve `settings.sh` dosyalarına yazar. İstediğin zaman yeniden çalıştırabilirsin, eski cevapların hazır gelir. Klasör yazmadan başlatırsan bulduğu projeleri listeler, numarasını seçersin.

**Testlerinin çalıştığı terminalde başlat** (projeyi çeken komuttan sonra). Makefile'ın istediği bir değişken ya da komut o terminalde yoksa prova adını söyler, eksik dosyaların klasörünü sorar (örneğin VIP'lerin durduğu yer). Klasörü yazarsın; yolları hazır tanımlayan bir dosya varsa (başka projedeki `include.mk` gibi) kopyasını kullanır, kalanları kendisi bulup `paths.mk` dosyasına yazar. Sonradan aynısı: `tools/setup.sh --paths <klasör>`. Prova bir kez geçince terminalin değişkenleri `.dv_env` dosyasında saklanır, sonra başka terminalde, gece ve OpenChamber'da da derlenir. Bu dosyayı ve `paths.mk` dosyasını SVN'e koyma, senin makinene özeller.

Komutlar penceresiz çalışır: Questa'nın penceresini açan bir hedef (`sim_debug` gibi) gece birinin kapatmasını beklerdi. `setup.sh` Makefile'daki hedeflerin ne yaptığına bakar, sadece derleyeni ve penceresiz koşanı kendisi önerir.

Sanal makinede çalışıyorsan ana bilgisayarın diskine de bak: VM'in disk dosyası orada büyür, o disk dolunca VM durur ve açık dosyalar bozulabilir. En az 20 GB boş yer bırak. Script'ler VM'in kendi diskinde 2 GB'tan az yer kalınca durur (`settings.sh`: `MIN_FREE_MB`), ana bilgisayarın diskini göremezler.

Sonra:

```bash
# OpenCode'da: /find-settings        kalan ayarları Makefile'dan bulur (log'un yeri, dalga dosyası, VIP klasörü...)
tools/setup.sh --apply               # bulduklarını tek tek gösterir, evet dediğini yazar
tools/vip.sh index                   # VIP_DIRS doluysa bir kez: VIP dokümanlarını model için aranabilir yapar (bölüm 3)
```

Güncelleme: `cd ~/dv_automation && git pull`, sonra projede yine `bash ~/dv_automation/tools/setup.sh .`. Değiştirmediğin dosyalar yenilenir, senin değiştirdiğin dosya kalır (yenisi yanına `.new` diye konur), ayarların kalır. VM'e dosyaları tek tek taşıyabiliyorsan `dist/dv_update.sh` yeter: değişen her şey tek dosyada. Ev klasörüne koy, `bash ~/dv_update.sh /proje/yolu` yaz. Makinede hiç kurulum yoksa aynısını `dist/dv_install.sh` ile yap, onda bütün dosyalar var.

Rocky Linux ya da RHEL: eksik olabilecek paketler için `sudo dnf install subversion tmux unzip poppler-utils`. Gerisi temel kurulumda var.

OpenCode V2 gerekir (`opencode --version`). V1 bu izin dosyalarını yok sayar, script'ler V1'de başlamaz.
`opencode.json` içinde dış modelleri ve paylaşımı kapatan satırları silme: onlar yoksa script'ler modele hiçbir şey göndermez. Sunucunun adresi iç ağ adresi değilse (10.x, 172.16-31.x, 192.168.x) `setup.sh` sorar, evet dersen adını `settings.sh` içinde `MODEL_HOST` satırına yazar.

### OpenChamber kullanıyorsan

OpenChamber, OpenCode'un tarayıcıdaki arayüzü. Projedeki komutları, rolleri ve izinleri aynen kullanır. Bir kez ayarla:

1. Settings > About: OpenCode sürümü 2.x olmalı. OpenChamber kendi içindeki OpenCode'u kullanabilir, terminaldeki `opencode --version` onu göstermez.
2. Settings > General > OpenChamber Tools: hepsini kapat. Açıkken her istekte modele yaklaşık 5.700 karakter fazladan talimat gidiyor.
3. `OPENCHAMBER_ENTERPRISE_MODE=1 openchamber` diye başlat: tünel, relay ve ağdan erişim kapanır.
4. `opencode.json` içinde `"default_agent": "drafter"` olsun (örnek dosyada var). Yoksa komutsuz yazdığın mesaj, RTL'i okuyup her dosyayı değiştirebilen `build` rolüne gider.

Sohbeti her zaman projenin içinde aç: proje seçilmeyen sohbette projenin `opencode.json` dosyası geçerli değildir. Onay, kabul, ret ve kilit komutlarını terminalde sen ver, script'ler bunları modelin kabuğunda çalıştırmaz. Sunucu ortak bir hesapla çalışıyorsa kendi terminalini kullan, yoksa kayda o hesabın adı geçer.

## 2. Testbench'e bağlama (bir kez)

1. `tb/dv_common/dv_common_pkg.sv` derleme listene girer. Adres ve veri genişliğini, `bus_err_e` değerlerini projene göre değiştir. Derleme satırında `-timescale` yoksa ekle (ör. `-timescale 1ns/1ps`): pakette zaman birimi yazılı, sizinkilerde yazılı değilse simülatör uyarı ya da hata verebilir.
2. `generated_base_test.template.svh` ve `generated_test_pkg.template.sv` dosyalarını `.template` olmadan kopyala, TODO'ları doldur (`/write-wrapper`).
3. `+incdir`: `tb/dv_common`, `tests`, `prompt`. `prompt/constants.svh` dosyasını register dokümanından çıkar (`/reg-map`).
4. `prompt/tasks.svh` içinden, projende yazılmamış primitifi kullanan satırları sil. Kendi örneklerini koyunca `tests/examples/` altındaki üç dosyayı da sil, uydurma projeye aitler.
5. Derleme çıktısı (`work`) paylaşımlı klasörde değil, VM'in kendi diskinde olsun. Şu an nerede olduğunu `/find-settings` söyler.
6. Paket gönderen arayüzler: `tools/scan_vip.sh <vip klasörü> <mevcut subscriber>` VIP'nin alanlarını ve zaman fonksiyonlarını listeler. Sonra ya `/adapt-subscriber` (mevcut kod kalır, eksikleri kapanır) ya da `/write-adapter` ve `/write-subscriber` (yeni subscriber).
7. Mevcut checker'larının log'unda hangi requirement'ı kontrol ettiği yazmıyorsa: OpenCode'da `/add-req-ids <dosya>`, sonra terminalde `tools/req_ids.sh <dosya>`. Model sadece "bu mesaj hangi requirement'ın" listesini çıkarır, listeyi sen onaylarsın, mesajları script değiştirir: `` `uvm_error(get_full_name(), ...) `` satırı `[REQ-...] FAIL ...` diye basmaya başlar, geçen kontroller sayılır. Koşul, limit ve beklenen değer aynen kalır. Bir kez de kendi base test'inin `report_phase`'ine `dv_common_pkg::dv_counter::report();` satırını ekle: her requirement'ın sayıları log'un sonuna yazılır.
8. Mevcut testbench'inde Türkçe mesaj ve yorum var mı: `tools/lang_check.sh tb tests`. Bulduklarını çevir, log'a onlar da basıyor.
9. Bitince kilitle: `tools/lock.sh common "review <no>" tb/dv_common/*.sv* <base test>`

## 3. VIP dokümanları

Model VIP'yi bilmez. Dokümanların, kaynakların ve örneklerin yerini bir kez söylersin, gerisini kendi arar:

1. `settings.sh` içinde `VIP_DIRS`: klasörler, aralarında boşlukla. Bütün VIP kurulumunu veriyorsan `VIP_ONLY` satırına protokolleri yaz (ör. `axi4 uart common`), yoksa kullanmadığın protokoller de aramaya karışır.
2. `tools/install.sh --permissions`: model bu klasörleri sormadan okuyabilir. RTL yine kapalıdır, `VIP_DIRS` içine RTL yazarsan script'ler durur.
3. `tools/vip.sh index`: HTML, PDF ve metin dokümanlarını `vip_text/` altına metin olarak yazar, kaynaklardaki isimleri listeler. Bir bilgi hem HTML'de hem PDF'te varsa aramada HTML önce gelir. VIP sürümü değişince yeniden çalıştır, sadece değişeni işler.
4. OpenCode'da `/vip <soru>`. `/write-wrapper`, `/write-adapter` ve diğer taslak komutları gerektiğinde kendileri arar.

HTML için bir şey kurman gerekmez, PDF için `pdftotext` gerekir (paketin adı `poppler-utils`). Taranmış PDF ve içeriği tarayıcıda JavaScript ile yüklenen HTML okunamaz, script adını söyler. `vip_text/` firma dokümanının kopyasıdır: SVN'e ve dışarı koyma.

## 4. Kütüphane: tekrar eden arayüzler

Model iki oturum arasında hiçbir şey hatırlamaz. Hafıza, bütün projelerinin gördüğü ortak bir klasör; karşılaştırmayı script yapar.

1. `settings.sh` içinde `LIBRARY`: ortak klasör (ör. `/ortak/dv_library`), `PROJECT`: bu projenin adı. Boş bırakırsan her proje sıfırdan başlar.
2. Eski projeleri bir kez tanıt, böylece versiyonlar ilk günden bilinir. RS ve VP'nin CSV'si yeter, paketi oraya kurman gerekmez:
   `tools/library.sh import PROJE_A eski/rs.csv "<ID sütunu>" "<metin sütunu>" eski/vp.csv "<test sütunu>" "<requirement sütunu>" eski/tb/tests`
   VP ve test klasörü isteğe bağlı. Orada ID'lerin biçimi farklıysa başına `OLD_REQ_PATTERN='...'` yaz.
3. `tools/library.sh` hangi arayüzün kaç versiyonu olduğunu, `tools/library.sh show i2c` aralarındaki farkı gösterir. `rename i2c_2 i2c_smbus` ile kendi adını ver, `keep i2c_smbus eski/tb/i2c_subscriber.svh` ile o versiyonun subscriber'ını da sakla: `/write-subscriber` onu şablon alır.

Sonrası kendiliğinden olur: `accept.sh` kabul ettiğin her testi isteriyle birlikte saklar, `split_reqs.sh` yeni RS'i okuyunca hangi versiyon olduğunu ve farkları yazar.

| Yeni ister | Ne olur |
| --- | --- |
| Aynı metin | En az 2 başka yerde kabul edildiyse ve çevresindeki tanımlar da aynıysa test case ve test modele sorulmadan kütüphaneden gelir (sayı: `LIBRARY_APPLY`). Değilse model onları şablon alır |
| Değerleri farklı | Model kabul edilmiş testi şablon alır, farkları liste halinde görür. Eski projeden kalan değer uyarı verir |
| Benzer | Aynısı, anlamı ters çevirebilecek kelimeler de işaretlenir |
| `NEW` | Benzeri yok, model kendi yolunu dener. Koda `// Library   : NEW, not like any requirement seen before` yazılır, modelin kendi seçtiği yerlerde `// OWN SOLUTION: ...` olur. Taslakta, inceleme paketinde ve sabah özetinde de görürsün |

Onay, derleme, koşu ve inceleme dördünde de aynıdır. Kütüphanede birden çok projenin ister metni ve testi yan yana durur: verisi karışmaması gereken projelere ayrı klasör ver. Kayıtlarda testin geldiği projenin adı geçer: `PROJECT` satırına başka projenin kaydında görünebilecek bir ad yaz. Klasörü yedekle, dışarı koyma.

## 5. Teknikler: AI'ın hafızası

Teknik, ekibinizin tekrar tekrar kullandığı bir yoldur. Örnek: subscriber paketin son verisini görünce interface'teki `uart_end` sinyalini 1 yapar, test bunu bekler. Bir kez öğretirsin, sonra her oturumda bilir:

1. OpenCode'da kendi cümlenle anlat (Türkçe olabilir), kullanıldığı dosyaları ekle:
   `/learn uart'ta paketin son verisi gelince subscriber'da uart_end'i 1 yapıyoruz, test bunu bekliyor tb/uart_subscriber.svh tests/uart_basic.svh`
   Model kodu okur, o arayüze özel olanı ayırır ve kartı yazar: ne zaman gerekir, nasıl çalışır, hangi yere hangi kod girer, tuzakları neler.
2. Terminalde `tools/technique.sh approve <isim>`: kartı okur, `e` dersin. Onaylamadığın hiçbir şey kullanılmaz.
3. Gereken task'lar bu projede yoksa OpenCode'da `/use-technique <isim> <arayüz>`: eksik parçaları taslak yazar, sen yerine koyup kilitlersin.

Sonrasında bir şey yapman gerekmez:

- AI her oturumda hangi tekniğin hangi durum için olduğunu görür, uyanı açıp uygular. `/tc` onu test case'in `technique` alanına yazar; onaylarken görürsün, elle de yazabilirsin.
- Testin başında `// Technique : <isim>` durur. İnceleme paketi tekniği kimin onayladığını yazar, test onu gerçekten kullanmıyorsa uyarır.
- Kabul ve ret sonuçları karta eklenir: bir testte yapılan hata sonraki teste baştan söylenir.
- Model tekrar edecek başka bir yol görürse kendisi de kart yazar. Bekleyenleri sabah özeti ve `tools/technique.sh` gösterir.

Eski testlerinden topluca çıkarmak için `/scan-old`: en önemli 3 tekniğin kartını da yazar. `LIBRARY` doluysa teknikler bütün projelerinde ortaktır. Teknik yolu gösterir, değer vermez: limit ve beklenen sonuç yine requirement'tan gelir.

## 6. Hangi dosya ne yapar

| Dosya | Ne yapar |
| --- | --- |
| `approve.sh <tc>` | Requirement ile beklenen sonucu gösterir, onayını alır |
| `nightly.sh` | Onaylı test case'leri AI'a yazdırır, denetler, derler, 3 seed koşar. `--rerun <tc>` AI'sız yeniden ölçer, `--dry-run` ön kontrol |
| `check.sh <dosya>` | Yasak yapıları ve İngilizce olmayan metni bulur. `compile.sh`: derler, sadece hata satırlarını basar |
| `packet.sh <tc>` | İnceleme paketini çıkarır (nightly.sh kendisi çağırır) |
| `accept.sh <tc> [dk]`, `reject.sh <tc> <kod> "..." [dk]` | Kararını kaydeder. Açıklamayı İngilizce yaz, kayda giriyor |
| `tools/split_reqs.sh <rs.csv>` | RS'i okur: her requirement `req/<ID>.txt`, bütün satırlar (arayüz ve register tanımları da) `req/rows.tsv`. Sütun adı vermezsen ilk satırları gösterir |
| `tools/split_vp.sh <vp.csv>` | VP'yi okur, RS ile karşılaştırır: `vp/gaps.csv`. Testlerin metni `vp/<test>.txt` |
| `tools/draft.sh`, `yaml_check.sh` | RS'ten YAML. `--not-in-vp`: sadece VP'de olmayanlar, `--review-vp`: VP'deki test requirement'ını gerçekten doğruluyor mu |
| `tools/checker_test.sh "<checker>"` | Checker'ı tek başına sınar: uydurma paketleri ya da erişimleri doğrudan checker'a verir, DUT ve VIP yok. Doğru dizide susmalı, tek şeyi bozuk dizide hata vermeli. Listeyi `/test-checker` çıkarır, sen onaylarsın |
| `tools/lock.sh`, `independent.sh`, `official_run.sh` | Checker kilidi (scoreboard ve subscriber önce sınamayı geçmeli), bağımsız review kaydı, resmi koşu |
| `tools/req_log.sh` | Hangi log hangi requirement'ı kontrol etmiş: `log/req_log.csv`. `tools/req_log.sh <Req ID>` ekranda gösterir, `tools/req_log.sh <klasör>` eski regresyonunun log'larını okur |
| `tools/req_ids.sh <dosya>` | Mevcut checker'ın mesajlarına requirement ID'sini yazar (bölüm 2, madde 7) |
| `tools/triage.sh` | Kalan testleri ilk hatasına göre gruplar, `tools/triage.sh <klasör>` başka koşuların log'larını. `decide G1 rtl "..."` bulduğun sebebi saklar |
| `tools/trace.sh`, `weekly.sh` | Trace matrisi, VP'ye eklenecek satırlar (`vp/update.csv`), haftalık ölçüm |
| `tools/lang_check.sh [klasör]` | Kanıtta, testbench'te ya da log'da kalan Türkçeyi satırıyla gösterir. Argümansız: hepsi |
| `tools/vip.sh` | VIP dokümanlarını ve kaynaklarını aranabilir yapar: `index`, `find <kelime>`, `class <sınıf>`. Aynı aramayı elle sen de yapabilirsin |
| `tools/library.sh` | Projeler arası hafıza (bölüm 4): argümansız içindekiler, `show`, `compare` (`req/library.csv`), `import`, `remember`, `keep`, `rename` |
| `tools/technique.sh` | AI'ın bildiği teknikler (bölüm 5): argümansız liste ve onay bekleyenler, `approve`, `show`, `edit`, `forget` |
| `tools/scan_vip.sh` | VIP klasöründen transaction sınıflarını, zaman fonksiyonlarını ve zaman birimini çıkarır. Sadece okur |
| `tb/dv_common/base_packet_subscriber.svh` | Sabit paket: içerik, periyot, ilk paket, paket süresi. Projede sadece `setup()` yazılır |
| `tb/dv_common/packet_watchdog.svh` | Hiç gelmeyen paketi yakalar, mevcut subscriber'a da eklenir |
| `.opencode/` | 4 agent, 25 komut (hazır promptlar), `uvm-test` skill'i ve tekniklerin kopyası |
| `tr/rehber.md` | İçeride yapılacaklar sırayla, öneriler, 25 promptun metni |
| `tr/gunluk_kontrol_listesi.md` | Günlük akış, 1 sayfa |
| `prompt/tc_template.yaml` | Test case şablonu: alanlar, kim doldurur, biçim kuralları |
| `prompt/technique_template.md` | Teknik kartının biçimi ve dolu bir örnek (paketin son verisini bekleme) |
| `prompt/convert_template.sh` | Düzeni farklı CSV'yi çeviren script'in şablonu, `/csv-script` bunu kullanır |
| `prompt/example_tc.yaml`, `docs/sample_review_packet.md` | Örnek test case ve doldurulmuş inceleme paketi |

## 7. SVN

```bash
svn propset svn:ignore -F - . <<< $'build\ncode_drafts\nopencode.json\nvip_text\ntr'   # tr'yi depoya koyacaksan \ntr kısmını çıkar
svn add --depth empty log && svn propset svn:ignore '*' log    # klasör girer, içindekiler girmez
svn propset svn:ignore generated_list.svh tests                # nightly.sh sürekli yeniden yazar
svn propset svn:needs-lock '*' <kilitli checker dosyaları>     # çalışma kopyasında salt okunur olur
# günlük commit
svn add --force -q tc tests reviews req vp checker_locks.csv checker_tests
[ -f fail_decisions.csv ] && svn add --force -q fail_decisions.csv
[ -d techniques ] && svn add --force -q techniques              # LIBRARY boşsa teknikler burada durur
svn add --force -q log/accepted.csv log/independent_review.csv log/rejected.csv   # karar kayıtları
svn status | awk '/^!/ { print $2 }' | xargs -r svn rm -q
svn commit -m "tc_demo_001_01: REQ-DEMO-001 accepted"
```

Commit mesajları da kayıttır, İngilizce yaz.
`tr/` klasörünü başka bir makineye taşımazsan dil denetimi orada sadece Türkçe harfleri yakalar, kelime listesi (`tr/words.txt`) olmadan "deger", "beklenen" gibi kelimeleri kaçırır.
Resmi koşunun kanıtı `official/` altına yazılır, kendi arşiv kuralına göre sakla.
Gece koşusu için ayrı bir çalışma kopyası kullan: `nightly.sh` test listesini ve derleme klasörünü değiştirir, gündüz işinle çakışır.

## 8. Deneme projesi

`example_project/` uydurma bir zamanlayıcıdır. Gerçek projeden önce akışı bununla dene:

```bash
cp -r example_project ~/trial && bash tools/install.sh ~/trial && cd ~/trial
cp opencode.example.json opencode.json && vi opencode.json
tools/split_reqs.sh rs.csv ID Text
tools/split_vp.sh vp.csv Test Requirement      # VP'de bilerek hata var: eksik requirement, yanlış ID, eski metin
./approve.sh tc_demo_001_01 && ./nightly.sh
```

`tc_demo_001_02` bilerek hatalıdır: fail analizi ve ret akışını denemek için. `REQ-DEMO-005` bilerek belirsizdir: `/req-review` için.
`tc_demo_003_01`, `tc_demo_004_01` ve `tc_demo_006_01` checker bekler:

```bash
tools/lock.sh "sva a_irq" "trial" tb/demo_sva.sv
tools/checker_test.sh "scoreboard timer_sb"      # liste hazır: oku, onayla, checker tek başına sınanır
tools/checker_test.sh "subscriber status_sub"
tools/lock.sh "scoreboard timer_sb" "trial" tb/demo_env.svh
tools/lock.sh "subscriber status_sub" "trial" tb/demo_env.svh
```

## 9. Ne denendi, ne denenmedi

| Denendi | Denenmedi |
| --- | --- |
| Script'ler: sahte log ve sahte modelle 437 kontrol (bash 4.4, 5.1 ve 5.2; gawk 4.1, 5.1 ve 5.2, mawk, busybox awk). Rocky Linux 8 ve 9 yaşındaki grep, sed, find ve coreutils ile de aynı sonuç | Senin Makefile'ın, Questa 2020.1 ve 2025, gerçek Questa log'u |
| CSV okuma: 144 uydurma dosya Python'un okuyucusuyla karşılaştırıldı; 68 farklı ID yazımı (aralık, kısaltma, yazım hatası); 3000 requirement ve 6000 VP satırı | Senin RS ve VP dosyaların |
| SV dosyaları ve örnek testler: UVM 2020 ile gerçek simülasyon (Verilator), UVM 1.1d ve 1.2 ile hatasız derleme (slang) | QVIP bağlantısı, bash 4.2 ve 4.3, Rocky Linux'un kendisi |
| Checker sınaması, gerçek simülasyonla: örnek projenin scoreboard'u ve subscriber'ı 8 durumun 8'ini geçti. Bilerek bozduğum üç subscriber kaldı (üst limit geniş; maskelenmiş byte ve unutulmuş süre; yanlış sabit) | QVIP'nin kendi transaction'ını alan checker |
| Mevcut checker'a Req ID ekleme (`req_ids.sh`): iki açık kaynak UVM testbench'inin 1.062 dosyasında 3.919 mesaj, gerçek bir ayrıştırıcıyla karşılaştırma: mesajlar ve sayaç dışında kod aynı kaldı. 35 mesajlık, farklı yazım biçimlerinden oluşan bir sınıf 625 girdi kombinasyonuyla simüle edildi: hatalar ve çalışan satırlar aynı | Senin checker'ların |
| Fail gruplama: 880'er sebepli iki uydurma set, etiketsiz mesajlar. Hiçbir grupta iki farklı sebep çıkmadı. Script'ten sonra yazdığım sette 34 sebep önce birden çok gruba bölündü, düzeltince hiçbiri | Senin regresyon log'ların |
| Paket subscriber'ı: 29 durum (geç, erken, bozuk, eksik, fazla, hiç gelmeyen, reset ortasında, yanlış zaman birimi...) | Uzun periyotlu gerçek trafik |
| `vip.sh`: UVM 1.2'nin HTML referansına 25 soru (24'ünde doğru sayfa ilk üçte), 3 PDF kılavuz (140 sayfa), uydurma bir kılavuzun 9 farklı HTML düzeni (kayıp cümle yok, 108 aramanın hepsinde doğru sayfa ilk sırada), Doxygen ve Javadoc sınıf referansları | QVIP'nin gerçek dokümanları |
| Kütüphane: geliştirirken kullanmadığım 37 uydurma isterin 34'ünü doğru sınıfa koydu (kalan 3'ü benzerdi, yeni dedi); tek işareti, değeri ya da kelimesi farklı 25 çiftin hiçbirine yanlışlıkla aynı demedi; 500 ister, 2000 metne karşı 4-26 saniye. Üç proje art arda gerçek simülasyonla: üçüncünün testleri modele sorulmadan kütüphaneden geldi ve geçti | Senin projelerinin gerçek isterleri |
| Teknikler: paketin son verisini bekleme tekniği gerçek simülasyonda (6 bekleyişin 6'sı son byte ile aynı anda bitti, paketin ortasında reset olsa da; hiç gelmeyen paket hata verdi). Bu teknikle iki test, test case'ten kabule kadar: gerçek OpenCode 2.6.7, elle yazılmış model cevabı, gerçek simülasyon | DeepSeek'in doğru tekniği seçmesi, senin kodundan çıkacak kartlar |
| `scan_vip.sh`: UVM kütüphanesinin 328 sınıfı üzerinde gerçek bir ayrıştırıcıyla (slang) karşılaştırma | Gerçek VIP klasörü, şifreli dosyalar |
| Agent izinleri ve komutlar: gerçek OpenCode 2.6.7, sahte model sunucusu. Tarayıcıda OpenChamber 2.12.1 ile de | DeepSeek'in bu promptlara vereceği cevabın kalitesi |
| Dil denetimi: 425 bin satır açık kaynak SystemVerilog'da yanlış alarm yok | Senin projendeki register ve sinyal isimleri (Türkçe olan varsa `settings.sh` içinde `LANG_ALLOW`) |
| `VM_SSH` yolu: Linux'tan Linux'a gerçek SSH ile | `VM_SSH` yolu Windows'tan (WSL gerekir), `example_project/Makefile` içindeki Questa hedefleri |
DV_END_OF_FILE
put 'tr/library_words.tsv' 5e9f2e081fcfc3c8f364577721ae82c259944ea75d53a9546232b74517eed9cb <<'DV_END_OF_FILE'
number	iki üç dört beş altı yedi sekiz dokuz
unit	sn saniye milisaniye mikrosaniye nanosaniye bayt çevrim
common	ve ile bir bu olarak için veya ya da olan
key	değil hariç sadece yalnızca önce sonra az fazla yükselen düşen yüksek düşük ilk son aktif pasif açık kapalı
pointer	tablo Tablo bölüm Bölüm şekil Şekil doküman Doküman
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
put 'tr/rehber.md' 32277b9cdd07d1732458e13aa33a348d909de2fdaa4408975438504495658c67 <<'DV_END_OF_FILE'
# DV otomasyonu: içeride yapılacaklar ve hazır promptlar

30 Aralık 2026

Paket uydurma bir projede, elle yazılmış model cevaplarıyla baştan sona çalıştı; DeepSeek’in kendisiyle denenmedi. Senin projene bağlanması için şirket içinde 17 iş var. İç bilgi isteyen her işin promptu pakette OpenCode komutu olarak hazır, metinleri bu dosyanın ikinci yarısında.

## Ne ne yapar

1. `tools/split_reqs.sh`, `split_vp.sh`: RS ve VP’yi okur, aradaki farkları listeler (vp/gaps.csv)
2. `tools/draft.sh`: AI test case taslağını RS’ten yazar, VP yol gösterir
3. `approve.sh`: Beklenen sonucu requirement’la karşılaştırır, onaylarsın
4. `nightly.sh`: gece, hepsini sırayla çalıştırır
   - AI testi yazar: Sadece o test dosyasını yazabilir, RTL’i göremez
   - Script ölçer: Yasakları ve dili denetler, derler, 3 seed koşar
   - `packet.sh`: Kanıtı inceleme paketinde toplar (reviews/)
5. `accept.sh`: Paketi okur, 4 maddeyi işaretler, kabul edersin
6. `tools/independent.sh`: Testi onaylamamış başka biri inceler, kaydı tutulur
7. `tools/official_run.sh`: Bitenleri baseline’da koşar, kanıtı saklar (official/)

- Checker kilitli değilse bekler: tc/waiting_checker. Checker’ı yazar, dener, tools/lock.sh ile kilitlersin.
- Geçmezse ya da reddedersen: tc/fail, tc/not_compiled, tc/missing, tc/forbidden. /analyze-fail sebepleri sıralar, reject.sh sebebine göre AI’a ya da taslağa geri gönderir. İkinci rette testi elle yazarsın.

Test case’in durumu, içinde durduğu `tc/` klasörüdür: `ls tc/review` incelemeni bekleyenleri gösterir. OpenCode’daki 25 hazır komutun ne yaptığı bu dosyanın ikinci yarısında.

### Diğer script’ler

| Dosya | Ne yapar |
| --- | --- |
| `settings.sh` | Projeye özel her şey burada: derleme komutu, klasörler, seed’ler, limitler |
| `check.sh` | Testte `force`, backdoor, hiyerarşik erişim gibi yasakları ve Türkçe metni arar |
| `compile.sh` | Derler, sadece hata satırlarını basar. Test yazan AI’ın çalıştırabildiği tek komut |
| `tools/yaml_check.sh` | Test case’in alanlarını, requirement metnini, VP’deki testini ve dilini denetler |
| `tools/checker_test.sh` | Checker’ı kilitlemeden önce tek başına sınar: doğru pakette susuyor mu, bozuk pakette hata veriyor mu |
| `tools/lock.sh` | Sınamayı geçen checker’ı kilitler. Kilitli dosya değişirse gece koşusu başlamaz |
| `tools/lang_check.sh` | Testbench’te, log’da ve kayıtlarda kalan Türkçeyi bulur |
| `tools/fail_digest.sh` | Kalan testin hatasını, log’unu ve kodunu tek çıktıda toplar, `/analyze-fail` bunu kullanır |
| `tools/triage.sh` | Kalan testleri ilk hatalarına göre gruplar, bulduğun sebebi saklar |
| `tools/req_log.sh` | Hangi log hangi requirement’ı kontrol etmiş, tek listede toplar (`log/req_log.csv`) |
| `tools/req_ids.sh` | Mevcut checker’ın mesajlarına Req ID yazar, koşullarına dokunmaz |
| `tools/vip.sh` | VIP dokümanlarını ve kaynaklarını AI’ın arayabileceği hale getirir, aramayı da yapar |
| `tools/library.sh` | Projeler arası test hafızası: kabul ettiğin testleri isterleriyle saklar, yeni isteri oradakilerle karşılaştırır |
| `tools/technique.sh` | AI’ın teknik hafızası: yazdığı kartı denetler, sen onaylayınca her oturuma açar |
| `tools/scan_vip.sh` | VIP sınıflarını, zaman fonksiyonlarını ve zaman birimini listeler |
| `tools/scan_old.sh` | Eski testlerin envanterini çıkarır |
| `tools/trace.sh` | VP’ye eklenecek satırları (`vp/update.csv`) ve bütün matrisi çıkarır: requirement, VP, test case, test, sonuç (`log/trace.csv`) |
| `tools/weekly.sh` | Haftalık ret oranını, ret sebeplerini ve test başına süreyi yazar |
| `tools/setup.sh` | Paketi projeye kurar ya da günceller. Sonra ayarları tek tek sorar: model, klasörler, komutlar, deneme derlemesi |
| `tools/install.sh` | `setup.sh` kurulumu buna yaptırır. `--permissions` ile RTL klasörlerini AI’a kapatır, VIP klasörlerini okumaya açar |

### AI’ın dört rolü

Komutlar doğru rolü kendisi seçer. `settings.sh` içindeki `RTL_DIRS` klasörlerini hiçbiri okuyamaz.

| Rol | Ne yapar | Nereye yazabilir |
| --- | --- | --- |
| `analyst` | Requirement’tan test case taslağı ve checker için sınama listesi çıkarır, belirsiz yerleri soru olarak yazar | `tc/draft/`, `checker_tests/draft/` |
| `test-writer` | Onaylı test case’ten testi yazar ve derler | `tests/generated/` |
| `auditor` | Şüpheli yerleri satır numarasıyla listeler, karar vermez | Hiçbir yere |
| `drafter` | Wrapper, adapter ve checker taslağı yazar, mevcut teste eksik requirement’ı ekler. Tekrar kullanılacak bir yol görürse teknik kartı yazar. Sen düzeltip yerine koyarsın | `code_drafts/` |

### AI neyi nereden biliyor

Model projeni ve VIP’ni kendiliğinden bilmez. Her komut, o işe gereken bilgiyi dosyalardan alıp önüne koyar:

| Bilgi | Nereden gelir |
| --- | --- |
| Ne test edilecek | RS’teki metin (`req/<ID>.txt`) ve VP’deki test (`vp/<test>.txt`), komut ikisini de ekler |
| Test neyi çağırabilir | `prompt/tasks.svh` ve `prompt/constants.svh` |
| Test nasıl yazılır | `tests/examples/` altındaki temiz örnekler ve `uvm-test` skill’i |
| Projede VIP nasıl kullanılıyor | Komuta verdiğin çalışan dosyalar: env, sequence, subscriber |
| VIP’nin kendisi | `VIP_DIRS` klasörlerindeki doküman, kaynak ve örnekler. `drafter` ve `auditor` işine göre kendisi arar |
| Daha önce benzeri yapıldı mı | Kütüphane. Karşılaştırmayı script yapar, kabul edilmiş testi şablon olarak ekler |
| Ekibiniz bunu nasıl yapıyor | Teknikler. Hangisinin ne zaman gerektiğini her oturumda görür, uyanı açıp uygular |
| RTL | Göremez. Beklenen değer RS’ten çıkmalı |

VIP’yi bir kez gösterirsin:

1. `settings.sh` içindeki `VIP_DIRS` satırına doküman, kaynak ve örnek klasörlerini yaz. Bütün kurulumu veriyorsan `VIP_ONLY` ile kullandığın protokolleri seç (ör. `axi4 uart common`).
2. `tools/install.sh --permissions` klasörleri okumaya açar. `VIP_DIRS` içinde RTL varsa açmaz.
3. `tools/vip.sh index` HTML, PDF ve metinleri `vip_text/` altına çevirir, kaynaklardaki isimleri listeler. Bir bilgi hem HTML’de hem PDF’te varsa aramada HTML önce gelir. VIP sürümü değişince tekrarla.

Sonrasında merak ettiğini `/vip <soru>` ile sorarsın. `/write-wrapper`, `/write-adapter` ve diğer taslak komutları gerektiğinde kendileri arar, `/analyze-fail` VIP hatasının ne demek olduğuna bakar. Güvenme sırası: projede çalışan kod, kurulu VIP’nin kaynağı, doküman.

Modelden her ismin yanına dosya ve satırı ya da sayfayı yazması, bulamadığını `NOT FOUND` diye listelemesi isteniyor. Yanında kaynak olmayan isme güvenme.

HTML için bir şey kurman gerekmez, PDF için `pdftotext` gerekir (paketin adı `poppler-utils`). Taranmış PDF ve içeriği tarayıcıda JavaScript ile yüklenen HTML okunamaz, script adını yazar. `vip_text/` firma dokümanının kopyasıdır: SVN’e koyma, dışarı çıkarma.

### Tekrar eden arayüzler: kütüphane

Model iki oturum arasında hiçbir şey hatırlamaz. Hafıza bu yüzden bütün projelerinin gördüğü ortak bir klasör: kabul ettiğin her test, isteriyle birlikte oraya yazılır. Yeni projenin RS’i okununca script her isteri oradakilerle kelime kelime karşılaştırır ve arayüzün hangi versiyon olduğunu söyler, ör. `bu i2c_3 versiyonu`.

| Yeni ister | Ne olur |
| --- | --- |
| Aynı metin | En az 2 başka yerde kabul edildiyse ve çevresindeki tanımlar da aynıysa test case ve test modele sorulmadan gelir. Değilse model onları şablon alır |
| Değerleri farklı | Model kabul edilmiş testi şablon alır, farkları liste halinde görür (`100 -> 400 khz`). Eski projeden kalan değer uyarı verir |
| Benzer | Aynısı. Anlamı ters çevirebilecek kelimeler (`input`, `before`, `not`) ayrıca işaretlenir |
| NEW | Benzeri yok, model kendi yolunu dener. Koda `// Library   : NEW, not like any requirement seen before` yazılır, modelin kendi seçtiği yerlerde `// OWN SOLUTION:` satırı olur. İnceleme paketi ve sabah özeti de uyarır |

Onayın, koşu ve inceleme dördünde de aynı kalır. Kurulumu bir kez:

1. `settings.sh` içinde `LIBRARY` satırına ortak klasörü, `PROJECT` satırına projenin adını yaz.
2. Eski projeleri tanıt, RS ve VP’nin CSV’si yeter: `tools/library.sh import PROJE_A rs.csv "<ID sütunu>" "<metin sütunu>" vp.csv "<test sütunu>" "<requirement sütunu>"`. I2C’nin 4-5 versiyonu böylece ilk günden bilinir.
3. `tools/library.sh show i2c` versiyonların farkını gösterir. `rename i2c_2 i2c_smbus` kendi adını verir, `keep i2c_smbus <subscriber dosyası>` o versiyonun subscriber’ını saklar, `/write-subscriber` onu şablon alır.

Kütüphanede birkaç projenin ister metni ve testi yan yana durur. Verisi karışmaması gereken projelere ayrı klasör ver. Kayıtlarda testin geldiği projenin adı geçer: `PROJECT` satırına başka projenin kaydında görünebilecek bir ad yaz.

### Teknikler: AI’ın hafızası

Teknik, ekibinizin tekrar tekrar kullandığı bir yoldur. Örnek: subscriber paketin son verisini görünce interface’teki `uart_end` sinyalini 1 yapar, test bunu bekler. Bir kez öğretirsin, AI sonra her oturumda bilir:

1. OpenCode’da kendi cümlenle anlat, kullanıldığı dosyaları ekle: `/learn uart'ta paketin son verisi gelince subscriber'da uart_end'i 1 yapıyoruz, test bunu bekliyor <subscriber dosyası> <test dosyası>`. Model kodu okur ve kartı yazar: ne zaman gerekir, nasıl çalışır, hangi yere hangi kod girer, tuzakları neler.
2. Terminalde `tools/technique.sh approve <isim>`: kartı okur, `e` dersin. Onaylamadığın hiçbir şey kullanılmaz.
3. Gereken task’lar projede yoksa `/use-technique <isim> <arayüz>` eksik parçaları taslak yazar, sen yerine koyup kilitlersin.

Sonrası kendiliğinden:

| Ne zaman | Ne olur |
| --- | --- |
| Test case taslağı çıkarken | `/tc` uyan tekniği `technique` alanına yazar, onaylarken görürsün. Elle de yazabilirsin |
| Gece test yazılırken | Model tekniği koduyla ve tuzaklarıyla alır. Testin başında `// Technique : packet-end-flag` durur |
| İncelerken | Paket tekniği kimin onayladığını yazar, test onu gerçekten kullanmıyorsa uyarır |
| Kabul ya da ret verince | Sonuç karta eklenir: bir testte yapılan hata sonraki teste baştan söylenir |
| AI yeni bir yol görünce | Kartı kendisi yazar. Onay bekleyenleri sabah özeti ve `tools/technique.sh` gösterir |

Bu örneğin dolu kartı pakette duruyor: `prompt/technique_template.md`. En kolay düşülen tuzak, beklemeden önce sinyali temizlememek: bir önceki paketten 1 kalır ve test hiç beklemeden geçer.

`LIBRARY` doluysa teknikler bütün projelerinde ortaktır. Eski testlerinden toplu çıkarmak için `/scan-old` en önemli 3 tekniğin kartını da yazar. Teknik yolu gösterir, değer vermez: limit ve beklenen sonuç yine requirement’tan gelir.

### Testbench ortak katmanı

Her arayüzün subscriber’ını ya da scoreboard’unu yine siz yazarsınız, ortak katman (`tb/dv_common/`) onların yerine geçmez. İki sebeple var: script, testin gerçekten kontrol yaptığını log’daki sayıdan anlar; AI da testi, VIP’yi bilmeden hazır task’larla yazar.

| Dosya | Ne yapar | Gerekli mi |
| --- | --- | --- |
| `dv_counter.svh` | Her requirement’ın kaç kez kontrol edildiğini log’a yazar. “Geçti” kararı bu sayıya ve UVM özetine bakar | Evet |
| `req_macros.svh` | Mevcut checker’ın mesajına Req ID koyar, geçen ve kalan kontrolleri sayar | Mevcut checker’larda. Satırları `tools/req_ids.sh` yazar |
| `dv_test_api.svh` | Testin çağırdığı hazır task’lar: `bus_write`, `check_reg`, `check_irq`, `wait_checks` | Evet. AI testi sadece bunlarla yazar |
| `generated_base_test.template.svh` | Wrapper: o task’ları senin VIP’ne bağlayan tek yer | Evet. Proje başına bir kez sen doldurursun |
| `packet_watchdog.svh` | Hiç gelmeyen paketi yakalar. Paket gelmezse `write()` çağrılmaz, subscriber hata veremez | Paket gönderen arayüzlerde, birkaç satır |
| `dv_checker_test.svh` | Checker’a uydurma paket ve erişim verir, DUT devrede olmaz | Evet. Kilitten önceki sınama bununla yapılır |
| `base_packet_subscriber.svh` | Sabit paketin içeriğini, periyodunu ve süresini kontrol eder, projede sadece `setup()` yazılır | Hayır. Yeni subscriber yazarken kolaylık |
| `base_scoreboard.svh` | Beklenenle geleni karşılaştırır, projede sadece `predict()` yazılır | Hayır. Yeni scoreboard yazarken kolaylık |
| `dv_adapter.svh` | VIP’nin transaction’ını ortak tipe çevirir | Sadece bu son iki hazır sınıfı kullanırsan |

Çalışan bir subscriber’a gereken satırları `/adapt-subscriber <dosya> <REQ...>` ekler. Örneği mevcut subscriber bölümünde.

## Hangi log neyi kontrol etmiş

Her kontrol satırı requirement ID’siyle başlar. Log’un başında hangi requirement için koştuğu, sonunda neyi kaç kez kontrol ettiği yazar. `##` ile başlayan satırları script ekler, geri kalanı simülasyonun çıktısıdır.

```text
## Test case   : tc_demo_006_01
## Requirements: REQ-DEMO-006
UVM_INFO  ... [DV_SB] [REQ-DEMO-001] PASS timer_sb: dir=BUS_READ addr=0x4 data=0x8034 resp=RESP_OK
UVM_ERROR ... [DV_PACKET] [REQ-DEMO-006] FAIL status_sub: period expected=1.900..2.100us actual=2.110us
## Result      : FAIL (UVM_ERROR=1)
##   checked: REQ-DEMO-006 by status_sub, 62 check(s), 1 failed
##   checked: REQ-DEMO-001 by timer_sb, 100 check(s), 0 failed (not the subject of this test case)
```

`log/req_log.csv` bütün log’ları tek tabloda toplar ve her gece yenilenir: requirement, log, test, seed, checker, kontrol sayısı, kalan, log’daki satır. Hiçbir log’da kontrol edilmeyen requirement `NO LOG` diye görünür. Resmi koşunun listesi log’larının yanında durur.

- `tools/req_log.sh REQ-DEMO-006`: bu requirement’ı kontrol eden log’lar
- `tools/req_log.sh tc_demo_006_01`: bu testin kontrol ettiği requirement’lar
- `tools/req_log.sh <log klasörü>`: eski regresyonunun log’ları. Sayı satırı olmayan log’da ID geçen mesajları sayar

### Mevcut checker’larda Req ID

Mesajında `get_full_name()` olan ama Req ID olmayan checker’a ID’leri script yazar. Model sadece hangi mesajın hangi requirement’a ait olduğunu önerir, kararı sen verirsin. Koşul, limit ve beklenen değer aynen kalır.

1. OpenCode’da `/add-req-ids <dosya> <REQ...>`. ID’leri bilmiyorsan boş bırak, script RS’ten en yakınlarını bulur.
2. Terminalde `tools/req_ids.sh <dosya>`. Her kontrolü requirement metninin altında gösterir, onaylarsan mesajları değiştirir.
3. Bir kez: kendi base test’inin `report_phase`’ine `dv_common_pkg::dv_counter::report();` satırını ekle. Sayılar log’un sonuna böyle yazılır.

```systemverilog
// before
if (t.data !== exp) `uvm_error(get_full_name(), "wrong data")
// after
if (t.data !== exp) `req_error("REQ-DEMO-006", get_full_name(), "wrong data") else `req_passed("REQ-DEMO-006")
```

Geçtiğinde hiç mesaj basmayan checker’ın kaç kontrol yaptığı da böylece log’da görünür.

## Dil: kanıt İngilizce, ekran Türkçe

Script’lerin, testbench ortak katmanının ve AI’ın dosyaya yazdığı her şey İngilizce. Türkçe iki yerde var: ekranda sana çıkan mesajlar ve `tr/` klasörü.

| Nerede | Dil |
| --- | --- |
| Log, test kodu, testbench ortak katmanı | İngilizce |
| Test case, inceleme paketi, ret, kabul ve kilit kayıtları, resmi koşu | İngilizce |
| Klasör, dosya ve komut isimleri, promptlar | İngilizce |
| Terminal mesajları, sabah özeti (`tr/ozet.txt`) | Türkçe |
| OpenCode’da modelin sana verdiği cevap | Türkçe |

- İçinde Türkçe yorum ya da mesaj olan test simülasyona girmez. `reject.sh`, `lock.sh` ve inceleme paketi notlarını sen de İngilizce yaz, script Türkçesini kabul etmez.
- Türkçe harf kullanmadan yazılanı da yakalar (“deger”, “beklenen”). Kişi adları serbest. Türkçe register ya da sinyal adınız varsa `settings.sh` içinde `LANG_ALLOW` satırına ekle.
- Mevcut testbench’in ve eski testlerin de log’a yazıyor. `tools/lang_check.sh tb tests` kalan Türkçeyi dosya ve satır numarasıyla gösterir. Çevirmeden kilitleme.
- Requirement metni ve VP’deki test adları kelimesi kelimesine kopyalanır. Türkçelerse kanıtta da Türkçe kalırlar, `split_reqs.sh` kaç satır olduğunu yazar.
- `tr/` klasörünü SVN’e koymak zorunda değilsin ama makinende kalsın: denetimin kelime listesi orada. `UI_LANG='en'` yaparsan ekran mesajları da İngilizce olur.

## İçeride yapılacaklar, sırayla

| # | İş | Nasıl | Bitti sayılır |
| --- | --- | --- | --- |
| 1 | Paketi VM’de dene | `bash selftest/run.sh` | Son satırda “0 FAILED” yazıyor |
| 2 | OpenCode V2’yi VM’e kur, DeepSeek’e bağla | Aşağıdaki OpenCode bölümü | `opencode run --standalone "merhaba"` cevap veriyor |
| 3 | Projeye kur, ayarla | `bash ~/dv_automation/tools/setup.sh <proje klasörü>`, sorduklarına cevap ver | Klasör listesini okudun, sonda `PROVA TAMAM` yazdı |
| 4 | RS ve VP’yi okut, farklara bak | `/csv-columns rs.csv vp.csv`, sonra verdiği satır ve komutlar | `vp/gaps.csv` satırlarına baktın |
| 5 | Ayarları bul, VIP’yi göster | `/find-settings`, sonra `tools/setup.sh --apply` ve `tools/vip.sh index` | `[VERIFY]` satırlarının hepsi kontrol edildi, `tools/vip.sh find <kelime>` sayfa buluyor |
| 6 | Eski projeleri kütüphaneye al | `LIBRARY` ve `PROJECT` satırları, sonra eski proje başına bir `tools/library.sh import` | `tools/library.sh` I2C’nin bütün versiyonlarını listeliyor |
| 7 | Register haritasını çıkar | `/reg-map <register dokümanı>` | Register sayısı dokümanla aynı, dosya `prompt/constants.svh` oldu |
| 8 | Eski testleri tara | `/scan-old <klasör>` | Örnek adayları ve eksik task listesi çıktı |
| 9 | Testbench’teki Türkçe mesajları çevir | `tools/lang_check.sh tb` | “Türkçe metin yok” yazdı |
| 10 | QVIP wrapper’ını yaz | `/write-wrapper <çalışan eski dosyalar>` | Yaz-oku denemesi dalgada doğru, `lock.sh common` yapıldı |
| 11 | Mevcut checker’ların mesajlarına Req ID ekle | `/add-req-ids <dosya>`, sonra `tools/req_ids.sh <dosya>` | `tools/req_log.sh <log klasörü>` o log’lardaki requirement’ları listeliyor |
| 12 | Adapter, subscriber ve scoreboard’u yaz | `/write-adapter`, `/adapt-subscriber` ya da `/write-subscriber`, `/write-predict`, sonra `/test-checker` | Checker sınaması geçti, eski bir testte karşılaştırma sayısı 0’dan büyük, kilitlendi |
| 13 | Örnek testleri hazırla | `/make-example <eski test> <Req ID>` | `tests/examples` altında farklı türde 3-5 temiz test var |
| 14 | Tekniklerinizi öğret | `/learn <nasıl yaptığınız> <dosyalar>`, sonra `tools/technique.sh approve` | `tools/technique.sh` hepsini gösteriyor |
| 15 | Prova yap | `./nightly.sh --dry-run` | `PROVA TAMAM` yazdı |
| 16 | Test case’leri (YAML) çıkar | “RS ve VP’den YAML’a” bölümü | Pilot için 3 onaylı test case var |
| 17 | Pilot, gündüz | `./nightly.sh tc_a tc_b tc_c` | Eski elle yazılmış testle sonuç aynı ya da farkın sebebi belli |

`setup.sh` çoğu cevabı kendisi bulur, Enter yeter. Tek istisna klasör listesi, onu okumadan geçme: “Testbench” altında kalan bir tasarım klasörünü AI okuyabilir.

`setup.sh` komutunu testlerinin çalıştığı terminalde başlat, projeyi çeken komuttan sonra. Makefile’ın istediği bir değişken ya da dosya eksikse prova adını söyler ve klasörünü sorar (örneğin VIP’lerin durduğu yer); eksik yolları kendisi bulup `paths.mk` dosyasına yazar. Prova bir kez geçince terminalin değişkenleri `.dv_env` dosyasında saklanır; sonra başka terminalde, gece ve OpenChamber’da da derlenir. Bu iki dosyayı SVN’e koyma.

Script’lerin komutu Questa’nın penceresini açmamalı, yoksa gece her testte birinin kapatmasını bekler. `setup.sh` Makefile’daki hedeflere bakar, sadece derleyeni ve penceresiz koşanı kendisi önerir.

Sanal makinede ana bilgisayarın diskinde de en az 20 GB boş yer bırak. VM’in disk dosyası orada büyür; o disk dolunca VM durur, açık dosyalar bozulabilir.

Paketi güncellemek için `git -C ~/dv_automation pull`, sonra 3. satırdaki komutu tekrar çalıştır. Ayarların ve kendi değiştirdiğin dosyalar kalır, gerisi yenilenir.

Pilot temizse geceye 10 test bırak (`NIGHT_LIMIT` zaten 10).

## RS ve VP’den YAML’a

Beklenen sonuç sadece RS’ten çıkar. VP testin adımlarını ve adını verir ama eksik ya da hatalı olabilir: ikisi çelişirse RS geçerli sayılır, fark sana soru olarak yazılır. Metinleri model değil script taşır.

CSV’lerin içeriğini sadece içerideki script ve DeepSeek görür. `opencode.json` dış modele ya da paylaşıma açıksa script’ler durur, hiçbir metin göndermez.

```bash
# 1. Excel'de iki listeyi de "CSV UTF-8" olarak kaydet (rs.csv, vp.csv), proje klasörüne koy
# 2. OpenCode'da: /csv-columns rs.csv vp.csv     -> settings.sh satırını ve aşağıdaki iki komutu verir
tools/split_reqs.sh rs.csv "ID" "Text"           # requirement'lar -> req/<ID>.txt, tanım satırları -> req/rows.tsv
tools/split_vp.sh vp.csv "Test" "Requirement"    # VP'yi RS ile karşılaştırır -> vp/gaps.csv

# 3. Test yazmadan önce sorunları topla (ikisi de gece bırakılabilir)
tools/draft.sh --review-reqs                     # belirsiz requirement'lar -> log/req_review.csv
tools/draft.sh --review-vp                       # VP'deki test requirement'ı gerçekten doğruluyor mu -> vp/review.csv

# 4. Taslak çıkar
tools/draft.sh --not-in-vp                       # önce VP'de olmayanlar
tools/draft.sh --limit 10                        # sonra test case'i olmayan ilk 10 requirement

# 5. Denetle ve onayla
tools/yaml_check.sh                              # eksik alan, değişmiş metin, VP'de olmayan test adı, dil
./approve.sh tc_demo_003_01                      # requirement ile beklenen sonucu yan yana gösterir

# 6. VP'yi tamamla
tools/trace.sh                                   # VP'ye eklenecek satırlar -> vp/update.csv
```

| `vp/gaps.csv` satırı | Ne demek | Ne yaparsın |
| --- | --- | --- |
| `NOT IN VP` | RS’te var, VP’de yok | `draft.sh` test case’i RS’ten çıkarır. Mevcut teste eklemek istersen `/extend-test` |
| `NOT IN RS` | VP’deki ID RS’te yok | ID’yi VP’de düzelt, benzeri varsa script önerir |
| `TEXT DIFFERS` | VP’deki requirement metni RS’tekinden farklı | VP’yi düzelt, test de eski değeri ölçüyor olabilir |
| `NOT READ` | Hücredeki ID tam okunamadı | VP’de ID’leri tam yaz |
| `NO REQUIREMENT` | Testin altında requirement yok | VP’ye ekle, satır test değilse geç |
| `WRITTEN DIFFERENTLY`, `EXPANDED` | Script ID’yi düzeltti ya da “001..005” gibi bir aralığı açtı | Bir kez göz at |

- Model her çağrıda tek requirement görür. Yanında RS’teki ilgili tanım satırları ve VP’deki testin metni olur.
- Test case, RS’in başka bir satırından değer kullanırsa (ör. register adresi) satırı `RS row 14` diye gösterir. Metnini script kopyalar; o satır RS’te değişirse etkilenen test case’i yazar.
- `vp_test` alanı test case’i VP’deki teste bağlar. Hiçbiri uymazsa `NEW <ad>` olur.
- Açık sorularda `VP DIFFERENCE` görürsen RS’e bak, VP’yi düzelt, alanı boşalt, sonra onayla.
- 4 ile 5 arasında her taslak için OpenCode’da `/tc-audit <tc>` çalıştır: dayanağı olmayan beklenen sonucu gösterir.
- Analiz ya da inspection ile doğrulanan requirement’ları `settings.sh` içindeki `NO_TEST` ayırır. Satırını `/csv-columns` verir.
- RS ya da VP güncellenince aynı komutu yeni dosyayla çalıştır. Değişen requirement’ları ve etkilenen test case’leri yazar.
- Listenin düzeni çok farklıysa (X’li matris, test adı sadece başlık satırında) `/csv-script <dosya>` çevirici script’i içerideki AI’a yazdırır. CSV’yi modele elle düzelttirme, metni değiştirebilir.
- YAML’ı kendi script’in üretecekse şablon `prompt/tc_template.yaml`. Çıkanı `tools/yaml_check.sh` ile denetle: metin RS ile aynı mı, VP’de o test var mı.

## Sabit paket gönderen arayüzler

VIP’nin paketi yakalayıp subscriber’ın içeriği ve süreyi kontrol etmesi doğru yapı, değişmiyor. Zayıf yeri şu: `write()` sadece paket gelince çağrılır. Paket hiç gelmezse hiçbir kontrol çalışmaz ve test geçer. Kodunuzu görmedim; aşağıdakilerden hangilerinin sizde olduğunu `/adapt-subscriber` söyler.

| Açık | Pakette karşılığı |
| --- | --- |
| Paket hiç gelmiyor ya da yarıda kesiliyor | `packet_watchdog` süre dolunca hata verir |
| Kuyrukta beklenen paket kalıyor ya da fazla paket geliyor | İkisi de hata |
| Veride X var, karşılaştırma `!=` ile yapılmış: hata kaçabiliyor | Karşılaştırma `!==` ile |
| VIP’nin zaman birimi sizinkinden farklı: süreler 1000 kat yanlış | Birim adapter’da bir kez yazılır, yanlışsa ilk pakette test durur |
| Test bir paket görüp bitiyor, periyot hiç ölçülmüyor | Periyodu ölçmeyen test geçmiş sayılmaz |

Çalışan projede birinci yolu, yeni projede ikinciyi seç.

### 1. Mevcut subscriber kalsın

`/adapt-subscriber <dosya> <REQ...>` açıkları satır numarasıyla yazar, eksik satırları ekler ve mesajları İngilizceye çevirir. Eklenenler şuna benzer:

```systemverilog
// build_phase: longest first packet, period, packet duration (plain numbers in microseconds)
watchdog = packet_watchdog::type_id::create("watchdog", this);
watchdog.configure_us("REQ-DEMO-006", get_name(), 2.1, 2.1, 0.2);

// first line of write()
watchdog.packet_seen();

// write(): the message names the requirement and the check is counted
if (!content_ok) `req_error("REQ-DEMO-006", get_full_name(), "wrong content") else `req_passed("REQ-DEMO-006")

// check_phase
if (expected_q.size() != 0) `req_error("REQ-DEMO-006", get_full_name(), "an expected packet never came")
```

Eski testler reset’i kendileri veriyorsa reset bitince `watchdog.activate()` çağır. Unutursan ve paket de gelmezse test sonunda hata alırsın.

### 2. Yeni subscriber

Önce `/write-adapter <vip klasörü> <dosya>`, sonra `/write-subscriber <ad> <REQ...>`. Karşılaştırma, periyot, reset ve sayma ortak sınıfta. Projede sadece bu yazılır:

```systemverilog
virtual function void setup();
  word_t packet[$];
  packet = {32'hA5, 32'h01, 32'h3C, 32'hE2};
  add_packet("REQ-DEMO-006", packet);
  period_us("REQ-DEMO-006", 1.9, 2.1);        // from the start of one packet to the start of the next
  first_packet_us("REQ-DEMO-006", 2.1);       // from the end of reset to the start of the first packet
  duration_us("REQ-DEMO-007", 0.0, 0.2);      // from the start to the end of the packet
endfunction
```

Enable bitiyle açılan arayüz, aynı hatta farklı periyotlu paketler ve sayaç gibi değişen alanlar da destekleniyor, nasıl yapılacağı `base_packet_subscriber.svh` dosyasının başında yazıyor.

### VIP klasörü

`tools/scan_vip.sh <vip klasörü> <subscriber dosyası>` kullandığınız VIP sınıflarının alanlarını, baş ve son fonksiyonlarını, zaman birimini ve bağlı olduğu port’u listeler. `/write-adapter` bunu kendisi çalıştırır. Şifreli dosyayı açamaz, şifreli olduğunu yazar.

QVIP’nin port’u transaction’ı kendi tipinde değil `mvc_sequence_item_base` tipinde yayınlayabiliyor ([AXI QVIP örneği](https://verificationacademy.com/forums/t/how-do-i-connect-my-analysis-export-in-my-scoreboard-to-the-trans-ap-analysis-port-in-the-axi-qvip-agent/30645)). Adapter bu yüzden `$cast` kullanır, tutmazsa testi durdurur.

## Checker’ı kilitlemeden önce sına

Hiçbir hatayı fark etmeyen checker bütün testleri geçirir. Bu yüzden kilitten önce checker’a doğrudan uydurma paketler ya da bus erişimleri verilir, DUT ve VIP devrede olmaz. Requirement’a uyan dizide susmalı, tek şeyi bozuk dizide hata vermeli.

1. OpenCode’da `/test-checker status_sub REQ-DEMO-006 REQ-DEMO-007`: model sınama listesini sadece requirement metninden çıkarır, checker’ın kodunu göremez.
2. Terminalde `tools/checker_test.sh "subscriber status_sub"`: listeyi requirement’ın yanında gösterir, onaylarsın. Sonrasında model yok, testi script yazar, derler ve koşar.
3. `tools/lock.sh`: sınamayı geçen dosyayı kilitler. Dosya sonradan değişirse yeniden sınanır.

```text
case: period just above the upper limit
req: REQ-DEMO-006
expect: error
why: 2 us +5 % is 2.1 us
packet: A5 01 3C E2 | after 2.09 us | lasts 0.15 us
packet: A5 01 3C E2 | after 2.11 us | lasts 0.15 us
```

Script limitleri metinden kendisi de hesaplar, bir limitin içi ve dışı denenmemişse uyarır. Bilerek bozduğum üç subscriber’ın üçü de bu sınamada kaldı: birinin üst limiti geniş, birinin byte’ı maskelenmiş ve süresi unutulmuş, birinin sabiti yanlıştı.

- VIP’nin kendi transaction’ını alan checker için bir kez küçük bir sınıf yazarsın (`CHECKER_BASE`). Nasıl olduğu `tb/dv_common/dv_checker_test.svh` dosyasının başında yazıyor.
- Tek başına sınanamayan checker’ı `tools/lock.sh --untested "<checker>" "<neden>" <dosya>` ile kilitlersin. Sınanmadığı kayda ve inceleme paketine yazılır.

## Kalan testler sebebe göre gruplu

Sabah özetinin sonunda kalan testler ilk hatalarına göre gruplanır: tek sebepten kalan on teste on kez bakmazsın. Mesajda etiket gerekmez, UVM her satıra dosyayı ve component’in tam adını zaten yazar. Sadece `UVM_ERROR`, `UVM_FATAL` ve simülatör hataları sayılır.

```text
G1: 4 test, 11 koşu | uvm_test_top.env.i2c_sub (i2c_sub.svh)
    period is 2.31 us, limit 2.10 us
    testler: tc_i2c_003_01 tc_i2c_003_02 tc_i2c_007_01 tc_i2c_009_01
    buna bak: tc_i2c_003_01 seed 2, log/tc_i2c_003_01/seed_2.log
```

- `tools/triage.sh decide G1 rtl "SCL divider is wrong, DR-12"`: bulduğun sebebi saklar. Aynı hata tekrar gelince yanında çıkar, testi geçirmez.
- `tools/triage.sh <log klasörü>`: eski regresyonunun log’larını da gruplar, bir hazırlık istemez.

## OpenCode VM’in içinde dursun

VM’in içine al: derleme, dosyalar ve izinler aynı makinede olur, SSH ve paylaşımlı klasör derdi kalmaz. Tek şart VM’in DeepSeek sunucusuna erişmesi. Erişemiyorsa dışarıda bırak, proje klasörünü iki taraftan da görünür yap ve `settings.sh` içindeki `VM_SSH` satırını doldur. O durumda OpenCode’u WSL içinde çalıştır, script’ler bash ister. SSH yolunu Linux’tan Linux’a denedim, Windows’tan denemedim.

VM’in Linux sürümü eski olsa da OpenCode çalışmalı: 2.6.7 sürümü [RHEL 7 çekirdeği ve glibc 2.17 ile yetinen](https://bun.sh/docs/installation) Bun 1.4.4 ile derlenmiş. RHEL 7’de denemedim, `opencode --version` cevap veriyorsa sorun yok.

Rocky Linux için ayrı bir ayar yok. Eksik olabilecek paketler: `sudo dnf install subversion tmux unzip poppler-utils`. Script’ler Rocky 8 ve 9 ile aynı yaştaki bash, gawk ve GNU araçlarıyla 437 kontrolün hepsini geçti; Rocky’nin kendisinde denemedim.

```bash
# İnternetli makinede: tek dosyalık program, yaklaşık 130 MB
npm pack @opencode/cli-linux-x64

# VM'de
tar xzf opencode-cli-linux-x64-*.tgz && mkdir -p ~/bin && cp package/bin/opencode ~/bin/
~/bin/opencode --version          # 2.x olmalı
curl http://MODEL-SUNUCUSU:8000/v1/models
```

Model ayarını `tools/setup.sh` yapar: VM’deki OpenCode ayarında bir model sunucusu varsa onu bulup `opencode.json` dosyasına yazar, yoksa adresini ve model adını sorar. Elle yazacaksan örneği `opencode.example.json`.

Dış modelleri ve paylaşımı kapatan satırları silme. Script’ler modele metin göndermeden önce bu dosyaya bakar: o satırlar yoksa ya da sunucunun adresi iç ağ adresi değilse (10.x, 172.16-31.x, 192.168.x) durur. Kendi sunucun başka bir adresteyse adını `settings.sh` içinde `MODEL_HOST` satırına yaz.

OpenCode 2.6.7 ile sahte bir model sunucusu kurup şunları denedim:

| Davranış | Pakette ne yaptım | Sana düşen |
| --- | --- | --- |
| V2, proje dışındaki klasörlere [varsayılan olarak izin veriyor](https://opencode.ai/docs/migrate-v1/) | Agent’larda her şey kapalı başlıyor, tek tek açılıyor | Yeni agent yazarsan ilk satır `"*"` için `deny` olsun |
| `read` yasağı `grep` aracını kapsamıyor: RTL okuması kapalıyken grep, RTL satırını gösterdi | Hiçbir agent’ta grep yok | `RTL_DIRS` değişirse `tools/install.sh --permissions` |
| İzin, dosyanın kendisine değil yoluna bakıyor: denemede kapalı bir RTL dosyası, projedeki bir link üzerinden okundu | RTL’e giden linkler de kapatılıyor, liste her AI çağrısından önce yenileniyor | RTL’in kopyasını başka klasöre koyarsan `RTL_DIRS` satırına ekle |
| Yıldızlı shell izni (`tools/x.sh *` gibi) çıktı yönlendirmeyi engellemiyor: denemede model RTL dosyasının üstüne yazdı | Shell izni dört komutla sınırlı: `./compile.sh`, `tools/vip.sh find`, `tools/vip.sh class` ve `tools/technique.sh where`. İçinde `>` ya da `<` olan komut ayrıca yasak. 45 kaçış denemesinin hepsi reddedildi | Yıldızlı izin eklersen o iki yasak satırını da ekle |
| `opencode run "/tc ..."` komutu açmıyor, metni tam yetkili `build` agent’ına yolluyor | Toplu işleri script açıp doğru agent’a veriyor | Eğik çizgili komutları sadece arayüzde kullan |
| Shell aracı 2 dakikada komutu arka plana atıyor | Agent, derlemeyi 10 dakika süreyle çağırıyor | Bir şey yok |
| V1, `permissions` listesini değil `permission` alanını kullanıyor | `nightly.sh` V1 görürse başlamıyor | VM’e V2 kur |
| SVN projesinde [`/undo` dosyayı geri getirmiyor](https://opencode.ai/docs/snapshots/), Git istiyor | - | Altyapı promptlarından önce commit et |
| Politika yokken dış sağlayıcıların modelleri de listeleniyor | `opencode.example.json` sadece yerel modele izin veriyor, paylaşımı kapatıyor. Script’ler bunu denetliyor | Aynı `policies` bloğunu VM’de `/etc/opencode/opencode.json` dosyasına koy, [proje ayarı bunu ezemez](https://opencode.ai/docs/policies/) |
| Açılışta `models.opencode.ai` adresine bağlanmayı deniyor | Engelliyken sorunsuz çalıştı | VM internete açıksa bilgi güvenliğine sor |

### OpenChamber

OpenChamber, OpenCode’un tarayıcıdaki arayüzü. Projedeki komutları, rolleri ve izinleri aynen kullanır. 2.12.1 sürümüyle denedim: komutlar `/` listesinde çıkıyor ve doğru role gidiyor, arkasından yazdığın mesaj da aynı rolde kalıyor.

Bir kez ayarla:

1. Settings > About: OpenCode sürümü 2.x olmalı. OpenChamber kendi içindeki OpenCode’u kullanabilir, terminaldeki `opencode --version` onu göstermez.
2. Settings > General > OpenChamber Tools: hepsini kapat. Açıkken her istekte modele yaklaşık 5.700 karakter fazladan talimat gidiyor, sistem promptu iki katına çıkıyor.
3. `OPENCHAMBER_ENTERPRISE_MODE=1 openchamber` diye başlat: tünel, relay ve ağdan erişim kapanır.
4. `opencode.json` içinde `"default_agent": "drafter"` olsun (örnek dosyada var). Yoksa komutsuz yazdığın mesaj, RTL’i okuyup her dosyayı değiştirebilen `build` rolüne gider.

Kullanırken:

- Sohbeti projenin içinde aç. Proje seçilmeyen sohbette projenin `opencode.json` dosyası geçerli değil: denemede varsayılan model internetteki bir modeldi.
- Onay, kabul, ret ve kilit komutlarını terminalde sen ver. Script’ler bunları modelin kabuğunda çalıştırmaz.
- OpenChamber’ın kendi terminali de olur. Sunucu ortak bir hesapla çalışıyorsa olmaz: kayda o hesabın adı geçer.
- Gece koşusu yine `nightly.sh`. OpenChamber’ın zamanlanmış görevleri testi ölçmez.

## Süreci iyileştirmek için öneriler

En çok kazandıran en üstte.

1. **Önce requirement’ı temizle, sonra test yaz.** Belirsiz requirement, sana R1-R3 reti olarak geri döner. `draft.sh --review-reqs` bütün listeyi bir gecede tarar, soruları tek seferde gönderirsin. DAL A/B’de sınır ve anormal koşulların requirement olarak yazılması zaten bekleniyor ([AC 20-152A](https://www.faa.gov/documentLibrary/media/Advisory_Circular/AC_20-152A.pdf), CD-8).
2. **Basit register testlerini AI’a tek tek yazdırma.** Reset değerini, okuma-yazmayı ve bitleri bütün register’lar için tek test dolaşabilir. RAL olan projede UVM’in hazır sequence’lerini kullan: `uvm_reg_hw_reset_seq`, `uvm_reg_bit_bash_seq`. RAL olmayan projede `tests/examples/example_register_table.svh` var: register başına bir satır eklersin, karışan adresleri de yakalar. AI’ın yazdığı testler RAL’a bağlı değil, iki tür projede de aynı kalır.
3. **Darboğaz incelemeye kayacak, ona göre ayarla.** Yazmak ucuzlayınca `review` klasörü birikir. `QUEUE_LIMIT` (15) dolunca gece yeni test yazılmaz. Başlangıçta günde 6-8 paketten fazlasını inceleme, gerçek sayıyı `weekly.sh` ile bul.
4. **Script’lerin de birer doğrulama aracı.** “Geçti” kararını artık `nightly.sh` veriyor. Çıktısı bağımsız değerlendirilmeyen doğrulama aracı, [DAL A/B’de kalifikasyon gerektirebilir](https://semiengineering.com/what-you-need-to-know-about-qualifying-tools-for-do-254-programs). İki yol var: resmi koşuda bağımsız kişi her log’un UVM özetine kendisi bakar, ya da `selftest/run.sh` kalifikasyon testine genişletilir. Hangisi olacağını pilottan önce sertifikasyon sorumlunla kararlaştır (AC 20-152A, CD-10).
5. **AI kullanımını plana yaz.** AI taslak yazar, onay ve kabul sende, bağımsız review başka kişide. İnceleme paketi her testi yazan modeli ve skill sürümünü kaydediyor, denetimde bunu gösterirsin.
6. **Coverage’ı resmi koşuya ekle.** Geçen test neyin denendiğini gösterir, neyin hiç denenmediğini göstermez. DAL A/B’de elemental analysis için code coverage kullanıyorsan kriterleri planda tanımlı olmalı (CD-9). Gece koşusuna koyma, akışı yavaşlatır.
7. **Questa 2025 geçişini pilotla aynı anda yapma.** [2024.3 sürüm notuna](https://cdrdv2.intel.com/v1/dl/getContent/848210) göre 2025.1’de RHEL 7 desteğinin kalkacağı yazıyor, lisans için de `SALT_LICENSE_SERVER` öneriliyor. Önce VM’in işletim sistemini ve QVIP sürümünün uyumunu kontrol et. Geçerken `official_run.sh` komutunu iki sürümde aynı seed’lerle çalıştırıp `results.csv` dosyalarını karşılaştır: geçti/kaldı aynı olmalı, rastgele değerler farklı çıkabilir.
8. **Gece için ayrı çalışma kopyası kullan.** `nightly.sh` test listesini ve derleme klasörünü değiştirir, gündüz işinle çakışır.

## Hata enjeksiyonu çıkınca kalan risk

Kalan risk şu: check çalışır ama yanlış şeyi ölçer, kimse fark etmez. Bunu en güçlü yakalayan adım hata enjeksiyonuydu. Paket bir kısmını başka yolla kapatıyor:

- 0 karşılaştırma yapan, başka requirement’ı ölçen, onayladığın checker’ı hiç çalıştırmayan ya da periyot gibi ayarlı bir ölçümü hiç yapmayan test geçmiş sayılmıyor.
- Koşula bağlı check, Req ID’siz check ve rastgele değer kullanmayan test, paketin başında uyarı olarak çıkıyor.

Subscriber ve scoreboard’da bunu kilitten önceki sınama kapatıyor: checker’a bilerek bozuk paket ve erişim verilir, hepsini yakalamalı. Testin kendi `check_*` satırları ve SVA bu sınamaya girmez. Şüphelendiğin testte beklenen değeri bir kez bilerek yanlış ver, test kalmalı.

R7 kodu, paketteki 7. bölüm ve listedeki “enjekte edilen hata yakalandı” maddesi bu yüzden yok.

## Kaynaklar

- OpenCode V2 dokümanı: [izinler](https://opencode.ai/docs/permissions/), [agent’lar](https://opencode.ai/docs/agents/), [komutlar](https://opencode.ai/docs/commands/), [skill’ler](https://opencode.ai/docs/skills/), [V1’den geçiş](https://opencode.ai/docs/migrate-v1/), [politikalar](https://opencode.ai/docs/policies/), [snapshot](https://opencode.ai/docs/snapshots/), [sağlayıcılar](https://opencode.ai/docs/providers/)
- FAA [AC 20-152A](https://www.faa.gov/documentLibrary/media/Advisory_Circular/AC_20-152A.pdf): CD-6, CD-8, CD-9, CD-10
- DO-254 araç değerlendirmesi: [Semiconductor Engineering](https://semiengineering.com/what-you-need-to-know-about-qualifying-tools-for-do-254-programs)
- Questa [2024.3 sürüm notu](https://cdrdv2.intel.com/v1/dl/getContent/848210) (Intel FPGA Edition)
- QVIP port tipi: [Verification Academy](https://verificationacademy.com/forums/t/how-do-i-connect-my-analysis-export-in-my-scoreboard-to-the-trans-ap-analysis-port-in-the-axi-qvip-agent/30645)

# Promptlar

Prompt yazmana gerek yok: hepsi pakette OpenCode komutu. Proje klasöründe `opencode` aç, `/new` ile temiz oturum başlat, komutu yaz. Doğru agent’ı ve izinlerini komut kendisi seçer. Promptlar İngilizce, çünkü yazdıkları dosyalar İngilizce olmalı; model sana cevabı Türkçe verir.

| Komut | Ne zaman | Ne çıkar |
| --- | --- | --- |
| `/csv-columns <rs.csv> <vp.csv>` | CSV’leri çıkarınca, bir kez | Sütunlar ve listeleri okutan komutlar |
| `/csv-script <dosya> <düzeni>` | Listenin düzeni farklıysa ya da çevirici hata yaptıysa | `code_drafts/` altında çevirici script |
| `/vp-review <VP testi>` | VP okunduktan sonra | VP testinin doğrulamadığı ya da farklı yazdığı yerler |
| `/extend-test <test dosyası> <REQ...>` | VP’de olmayan requirement’ı mevcut teste eklerken | Testin genişletilmiş kopyası, VP’ye yazılacak satır |
| `/req-review <REQ>` | YAML’dan önce | Belirsiz yerler ve sorulacak soru |
| `/tc <REQ>` | Requirement temizse | `tc/draft/` altında YAML |
| `/tc-audit <tc>` | Onaydan önce | Dayanaksız ve eksik satırlar |
| `/find-settings` | Kurulumda bir kez | `settings.sh` için satırlar |
| `/reg-map <dosya>` | Kurulumda, register dokümanı değişince | `code_drafts/constants.svh` |
| `/scan-old <klasör>` | Kurulumda bir kez | Eski test envanteri, örnek adayları, en önemli 3 tekniğin kartı |
| `/vip <soru>` | VIP’yle ilgili soru olunca | Cevap, doküman sayfası ve kaynak satırıyla |
| `/write-wrapper <dosyalar>` | Kurulumda bir kez | `code_drafts/generated_base_test.svh` |
| `/write-adapter <vip klasörü> <dosya>` | Arayüz başına bir kez | `code_drafts/` altında adapter |
| `/make-example <eski test> <REQ>` | Test türü başına bir kez | `code_drafts/example_<konu>.svh` |
| `/learn <nasıl yaptığınız> <dosyalar>` | AI’a bir yolunuzu öğretirken | `code_drafts/techniques/` altında teknik kartı |
| `/use-technique <isim> <arayüz> <dosyalar>` | Tekniğin task’ları projede yoksa | Eksik parçalar, her birinin gireceği dosya ve satırla |
| `/adapt-subscriber <dosya> <REQ...>` | Mevcut subscriber’ı bağlarken | Açık listesi ve düzeltilmiş taslak |
| `/add-req-ids <dosya> <REQ...>` | Mevcut checker’ın log’unda Req ID yoksa | Hangi mesaj hangi requirement’a ait, script’in kullanacağı liste |
| `/write-subscriber <ad> <REQ...>` | Sabit ya da periyodik paket için yeni subscriber gerekince | Paket subscriber’ı taslağı |
| `/write-predict <ad> <REQ...>` | Yeni scoreboard gerekince | `code_drafts/<ad>.svh` |
| `/write-sva <ad> <REQ>` | Süreli requirement’ta | `code_drafts/<ad>.sv` |
| `/test-checker <ad> <REQ...>` | Checker yerine konunca, kilitlemeden önce | `checker_tests/draft/` altında sınama listesi |
| `/analyze-fail <tc>` | Test kalınca | Olası sebepler, kanıtıyla |
| `/write-defect <tc>` | RTL bug’ı kararından sonra | İngilizce defect metni |
| `/summarize-rejects` | Haftada bir | Skill’e eklenecek kural önerisi |

- `code_drafts/` altına yazılan kod taslaktır. Okur, düzeltir, yerine taşır, `tools/lock.sh` ile kilitlersin.
- `/reg-map` için register tablosunu CSV olarak kaydet. Tablo PDF ya da Word’deyse önce Excel’e aktar.
- Aşağıdaki metinlerde `!` ile başlayan satırı OpenCode kendisi çalıştırır ve çıktısını oraya koyar.
- Promptu başka bir DeepSeek arayüzüne yapıştıracaksan `$1`, `$2` ve `$ARGUMENTS` yerine kendi değerini yaz, `!` satırındaki komutun çıktısını kendin yapıştır. Mesajın başına o komutun agent dosyasındaki metni de ekle (`.opencode/agents/`).

## RS ve VP

### /csv-columns

````text
Two lists were exported from Excel or DOORS: the requirement specification (RS: all interfaces and requirements) and the verification procedure (VP: which test covers which requirement). Find out how they are built, so that the scripts can read them. Do not write a file and do not summarize the content.

First rows of the RS, file `$1`:

!`tools/split_reqs.sh "$1"`

First rows of the VP, file `$2`:

!`tools/split_vp.sh "$2"`

The number in square brackets is the number of the column. An empty cell is not shown.

1. RS: which column has the ID of the requirement, which one has its text? If one cell has the ID and then the text, it is the same column twice. If headings and notes have an ID, too, and a column says which rows are requirements, add `"<column>=<value>"` as the last argument, for example `"Type=Requirement"`.
2. `REQ_PATTERN`: a regular expression for `grep -E` that matches every ID you see and nothing else. The value now: `REQ-[A-Za-z0-9_-]+`. Look at the IDs in both lists: do they have the same form?
3. VP: which column has the name of the test, which one has the IDs of the requirements?
4. Layout of the VP:
   - A: one row per requirement, per test or per step. The name of the test is in every row or only in the first one. A cell can hold several IDs, or several tests (one per line).
   - B: the requirement cell is filled only in the first of several rows that have different tests: add `--fill`.
   - C: there is no test column because the whole file is one test: `"=NAME OF THE TEST"` instead of the test column.
   - D: everything else, for example a matrix with X marks, or the name of the test is only in a heading row.
   For the RS: D if the ID and the text are not in the same row.
5. RS: is there a column with the verification method (test, analysis, inspection, review)? If yes, which of the values you see are not a test?

Format of the answer, nothing else:
```
REQ_PATTERN='...'                                          (for settings.sh, only if it is different)
NO_TEST='^<header of the method column>: (<value>|<value>)' (for settings.sh, only if there is such a column)
tools/split_reqs.sh <file> "<ID column>" "<text column>"
tools/split_vp.sh <file> "<test column>" "<requirement column>"
```
Give a column by its name in the header, or by its number if there is no header. For layout D write `SCRIPT NEEDED: /csv-script <file>` instead of the command and say in one sentence why.
If you are not sure about something write one line that starts with "Not sure:". If the rows do not show enough say which rows you need to see.

Answer in Turkish.
````

### /csv-script

```text
The list `$1` was exported from Excel or DOORS and has a layout that `tools/split_reqs.sh` or `tools/split_vp.sh` cannot read directly. Write the script `code_drafts/convert_<name of the list>.sh` that turns it into the simple form below. What I know about the layout, or what is wrong with an earlier version of the script: $2

If `code_drafts/convert_<name of the list>.sh` is there already, read it and correct it instead of starting again.

First rows:

!`tools/split_vp.sh "$1"`

If you need more rows read the file `$1` in parts.

# Simple form
- RS: header `ID;Text;` and then the other columns. One row per requirement. Headings, interface and register definitions and notes stay as rows with an empty ID, in the same order: the requirements refer to them.
- VP: header `Test;Requirement;` and then the other columns, such as the steps and the expected result. One row per test and requirement, or per test and step. The name of the test is in every row.

# How to write it
Read `prompt/convert_template.sh` first. It is a working example for a VP in which the name of the test is only in a heading row. Copy it and change only the part between the two marked lines, and the comment at the top. The reading of the list (quotes, line breaks inside a cell, encoding) is done by `csv_table` there, do not write it again.

# Rules
- Only bash and awk, no Python. The awk part must also run with mawk: no gawk functions such as `gensub` or `match` with 3 arguments.
- Every text is copied word for word. Nothing is shortened, corrected, translated or filled in by guessing.
- No row disappears silently: call `left_out(<reason>)` for each row that is not written.
- Comments and messages are in English.

At the end write: the command that runs the script, the `tools/split_...` command that reads the output, and 3 rows I should compare with the original list by hand.

Answer in Turkish.
```

### /vp-review

```text
Compare one test of the verification procedure (VP) with the requirements that are listed under it. The requirement specification (RS) is the source of truth; the VP can be incomplete or wrong. Do not write a file.

!`tools/draft.sh --show-vp "$ARGUMENTS"`

For EVERY requirement listed under the test:
1. Take the requirement text of the RS apart: condition, value, limit, time, state after reset. A sentence can hold several demands, look at each one.
2. Find the words in the steps and expected results of the VP that create this condition and that measure this result.
3. Compare the numbers, names and units one by one.
4. If the VP has only names and no steps, but files of the existing tests are given at the end, read those files and compare with the code instead. Write `file:line` in place of the words.

Format: one line per requirement, nothing else. Keep the capital words and the | separators.
<result>|<Req ID>|<the words in the VP that verify it, or: not in the VP>|<what is missing or different, one sentence>|<the step or check to add, one sentence>
Result is one of:
- COVERED: every demand of the requirement has a step and a measurable expected result. The last two parts stay empty.
- PARTIAL: some demands have no step or no expected result
- NOT COVERED: the requirement is listed, but no step has to do with it
- DIFFERENT: the VP has another value, time, name or condition than the RS
- NO STEPS: the VP gives only the name of the test and there is no code to look at

A copy of the requirement text in the VP is not a step. "The behavior is checked" without a value is not an expected result. If you are not sure, it is not COVERED.

Answer in Turkish.
```

### /extend-test

````text
The requirements below are in the RS but are not verified by the existing test yet. Add them to the test `$1`: write the extended copy to `code_drafts/` with the same file name. The original file is not changed.

!`tools/draft.sh --show $2`

1. Read `$1` and the base class and helper tasks it uses. See how it writes and reads registers, how it waits, how it checks and how it reports a mismatch.
2. For each requirement decide what to add: condition, stimulus, check. The expected value comes ONLY from the RS text above, never from the RTL, from the existing test or from a value read from the DUT.
3. Put each addition where the state it needs is there, and leave the state behind it as the following steps expect it. If this is not possible, add it at the end, or say that a separate test is better and why.
4. Copy the whole file. Do not change, move or delete an existing line, not even a mistake: list a mistake in the report. Put the new lines between these comments:
```systemverilog
// DV-ADD begin REQ-DEMO-005: <what is verified, one sentence>
// DV-ADD end REQ-DEMO-005
```

Rules:
- Use only tasks, macros, fields and register names that you saw in a file, with `// source: file:line` behind the first use. If something is missing do not make it up, write `NOT FOUND:` in the report.
- Every check gives a message with the Req ID when it fails, in the same way as the existing checks. A check never depends on an `if` that can skip it.
- No force, no backdoor. If a requirement cannot be reached without it, do not write it, say so in the report.
- A part of the requirement that is ambiguous is not filled in by guessing: leave it out and write the question.
- New comments and messages are in English and ASCII.

Report at the end:
1. Table: Req ID | lines added | how it is verified | expected value and the words of the RS it comes from
2. What is not covered and why, and open questions
3. The rows to add to the VP, in English, ready to paste: `<name of the test>;<Req ID>;<steps>;<expected result>`

Answer in Turkish.
````

## Requirement’tan YAML’a

### /req-review

```text
Review the requirement below with the eyes of the engineer who will write its test. Do not write a file, do not suggest corrections.

!`tools/draft.sh --show $1`

Look for the answers to these questions ONLY in the text of the requirement and in the other rows of the RS above. If the answer is in none of them, that is a problem:
1. Is the trigger complete: which signal or register, which value, which mode?
2. Is the expected result measurable: which output, which value?
3. If a time is needed, is it given, with its unit and the moment it starts from? For periodic sending: is there a tolerance, is the period measured from start to start, when does the first one begin?
4. Are the boundary values and the case outside the range defined?
5. Is it clear what happens while the condition is absent or when it goes away?
6. Is the behavior during and after reset clear?
7. Is there a word with two meanings, such as "suitable", "sufficient", "if necessary", "normal", "etc.", "fast"?
8. Does one sentence contain several independent demands?

Skip a question that has nothing to do with the requirement (for example 6 for a text that is not about reset). A detail that does not really prevent writing the test is not a problem.

Format: one line per problem, nothing else. Keep the words PROBLEM and CLEAN and the | separators.
PROBLEM|<Req ID>|<question no>|<the words in the text, or: not in the text>|<a question to the owner of the requirement, one sentence>
If there is no problem:
CLEAN|<Req ID>|||

Answer in Turkish.
```

### /tc

````text
Draft the test cases for the requirement below.

!`tools/draft.sh --show-tc $1`

# Sources
- RS (requirement specification): the only source of the expected result. First comes the text of the requirement. A value that is not in it, but in one of the other RS rows above (register address, bit, message format), may be used: name the row behind it, `(RS row 14)`. A script then copies the text of that row into the file.
- VP (verification procedure): shows how the test is done today. Use its order of steps, setup and names for `stimulus`. The VP can be incomplete or wrong:
  - It says something else than the RS (value, time, condition): follow the RS and write in `open_questions`: `VP DIFFERENCE: the VP says ..., the RS says ...`
  - It leaves out a condition or a limit of the requirement: write a test case for it anyway.
  - The requirement is not in the VP: derive the test cases from the RS alone, just as completely.
  - An expected result that is only in the VP and has no words in the RS is not used. Write it as a question: `ONLY IN THE VP: ...`
- Library (only if there is a part "Library: known from earlier projects?" above): what was accepted for the same or a similar requirement in another project.
  - KNOWN: use the accepted test cases as the template and change what follows from the differences. A value of the old project that is not in this RS must not stay.
  - NEW: there is no template. Work it out your own way, and do not copy a pattern that does not fit.
  - It is no source of the expected result either: every line in `expected` rests on words of this RS.

# Steps
First read `prompt/example_tc.yaml`: this is what a good test case looks like.
1. Take the requirement apart: precondition, trigger, expected behavior, limits (time, value, range). Find the words in the text for each part.
2. Write a question for each part that has no words in the RS or that can be read in two ways.
3. Decide on the test cases. Each test case tries one thing:
   - normal case: the condition is created, the behavior is measured
   - boundary: if the text has a number, range or time, the lower limit, the upper limit and just outside
   - without the condition: if the text says what happens then
   - wrong input: if the text mentions a wrong or undefined case
   Most requirements need 1 to 4 test cases. Do not try the same thing twice.
4. Write each test case to its own file. Use the file names given above in order, do not overwrite an existing file.

# Format of the file: names and order of the fields exactly like this
```yaml
req: $1
req_text: |
  (copy the text of the requirement word for word)
vp_test: '(name of the test in the VP)'
stimulus: |
  1. (which register or input, which value)
  2. (next step)
expected: |
  - (which output or register, which value, within which time)
checker: in_test
example: (the closest of the example tests above, empty if none fits)
technique: ''
open_questions: |
  - (question to the owner of the requirement)
approved_by: ''
approval_date: ''
reject_note: ''
```
If there is no question write `open_questions: ''`. A script adds the field `library`, do not write it.

# The vp_test field
- The requirement is listed under a test in the VP: the name of that test, exactly as it is written above.
- It is not in the VP, but one of the tests there uses the same interface and the same setup: the name of that test. The requirement will be added to it. If the names above are not enough to decide, read the files of 1 or 2 tests.
- No test fits: `'NEW <short name>'`.
- No VP was read: `''`.

# The technique field
A technique is a way this team does a step that comes back. The ones that exist, and when to use them:

!`tools/technique.sh list`

If one fits a step of the stimulus, load the skill `technique-<name>`, write the step so that it can be done that way, and write its name into the field. The person who approves sees it, and the test is written that way. Most test cases need none: then `''`. Never a name that is not in this list.

# The checker field
- `in_test`: a result measured with one read or one event
- `sva <name>`: a time with clock-cycle accuracy, or a rule that holds at every moment
- `scoreboard <name>`: data correctness over many accesses
- `subscriber <name>`: content, period and duration of a constant or periodic packet; order of events.
  Write in the stimulus how many packets to wait for: at least 3, because 3 packets give 2 periods.
If one of the locked checkers fits use its name, otherwise give a short new name.

# Rules
- Everything except `req_text` and the name in `vp_test` is in English, also when the requirement is in another language.
- Every line in `expected` rests on words in the RS. If there are none do not write the line, ask a question.
- Do not use expressions that cannot be measured, such as "works correctly", "as expected", "properly".
- If the unit or the starting moment of a time is not clear, that is an open question.
- If the extra information says DAL A or B and the text does not say what happens outside the range or in an abnormal case, ask that too.
- Do not write anything you think of as "the design probably does it like this".
- Do not use tabs in the file.

When you are done write only the file names, the VP test of each and the number of open questions in each.

Answer in Turkish.
````

### /tc-audit

```text
Compare the drafted test case below with the requirement text in it (`req_text`; lines that start with `[RS row ...]` are other rows of the RS that the test case uses). You did not write this draft, you look for its mistakes. Do not write a file.

!`tools/draft.sh --tc $1`

In this order:
1. For EVERY line in `expected`, quote the words of `req_text` it rests on. If there are no words to quote: UNSUPPORTED. A value that is only in the VP is UNSUPPORTED, too.
2. For EVERY condition, value and time in the requirement, show the line that tries it. If there is none: MISSING.
3. Do the steps in `stimulus` really create the condition? If not: NOT CREATED, and why.
4. A point that is ambiguous in the requirement but is not in `open_questions`: QUESTION.
5. If the field `technique` is filled: load the skill `technique-<name>`. Is this the situation it is for, and does the stimulus have the steps it needs? If not: NOT CREATED, and why.
6. If the VP test is shown at the end: does it say something else than `req_text` (value, time, condition), and is that not in `open_questions`: VP DIFFERENCE.

Format of the answer:
| Type | Where | Quote or what is missing | What to do |
| --- | --- | --- | --- |
Type: SUPPORTED, UNSUPPORTED, MISSING, NOT CREATED, QUESTION, VP DIFFERENCE. The ones with a problem first.
After the table one line: the number of lines with a problem. Do not write a sentence that decides, such as "can be approved".

Answer in Turkish.
```

## Kurulum

### /find-settings

```text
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
```

### /reg-map

````text
Create the file `code_drafts/constants.svh` from the register table in `$1`. Tests take addresses and bits only from this file.

Format:
```systemverilog
// Source: <file>, <version or date of the document, if it is in the file>
localparam addr_t ADDR_CONTROL   = 32'h0;   // RW, reset=0x0
localparam data_t BIT_CONTROL_EN = 32'h1;   // [0]
```

Rules:
- Take the address, bit range, access type and reset value from the table as they are. Do not look at the RTL.
- If the address is base + offset show both in the comment: `// 0x4000 + 0x08`
- Calculate the mask of a field from its bit range: [7:4] -> 32'h0000_00F0.
- If a cell of the table is empty or not readable write the line as a comment: `// NOT FOUND: <register> <field> <what is missing>`
- Names are in capital letters, ASCII, with the same words as in the table.
- If the table is long read it piece by piece and complete the file piece by piece.

When you are done count and report: number of registers in the table, number of ADDR_ lines in the file, registers that use the same address, bit fields that overlap. If the two numbers differ list what is missing.

Answer in Turkish.
````

### /scan-old

```text
Below is the inventory of the old tests, made by a script. The numbers are right, do not count again.

!`tools/scan_old.sh $1`

Write the file `code_drafts/old_test_inventory.md` from this inventory. If you need to be sure read the test file in question, do not read all of them.

1. **Repeated operations.** Group the tasks and sequences that are called most and map them to `prompt/tasks.svh`. Table: old usage | how many times | task that covers it | proposed signature if none does. Propose at most 5 new tasks, each one must occur in at least 5 tests.
2. **Candidates for examples.** 3 to 5 tests without force, backdoor or hierarchical access, shorter than 150 lines, that try a single requirement. They should be of different kinds: register, interrupt, error response, timing, data path, constant packet. Table: test | kind | why it is suitable.
3. **Requirement mapping.** Tests that contain a Req ID. Table: Req ID | old test | file:line. List the tests without a Req ID separately, do not map them by guessing.
4. **Tests with a risk.** Those that use force or backdoor: test | line | what it seems to be used for.
5. **Tests that are not in English.** From the column "lines not in English": test | number of lines.
6. **Techniques.** Ways of doing things that occur in several tests and that a new test would need, too: how a test waits for something the testbench has seen, how the end of a packet is found, how a test and a subscriber work together. For the 3 most important ones that are not among your `technique-...` skills yet write a file as described in your instructions (`code_drafts/techniques/<name>.md`). Table: technique | tests that use it | file:line of the best example.

When you are done write the number of rows in each section and the commands `tools/technique.sh approve <name>` for the new techniques, no other explanation.

Answer in Turkish.
```

### /vip

```text
Question about the VIP: $ARGUMENTS

Documents that were indexed:

!`tools/vip.sh list`

1. Search with `tools/vip.sh find <2 to 4 words>`, in English also if the question is not: use the words that the document or the code would use. If the result does not fit, try the name of a class, a protocol term or another word, at most 6 searches.
2. Open the place that fits best with `read`: about 60 lines, starting 15 lines before the line of the search. The answer is often on the next page: read on if it is not complete.
3. Check it against the installed version: do the class, the fields and the functions really exist in the sources (`tools/vip.sh class <name>`), and is there an example that uses them the same way? If document and source differ, the source counts, write the difference.
4. If this project already uses this part of the VIP, look for the call that works there and compare.

Format of the answer:
- The answer, at most 10 lines
- The shortest code that shows it, if the question is about code. Only names you saw, with `// source: file:line` behind them. A value the project must fill in is written as `<...>`
- Sources: for a PDF its name and page, for HTML the file and the heading, for code file:line
- `NOT FOUND:` what you could not find, and the words you searched for

Do not write a file. Do not answer from memory: names differ between versions of a VIP. If the search finds nothing, say so.

Answer in Turkish.
```

### /write-wrapper

```text
Fill in the prim_* tasks of `tb/dv_common/generated_base_test.template.svh` with the way this project uses its VIP and write the result to `code_drafts/generated_base_test.svh`.

Source code that is known to work: $ARGUMENTS

1. First read the sources and find these. Write each one with `file:line`:
   - the path to the sequencer of the bus master (from the env)
   - the sequence class that makes a single write and a single read, its fields, how it is started
   - where the read data and the bus response are taken from when the sequence has ended
   - how a clock edge is awaited, how reset is applied
   - how the interrupt line is read
2. If one of these is not in the sources above, for example because the project has no single read yet, look it up in the VIP with `tools/vip.sh find`. Mark such a primitive with `// NEW: from the VIP, not used in this project yet`. Do NOT write a primitive that depends on information you could not find, add it to the `NOT FOUND:` list.
3. Write the file. Do not change the signatures.

Rules:
- If the existing code has the call, use it exactly as it works there, do not try to make it cleaner.
- Even if the project has a RAL, reads and writes go directly through the bus sequence, `write()`/`mirror()` are not called: tests stay the same in projects with and without a RAL.
- `resp` is never a constant, it is converted from the response the VIP returns. A response value you do not know becomes RESP_ERR.
- The `data` of a read is the value seen on the bus, not the value of a model or mirror.
- No force, no backdoor, no hierarchical access into the DUT.
- Comments and messages are in English, also if the existing code has them in Turkish.

At the end write: the primitives you filled in and their sources, the NOT FOUND list, and 5 short checks to run by hand that show this file works (for example write, read back, look at it in the waveform).

Answer in Turkish.
```

### /write-adapter

```text
Write the adapter that converts the transaction broadcast by the VIP to the common type: `code_drafts/<class name>.svh`

VIP folder: `$1`
File that uses this transaction today (or the name of the VIP class): `$2`

What a script found in the VIP folder:

!`tools/scan_vip.sh $1 $2`

1. If `$2` is a file read it, then read `tb/dv_common/dv_adapter.svh`, `tb/dv_common/packet_txn.svh` and `tb/dv_common/bus_txn.svh`.
2. Choose the base class: `packet_adapter` for an interface that sends packets or frames, `bus_txn_adapter` for reads and writes with an address.
3. Make the mapping table: target field | field or function of the VIP | conversion | source file:line
   - packet_txn: data, start of the packet, end of the packet, err
   - bus_txn: dir, addr, data, resp
4. Do not use any field or function that is not in the list above or in a file you read. Open the definition of a member you are not sure about with `read`. What a member means (unit of a time, is it the start or the end) is often only in the document: `tools/vip.sh find <class> <member>`. If a row of the table has no source do not write the code, list it as `NOT FOUND:` and stop.
5. Write the adapter: only `convert()`. Add the lines for the env (create, name of the port, connect) as a comment.

Rules:
- For the start and end of the packet use first the functions that the existing file uses today. If several functions look like they do the same, write the difference in the report and ask me which one.
- Do not multiply the time by hand: `p.set_times(<start>, <end>, vip_unit_ps)`. If the unit of the VIP is not 1ns set `vip_unit_ps` in the constructor. Write how you know the unit, if you do not know it write `NOT FOUND: time unit`.
- If the port broadcasts a base class the adapter is built with that base type, `$cast` is done inside, and if the cast fails it gives a `uvm_fatal`. A silent `return` is forbidden.
- All items of the packet are transferred in the order on the line. If a burst does not fit into one `bus_txn` do not silently take the first data item, ask how to handle it.
- Data that contains X is not cleaned. If the VIP field has 2 states (`bit`, `int`, `byte`) the X is already lost, write this in the report.
- Some VIPs broadcast the same object again and again: make a new `create()` in every call, copy the values, do not keep the VIP object.
- Comments and messages in the file are in English.

At the end write: 3 things to look at by hand (are the content, start and end of the first packet in the log the same as in the waveform) and the line to look for in the log: `ADAPTER <name> received=<n> skipped=0`.

Answer in Turkish.
```

### /make-example

```text
Convert the test `$1` to the new structure. Requirement: $2

1. Load the `uvm-test` skill. Read `prompt/tasks.svh`, `prompt/constants.svh`, `req/$2.txt` and the old test.
2. If the old test has force, release, backdoor, `uvm_hdl_*` or hierarchical access into the DUT do not convert it. Write `THIS TEST CANNOT BE AN EXAMPLE`, list the lines and stop.
3. Compare every check of the old test with the requirement text. Table: old line | what it checks | its words in the requirement. Mark a check without words as `DIFFERENCE`, do not correct it yourself.
4. Write the file `code_drafts/example_<topic>.svh` with the skeleton of the skill. The class name is the same as the file name.

Rules:
- Do not add more than the old test does, but do not carry over the WRONG patterns of the skill either.
- If a step cannot be done with the tasks you have write `MISSING: <what is needed>`.
- The model will follow this file: keep it short, on one topic, with comments that explain, in English.

Answer in Turkish.
```

## Teknikler

### /learn

```text
I tell you about a technique: a way we do something in our testbenches or tests that will be needed again. Write it down, so that you know it in every later session. I approve it, then it is in your list of skills.

The technique, in my words (or only files: then find the techniques in them yourself, at most 3, one file each):
$ARGUMENTS

1. Read `prompt/technique_template.md`: the format, and a complete example.
2. Find it in the code. Search the names I use (signals, tasks, classes) with the shell tool: `tools/technique.sh where <name> <name>`. It shows the places in the testbench and in the tests. Read them, about 40 lines around each, and the files I named. Follow the technique from end to end: who finds the event, how it is passed on, who waits for it, who takes it back.
3. If I named no file and the search finds nothing, write it from my words alone, put `// NEW:` above the code, and say so in the report.
4. Is one of your `technique-...` skills already about this? Load it. If it is the same way, write the improved version under the same name instead of a second one.
5. Separate what is always the same from what belongs to this interface. The first is the technique. Names of the interface become `<if>`, addresses, limits and Req IDs become `<...>`.
6. Write the file `code_drafts/techniques/<name>.md`. The most important line is `use when`: the situation in the words of a test case ("the test has to go on when the last data of a packet has arrived"), not the solution ("uart_end"). You will see only this line when you decide whether to open it.
7. Traps: go through these questions and write down what applies. What if the event never comes? What if it is still there from the time before? What if it comes before the test waits for it? What does a reset in the middle do? Does the DUT see the signal? Two writers?
   If our code falls into one of these traps today, describe the way that avoids it, mark that line with `// NEW:` and tell me in the report: `OUR CODE: <file:line>: <what can go wrong>`.
8. The code for the test only calls tasks. What waits for a signal goes into a task of the base test, with an upper limit.

If you are not sure what I mean, ask me at most 2 questions before you write.

Report in Turkish, short: how you understood the technique in 2 or 3 sentences, what you generalized, what you did not find (`NOT FOUND:`), the `OUR CODE:` lines.
The last line is the next step, for the terminal: `tools/technique.sh approve <name>`
```

### /use-technique

```text
Prepare this project for the technique `$1`. For: $2

1. Load the skill `technique-$1`. Read all of it, the traps and the experience, too.
2. Which parts does it have (interface, subscriber, base test, `prompt/tasks.svh`, test)? For each part find the place in this project: read the files I named, search names with the shell tool: `tools/technique.sh where <name>`. If a part is there already, say where and leave it out.
3. Write the missing parts into one file: `code_drafts/$1_<interface>.svh`. In front of each part:
   `// PLACE: <file>, after line <n>: <the text of that line>`
   Use the names of this project instead of `<...>`. Do not copy whole files.
4. The part for `prompt/tasks.svh` is the signature with a comment that says what the task waits for, its upper limit, and that it does not check. Without this line the AI must not call the task.
5. Go through the traps of the technique once more, with the code you have written.

Rules:
- Next to every name of the project or the VIP write where you saw it: `// source: file:line`. If you did not see it, list it as `NOT FOUND:`.
- You do not change the testbench, I put the parts into their places.
- Comments and messages are in English.

Report in Turkish: a table with part | file and line | new or already there. Then what has to be locked again (`tools/lock.sh`), and how I can see in one short simulation that it works: which signal in the waveform, which line in the log.
```

## Checker

### /adapt-subscriber

```text
Examine the file `$1`. Requirements it covers: $2
Do not change this file, write your proposal with the same name below `code_drafts/`.

!`tools/library.sh code $ARGUMENTS`

If there is a checker of another project above, compare it with this one: the gaps in part 2 are probably closed there. If it says NEW for a requirement, say so in your report and mark the part you had to find yourself with `// OWN SOLUTION: <what and why>`.

Read first: `$1`, `req/<ID>.txt` for each requirement, `tb/dv_common/packet_watchdog.svh`, `tb/dv_common/req_macros.svh`.

# 1. What it checks today
Table: line | check | sentence of the requirement it rests on | is the limit the same as in the text
Write `DIFFERENCE` for a value that does not match the text, `UNSUPPORTED` for a check that has no words in the text. List a check that is in the text but not in the file as `MISSING`.

# 2. What it misses
For each item write `YES`, `NO` or `NOT SURE` and the line number. YES: this gap is in this file.
1. If a packet never comes or is cut off, `write()` is not called and no check runs.
2. Expected packets left in the queue at the end of the test are not looked at in `check_phase`.
3. More packets than expected pass silently (a condition like `if (q.size() > 0)`).
4. It returns without an error when `$cast` fails or an unknown packet arrives.
5. The length is not compared: a short or long packet passes if its first items match.
6. Data is compared with `!=` or `==`: with an X the condition `if (a != b)` may not hold and the error is missed. Right is `!==`.
7. The time of the first packet is not checked or has no reference.
8. The queue and the time of the previous packet are not cleared at reset.
9. The unit of the time from the VIP and the unit of the limit can differ.
10. An error is written with `uvm_warning`, `uvm_info` or `$display` instead of `uvm_error`.
11. The number of comparisons is not counted, or the message does not say which requirement was checked.
12. Messages or comments are not in English.

# 3. Code with the fewest changes
If 11 is the only gap, write no code and recommend `/add-req-ids $1`: there a script changes the messages and nothing else.
Close only the gaps you found, do not rewrite comparisons that work. Put `// DV` at the end of every line you add or change.
- Requirement and counting: `` `uvm_error(<id>, <text>) `` of a check becomes `` `req_error("<Req ID>", <id>, <text>) ``. The message of a passed check becomes `` `req_info("<Req ID>", <id>, <text>, <verbosity>) ``. Where a passed check says nothing add `` else `req_passed("<Req ID>") ``. The first line of the file is `` `include "req_macros.svh" ``.
- Packet that never comes: `packet_watchdog`, as described in the comment at its top. Write times as plain numbers in microseconds (`0.2` for 200 ns), not `2.1us`.
- Left over: `uvm_error` in `check_phase` if the queue is not empty.
- Do not change limits and expected values, leave a `DIFFERENCE` to me.
- Translate the messages and comments of the file into English, without changing what they say.

At the end recommend in one sentence: should this file stay, or should a new one be written with `/write-subscriber`, and why. If it is based on `base_packet_subscriber` it can be tested on its own before the lock: `/test-checker <instance name> <Req IDs>`.

Answer in Turkish.
```

### /add-req-ids

```text
The logs of an existing checker do not show which requirement it checks. Fill in the list that says it for each message of the file `$1`. You do not change the checker: a script puts the IDs into the messages after I have approved your list.
Requirements I named, can be empty: $2

!`tools/req_ids.sh --list $ARGUMENTS`

1. Read `$1` completely. Then look at the condition of each message: what is compared with what, and with which value?
2. Look for the requirement that says exactly this. Above are the ones I named, or, if I named none, the ones with the most words in common. If none of them fits, search `req/` with `glob` and `read`.
3. Replace the `?` after the line number:
   - `error`, `fatal`: the ID of the requirement that is violated when this line runs. More than one only if the condition really covers all of them: `42: REQ-DEMO-006 REQ-DEMO-007 | ...`
   - `info`: an ID only if the line runs after a check has passed ("match", "ok"). Messages like "packet received" or "started" get `-`.
   - `warning`: an ID if it is about a requirement, `-` if not.
   - `-` also for errors of the testbench itself: a failed `$cast`, a missing configuration, a randomization that failed.
4. Leave the `?` if you are not sure. An ID in the wrong place is worse than none: the log would say that a requirement was checked that was not.
5. An ID that the list already shows was found next to the message in the file. Check it, too.

Change only what stands between the line number and the first `|`. Do not change the line `sha256`.

Report in Turkish, short:
- each line you left at `?`, with the requirements that come into question and what speaks for each of them
- `DIFFERENCE: line <n>` if a limit or value in the code is not the one of the requirement
- requirements I named for which this file has no check

The last line is the next step, for the terminal: `tools/req_ids.sh $1`
```

### /write-subscriber

```text
Write the draft of the subscriber `$1`: `code_drafts/$1.svh`
Requirements it covers: $2

!`tools/library.sh code $ARGUMENTS`

If there is a checker of another project above, read it first: the same class structure, other values. If it says NEW for a requirement, say so in your report and mark the part you had to find yourself with `// OWN SOLUTION: <what and why>`.

1. Read `req/<ID>.txt` for each requirement, then `tb/dv_common/base_packet_subscriber.svh`.
2. Before you write code make the table, with the words it rests on in every cell:
   Req ID | constant content, in order | field that changes (counter, checksum, time) | period min and max | longest time from start-up to the first packet | duration of the packet min and max | what opens the interface (reset, an enable bit)
3. If the text does not mention a topic at all write `none` and leave that check out. If it mentions it but the value, tolerance, unit or starting moment is not clear do NOT write code: list the questions and stop. If the content is left to another document (ICD, message table) write the name of the document and ask me for those lines.
4. Write the class: its name is `$1_c`, derived from `base_packet_subscriber`, with only `setup()` in it.
   - If other packets flow on the same line add `is_mine()`.
   - If a field changes leave it out of the constant comparison with `add_packet_masked()`; if its rule is in the text check it with `extra_check()`.
5. Add the lines that connect it in the env as a comment. The instance name must be exactly `$1`: the scripts look for this name in the log.

Rules:
- Write the source next to every value: `// REQ-DEMO-006: "with a period of 2 us (+-5%)"`
- Times are plain numbers in microseconds: `0.2` for 200 ns, `50000` for 50 ms. Do not write `2.1us`. If the text gives cycles write where you took the clock period from.
- If there is no tolerance do not assume zero or "a reasonable value", ask.
- The period is measured from the start of one packet to the start of the next. If the text says "gap between packets" or "after the end" that is another measure: do not write it, report it.
- A value from the old subscriber or from a waveform is not a source. If it differs from the text report it as `DIFFERENCE`.
- If the time has an accuracy of a few clock cycles do not check it here, write `NEEDS SVA: <Req ID>`.
- Comments and messages are in English.

At the end write the next steps: move the file to its place, connect it, then test it on its own before the lock: `/test-checker $1 $2`.

Answer in Turkish.
```

### /write-predict

```text
Write the draft of the scoreboard `$1`: `code_drafts/$1.svh`
Requirements it covers: $2

!`tools/library.sh code $ARGUMENTS`

If there is a checker of another project above, read it first: the same class structure, other values. If it says NEW for a requirement, say so in your report and mark the part you had to find yourself with `// OWN SOLUTION: <what and why>`.

1. Read `req/<ID>.txt` for each requirement, then `tb/dv_common/base_scoreboard.svh` and `prompt/constants.svh`.
2. Before you write code make the table:
   Req ID | when which access arrives | what changes in the model | which access and value is expected | value after reset
3. If a cell of the table cannot be filled from the text do NOT write code. List the empty cells as questions to the owner of the requirement and stop.
4. Write the class: its name is `$1_c`, derived from `base_scoreboard`; it has only the variables of the model, `model_reset()` and `predict()`.
5. Add the lines that connect it in the env as a comment. The instance name must be exactly `$1`: the scripts look for this name in the log.

Rules:
- The first argument of `expect_access()` is the Req ID behind that expectation.
- Only a write access and the events in the requirement change the model. Writing data that was read into the model is forbidden: it compares the DUT with itself.
- Do not model behavior with clock-cycle accuracy here (value of a counter, latency of an interrupt), report it as `NEEDS SVA: <Req ID>`.
- For undefined addresses, writes to read-only registers and reserved bits do what the text says. If it does not say it, ask.
- Comments and messages are in English.

At the end write the next steps: move the file to its place, connect it, then test it on its own before the lock: `/test-checker $1 $2`.

Answer in Turkish.
```

### /write-sva

````text
Write the draft of the assertion module `$1`: `code_drafts/$1.sv`

!`tools/draft.sh --show $2`

!`tools/library.sh code $ARGUMENTS`

If there is a checker of another project above, read it first: the same class structure, other values. If it says NEW for a requirement, say so in your report and mark the part you had to find yourself with `// OWN SOLUTION: <what and why>`.

1. Take the sentence about time apart: which clock, the trigger, the moment the time starts, shortest time, longest time, does it hold during reset, what happens if it is triggered again while the trigger lasts.
2. If a part is not in the text do NOT write code, list it as a question and stop.
3. Find the signals you need in the interface files below `tb/` (`file:line`). If you do not find them write `NOT FOUND:`.
4. Write the module: its inputs are only the clock, the reset and the signals it needs.

Pattern (time and signals are an example, write what is in the text):
```systemverilog
module $1 (input logic clk, input logic rst_n, input logic trigger, input logic irq);
  import dv_common_pkg::*;
  property p;
    @(posedge clk) disable iff (!rst_n) $rose(trigger) |-> ##[0:2] irq;
  endproperty
  a_check: assert property (p) else dv_counter::sva_fail("$2", "$1");
  // Count the moment the condition really occurs, a vacuous pass is not counted
  always @(posedge clk) if (rst_n && $rose(trigger)) dv_counter::add("$2", 1'b1, "$1");
endmodule
```

Rules:
- Justify `##[0:N]` or `##[1:N]` with the words in the text.
- Do not count in the pass block of the assertion. Do not change the name in `add()` and `sva_fail()`: the scripts look for `$1` in the log.
- Explain the difference between `|->` and `|=>` in one sentence of the report: write from which cycle it counts.
- Comments and messages are in English.

At the end write: 3 cases to try by hand (must pass, must fail, exactly on the limit) and the line that connects it in the environment.

Answer in Turkish.
````

### /test-checker

```text
Write the list of cases that tests the checker `$1` on its own: `checker_tests/draft/$1.cases`
Requirements it covers: $2

A script gives made-up packets or bus accesses to the checker, without the DUT. A sequence that follows the requirement must stay quiet. The same sequence with one thing wrong must give an error. You write the sequences, I approve them, a script runs them.

!`tools/checker_test.sh --form $ARGUMENTS`

!`tools/library.sh cases $ARGUMENTS`

Method:
1. The list rests on the requirement text alone. You cannot open the checker, and that is on purpose: the list has to find its mistakes.
2. For each requirement write down first what it fixes: content, period, duration, time to the first packet, data that is read back, response.
3. One `quiet` case for each requirement. Use values just inside the limits, not the nominal ones: for 10 ms +/-5 % the packets come after 10.4 ms and after 9.6 ms.
4. One `error` case for each thing of step 2. Copy the quiet case and change exactly one thing:
   - limit: just outside it, 1 % to 5 % beyond. The upper and the lower limit are two cases.
   - constant content: one item is different. One case for the first item, one for an item in the middle, one for the last
   - length: the last item is missing
   - packet that stops coming: `wait:` with 5 times the period instead of the last packet
   - register: another value is read back; an access that has to give an error response gives none
5. If the text gives a limit without a tolerance, or does not give a value at all, do not invent it: leave the case out and ask in your answer.
6. At most 20 cases. `why:` has the words or the calculation the case rests on, in one line.

Rules:
- Names of cases and `why:` are in English. Every time has a unit.
- Do not write approval lines.

Answer in Turkish, short: the number of cases, what you left out and why, open questions. The last line is the next step, for the terminal: `tools/checker_test.sh "<the checker line of the file, for example: subscriber $1>"`
```

## Günlük

### /analyze-fail

```text
The test below failed. Rank the possible causes with their evidence, I will decide.

!`tools/fail_digest.sh $1`

Classes:
- RTL BUG: the condition was created, the check was at the right moment and follows the requirement, the actual value violates the requirement
- TEST ERROR: the condition was not created, wrong address or value, check at the wrong moment
- CHECKER ERROR: the expectation of the checker violates the requirement
- REQUIREMENT PROBLEM: the text can be read in two ways, the test may have taken one and the design the other
- INFRASTRUCTURE: timeout, connection, license, compile

Method:
1. Go back from the first error line: which accesses happened until then, was the condition of the requirement in place at that moment?
2. Derive the expected value again yourself from the requirement text, compare it with the expected value in the test case and in the log.
3. Look at the difference between the seeds: does it fail always or sometimes?
4. If the message comes from the VIP (a protocol error or an assertion of the VIP) look up what it means: `tools/vip.sh find <name or number in the message>` with the shell tool, then read that place in the document. Write the page behind the evidence.
5. If the header of the test names a technique (`// Technique : <name>`), load the skill `technique-<name>` and go through its traps: does the log show one of them?
6. If other tests have the same first error, one cause has to explain all of them. If a person decided on this error before, check whether the evidence of this run fits that decision and say so. Do not take it over: the same message can have another cause.

Format of the answer, the most likely first, at most 3 items:
1. <class> | evidence: <line of the log or the code, as it is> | to tell them apart look at: <which signal in the waveform, which moment, what you must see to confirm this class>

Forbidden: suggesting to change the expected value, to make the time longer, to widen the mask or to remove the check. If you have no evidence write "no evidence".

Last line: the command that stores my decision, filled in for your first item, I will correct it:
`tools/triage.sh decide $1 <rtl|test|checker|requirement|infrastructure> "<cause in one English sentence>"`

Answer in Turkish.
```

### /write-defect

```text
I have decided that the failure below is an RTL bug. Write the text of the defect report. Do not write a file.

!`tools/fail_digest.sh $1`

Format, with these field names:
Title: <which block, in which condition, what is wrong; at most 100 characters>
Req ID:
Expected: <quote from the requirement>
Observed: <value and time in the log, as they are>
Steps to reproduce: <command, test name, seed>
Version: <RTL and testbench revision>
Evidence: <path of the log file>
Impact: <which function is affected according to the requirement; if you do not know "to be determined">

Rules: use only the information above. Do not write a guess of the root cause or a proposed solution. Leave a field you are not sure about as "to be determined".
The text is a record: write it in English.
```

### /summarize-rejects

```text
From the reject records of the last two weeks propose rules that prevent the same mistake from happening again. Do not change a file, I will add the rule.

!`tools/weekly.sh 14`

Reject records (last 60):
!`tail -n 60 log/rejected.csv`

1. Read `.opencode/skills/uvm-test/SKILL.md`.
2. Look at the codes that occur 2 or more times. Read the explanations and find the common root cause. If the same code came from different causes write them separately.
3. If needed look at the old review packets below `log/archive`.

Format of the answer for each cause:
### <code>, <how many times>: <test cases>
Root cause: <one sentence>
Is it already in the skill: <if yes, which rule and why it did not help>
Rule to add (to paste as it is, in English, at most 10 lines, with a WRONG and a RIGHT example)
Can check.sh catch it: <if yes, the grep pattern and the risk of a false alarm; if no, why>

Do not propose a rule for a cause that occurred once. At most 3 rules, the most frequent first. Also name a rule of the skill that is out of date or contradicts another one.

Answer in Turkish.
```
DV_END_OF_FILE
put 'tr/selftest_samples.tsv' 64583ca858051de7e56e5d189a289bf2541287da1fba0f988a1efceedb7b378d <<'DV_END_OF_FILE'
person	Ayşe Yılmaz
req_text	Sayaç 10 çevrimde dolmalıdır.
comment_letters	once değeri yaz
comment_ascii	once degeri yaz, sonra kontrol et
expected	SURE yazmacinda 0x5 okunmali
reject_note	yanlis deger bekleniyor
lock_note	gözden geçirildi
packet_note	dalgada gordum, sorun yok
DV_END_OF_FILE
put 'tr/words.txt' 5ebde84f4d5dce9ea7e4c4943bdb4fac904f98a2e8c3bd046cf4f4091f56ce68 <<'DV_END_OF_FILE'
# Turkish words written without Turkish letters, for the language check (tools/lang_check.sh). One word per line.
# The line that starts with ~ is a pattern for typical word endings (words of 7 letters or more).
~(iyor|uyor|iyordu|uyordu|iyorsa|uyorsa|iyorum|uyorum|acak|ecek|acagi|ecegi|madi|medi|mamis|memis|maliydi|meliydi|malidir|melidir|lari|leri|larin|lerin|lardan|lerden|lara|digi|dugu|diginda|dugunda|ilmis|ulmus|inmis|unmus|masini|mesini|sinda|ligi|lugu|sizdir|ildi|uldu|iniz|larini|masi|ilir|nun|inden|larina|mistir|mesi|larinin|mek|daki|deki|lerine|lerinin|erek|digini|unuz|maz|mektedir|luk|maktadir|misti|lama|ilen|mez|siyla|mesine|undan|lamak|mali|anir|meden|ecegini|mustur|acaktir|inca|suz|meli|dugunu|acagini|ulur|ecektir|lendi|taki|lenir|mustu|diktan|dikten|teki|unca|suyla|inir|unur|inde|lerini|larinda|indan|arak|siz)$
acaba
acacak
acamaz
acarak
acayip
acele
acidan
aciga
acikca
acikcasi
acikladi
aciklamada
aciklamadan
aciklamalar
aciklamalarda
aciklamalik
aciklamanin
aciklamasina
aciklamasinin
aciklamaya
aciklamayi
aciklamayla
aciklandi
aciklar
aciklayici
aciksa
aciktir
acilan
acildi
acildilar
acilen
acilip
acilir
acilis
acilisa
acilisi
acilisin
acilisina
acilisini
acilisinin
acilisla
acilislar
acilislarda
acilisli
acilislik
acilista
acilistan
acilma
acilmadan
acilmak
acilmasin
acilmaya
acilmayi
acilsa
acilsin
acinca
acisi
aciyi
aciyor
aclik
acliktan
acmadan
acmadi
acmak
acmali
acmasi
acmasin
acmaya
acmayi
acmaz
acmis
acsin
actigi
actiginda
actiktan
actilar
actim
actiysa
actiysan
adada
adalet
adamim
adamin
adamla
adamlar
adamsin
adanin
adaptoru
adasi
adaya
adayi
adaylar
adet
adeta
adim
adimi
adinda
adini
adinin
adiyla
adlandirilan
adlar
adlariyla
adres
adrese
adresi
adresin
adresine
adresini
adresinin
adresiyle
adresle
adresler
adreslerde
adreslere
adresli
adreslik
adreste
adresten
aferin
affet
afiyet
afyonkarahisar
agaci
agaclar
agirlik
agirlikli
aglama
agrisi
agustos
agzina
agzini
ahlak
ahlaki
ahsap
aileden
aileler
ailem
ailenin
ailesi
ailesine
ailesini
ailesinin
ailesiyle
aileye
aitler
aittir
ajansi
akademisi
akademisyen
akarken
akciger
akdeniz
akhisar
akilli
akisa
akisi
aklim
aklima
aklimda
aklimdan
aklimi
aklin
aklina
aklinda
aklini
akliniza
akraba
aksam
aksama
aksami
aksamlar
aksine
aksiyon
aktar
aktif
aktor
alacagim
alacagin
alacagiz
alacak
alakali
alakasi
alalim
alanda
alanin
alanina
alaninda
alaninin
alaniyla
alanlar
alanlarda
alarak
alayim
albayrak
albumu
alcak
aldigi
aldigim
aldigimiz
aldigin
aldik
aldilar
aldim
aldin
aleti
aleyhine
alici
alinan
alinana
alinanda
alinandan
alinani
alinanin
alinanina
alinaninda
alinanini
alinaninin
alinaniyla
alinanla
alinanlar
alinanlarda
alinanli
alinanlik
alinca
alindi
alindilar
alinip
alinir
alinma
alinmadan
alinmak
alinmasin
alinmaya
alinmayi
alinsa
alinsin
alinti
alintila
alirim
aliriz
alirken
alirlar
alisveris
aliyor
aliyorlar
aliyoruz
alkol
allahim
almadan
almadi
almak
almakta
almali
alman
almanca
almanlar
almasi
almasin
almaya
almayi
almaz
almis
alsin
altay
alternatif
altin
altina
altinci
altinda
altindakiler
altini
altta
altyapi
amaci
amaciyla
amacla
amacli
amator
ambulans
ameliyat
ameliyati
amerikali
amerikalilar
amerikan
amiral
anabilim
anahtar
anahtari
analiz
analizi
anasini
anayasa
anayasal
ancak
anda
andan
aniden
anilan
animasyon
aninda
anisina
ankaragucu
anket
anladik
anladim
anladin
anlam
anlama
anlamadim
anlamaya
anlamda
anlami
anlamina
anlaminda
anlamini
anlamis
anlamiyla
anlamli
anlar
anlarsin
anlasilan
anlasma
anlasmaya
anlat
anlatan
anlatir
anlatmak
anlatmaya
anlatti
anlayisi
anlik
anneler
annem
anneme
annemin
annemle
annenin
annesi
annesine
annesini
annesinin
anonim
antalyaspor
antik
aptal
arabanin
arabasi
arabayi
arabistan
araci
araciligiyla
aracin
araciyla
araclar
arada
aradan
aradi
aradim
aralar
araliga
araligin
araligina
araliginda
araligini
araliginin
araligiyla
aralik
aralikla
araliklar
araliklarda
aralikli
araliklik
aralikta
araliktan
arama
aramak
aramaya
aramiza
aramizda
aranan
aranir
aranizda
arapca
arasi
arasina
arasindadir
arastirma
arastirmaci
arastirmalar
arastirmaya
arayan
arayin
arayip
arayuz
arayuzde
arayuzden
arayuze
arayuzle
arayuzler
arayuzlerde
arayuzlere
arayuzlu
arayuzu
arayuzun
arayuzunde
arayuzunden
arayuzune
arayuzunu
arayuzuyle
arazi
ardina
ardinda
arguman
argumani
argumaniyla
ariyor
ariyoruz
arkada
arkadan
arkadas
arkadasi
arkadasim
arkadasimin
arkadasimiz
arkadasin
arkadasini
arkadasinin
arkadaslar
arkadaslarim
arkadaslik
arkasi
arkasina
arkaya
armagan
artan
artar
artik
artil
artilan
artildilar
artilip
artilma
artilmadan
artilmak
artilmasin
artilmaya
artilmayi
artilsa
artilsin
artip
artir
artma
artmadan
artmak
artmasin
artmaya
artmayi
artmaz
artmis
artsa
artsin
artti
arttigi
arttiginda
arttiktan
arttilar
arttiran
arttirar
arttirdi
arttirdilar
arttiril
arttirilan
arttirildilar
arttirilip
arttirilma
arttirilmadan
arttirilmak
arttirilmasin
arttirilmaya
arttirilmayi
arttirilsa
arttirilsin
arttirip
arttirir
arttirma
arttirmadan
arttirmak
arttirmasin
arttirmaya
arttirmayi
arttirmis
arttirsa
arttirsin
asagi
asagida
asagilik
asagiya
asama
asamada
asgari
asilirsa
asiri
askere
askeri
askerin
askerler
askerlik
askim
askina
askiya
aslinda
atacak
atadi
atadilar
atalim
atama
atamadan
atamak
atamasin
atamaya
atamayi
atamaz
atamis
atanan
atandi
atandilar
atanip
atanir
atanma
atanmadan
atanmak
atanmasin
atanmaya
atanmayi
atanmis
atansa
atansin
atarak
atasa
atasin
atayan
atayip
atese
atesi
atesli
atilan
atildi
atildilar
atilip
atilir
atilma
atilmadan
atilmak
atilmasin
atilmaya
atilmayi
atilsa
atilsin
atinca
atiyor
atla
atladi
atladilar
atlama
atlamadan
atlamasin
atlamaya
atlamayi
atlamis
atlanan
atlandi
atlandilar
atlandiysa
atlanip
atlanma
atlanmadan
atlanmak
atlanmasin
atlanmaya
atlanmayi
atlanmis
atlansa
atlansin
atlar
atlasa
atlasin
atlayan
atlayip
atma
atmadan
atmadi
atmak
atmali
atmasi
atmasin
atmaya
atmayi
atmaz
atmis
atsin
attigi
attiginda
attiktan
attilar
attim
avukat
avukati
avustralya
ayaga
ayagi
ayagini
ayakkabi
ayakta
ayarla
ayarladi
ayarladilar
ayarlamadan
ayarlamasin
ayarlamaya
ayarlamayi
ayarlamis
ayarlan
ayarlanan
ayarlandi
ayarlandilar
ayarlanip
ayarlanma
ayarlanmadan
ayarlanmak
ayarlanmasin
ayarlanmaya
ayarlanmayi
ayarlanmis
ayarlansa
ayarlansin
ayarlar
ayarlasa
ayarlasin
ayarlayan
ayarlayip
ayarli
aydinlik
aydir
ayinda
ayinin
ayir
ayiran
ayirt
aykiri
aykut
aylar
aylik
aynen
aynisini
ayrac
ayrica
ayrilan
ayrilik
ayrilmak
ayrimi
ayrintili
ayrintiyi
ayristiriciyla
azaltan
azaltar
azaltil
azaltilan
azaltildilar
azaltilip
azaltilma
azaltilmadan
azaltilmak
azaltilmasin
azaltilmaya
azaltilmayi
azaltilsa
azaltilsin
azaltip
azaltir
azaltma
azaltmadan
azaltmak
azaltmasin
azaltmaya
azaltmayi
azaltmis
azaltsa
azaltsin
azaltti
azalttigi
azalttiginda
azalttiktan
azalttilar
azgin
azicik
babalar
babam
babama
babamin
baban
babanin
babasi
babasina
babasini
babasinin
bacak
bagimli
bagimsizlik
bagis
bagisiklik
bagla
bagladi
bagladilar
baglamadan
baglamasin
baglamaya
baglamayi
baglami
baglamis
baglan
baglanan
baglandi
baglandilar
baglanip
baglanma
baglanmadan
baglanmak
baglanmasin
baglanmaya
baglanmayi
baglanmis
baglansa
baglansin
baglanti
baglantida
baglantidan
baglantilar
baglantilarda
baglantili
baglantilik
baglantinin
baglantisi
baglantisina
baglantisini
baglantisinin
baglantiya
baglantiyi
baglantiyla
baglar
baglarken
baglasa
baglasin
baglayan
baglayip
bagli
baglidir
bahane
bahce
bahceli
bahcesi
bahis
bakalim
bakan
bakani
bakanlar
bakanlik
bakarim
bakayim
bakil
bakilan
bakildilar
bakilip
bakilma
bakilmadan
bakilmak
bakilmasin
bakilmaya
bakilmayi
bakilsa
bakilsin
bakim
bakima
bakin
bakip
bakir
bakirkoy
bakis
bakma
bakmadan
bakmak
bakmasin
bakmaya
bakmayi
bakmayin
bakmaz
bakmis
baksa
baksin
bakti
baktigi
baktiginda
baktiktan
baktilar
baktim
baligi
bambaska
bankasi
banyo
baraj
baraji
bardak
barindiran
barisi
basaksehir
basan
basar
basaran
basardi
basari
basarilar
basarili
basarilida
basarilidan
basarililar
basarililarda
basarilili
basarililik
basarilinin
basarilisi
basarilisina
basarilisini
basarilisinin
basariliya
basariliyi
basariliyla
basarisi
basarisiza
basarisizda
basarisizdan
basarisizi
basarisizin
basarisizina
basarisizinda
basarisizini
basarisizinin
basarisiziyla
basarisizla
basarisizlar
basarisizlarda
basarisizli
basarisizlik
basariya
basariyla
basbakan
basbakani
basbakanlik
basildilar
basilip
basilma
basilmadan
basilmak
basilmasin
basilmaya
basilmayi
basilsa
basilsin
basim
basima
basimiza
basina
basinc
basinci
basini
basiniza
basip
basir
baska
baskan
baskani
baskanimiz
baskanligina
baskanliginda
baskanlik
baskasi
baskasina
baskasini
baskasinin
baskent
baskenti
basketbol
baski
baskisi
basla
basladi
basladik
basladilar
basladim
baslamadan
baslamasin
baslamaya
baslamayi
baslamis
baslan
baslanan
baslandi
baslandilar
baslangic
baslangica
baslangici
baslangicin
baslangicina
baslangicinda
baslangicini
baslangicinin
baslangiciyla
baslangicla
baslangiclar
baslangiclarda
baslangicli
baslangiclik
baslangicta
baslangictan
baslanip
baslanma
baslanmadan
baslanmak
baslanmasin
baslanmaya
baslanmayi
baslanmis
baslansa
baslansin
baslar
baslasa
baslasin
baslatan
baslatar
baslatil
baslatilan
baslatildilar
baslatilip
baslatilma
baslatilmadan
baslatilmak
baslatilmasin
baslatilmaya
baslatilmayi
baslatilsa
baslatilsin
baslatip
baslatir
baslatma
baslatmadan
baslatmak
baslatmasin
baslatmaya
baslatmayi
baslatmis
baslatsa
baslatsin
baslatti
baslattigi
baslattiginda
baslattiktan
baslattilar
baslayan
baslayin
baslayip
basli
baslica
baslik
basliklar
baslikli
basliyoruz
basma
basmadan
basmak
basmasin
basmaya
basmayi
basmaz
basmis
bastan
bastigi
bastiginda
bastiktan
bastilar
basvuru
batili
batiya
bayagi
bayanlar
bayraga
bayragi
bayragin
bayragina
bayraginda
bayragini
bayraginin
bayragiyla
bayrak
bayrakla
bayraklar
bayraklarda
bayrakli
bayraklik
bayrakta
bayraktan
bayrami
bazen
bazi
bazli
bebegi
bebegim
bebegin
bebekler
bedava
bedel
bedeli
bedelini
beden
bedeni
begendigin
begendim
begeni
bekar
bekcisi
bekcisini
bekle
bekledi
beklediler
bekledim
bekleme
beklemesin
beklemeye
beklemeyi
beklemis
beklen
beklendiler
beklenen
beklenenden
beklenince
beklenip
beklenir
beklenme
beklenmedik
beklenmedike
beklenmediki
beklenmedikin
beklenmedikine
beklenmedikini
beklenmedikinin
beklenmedikiyle
beklenmedikle
beklenmedikler
beklenmediklerde
beklenmediklere
beklenmedikli
beklenmediklik
beklenmedikte
beklenmesin
beklenmeye
beklenmeyen
beklenmeyende
beklenmeyenden
beklenmeyene
beklenmeyeni
beklenmeyenin
beklenmeyenine
beklenmeyenini
beklenmeyeninin
beklenmeyeniyle
beklenmeyenle
beklenmeyenler
beklenmeyenlerde
beklenmeyenlere
beklenmeyenli
beklenmeyenlik
beklenmeyi
beklenmis
beklense
beklensin
beklenti
beklentide
beklentiden
beklentiler
beklentilerde
beklentilere
beklentili
beklentilik
beklentinin
beklentisi
beklentisine
beklentisini
beklentisinin
beklentiye
beklentiyi
beklentiyle
bekler
beklerdi
beklerdiler
bekleren
beklerer
bekleril
beklerildiler
beklerilince
beklerilip
beklerilme
beklerilmesin
beklerilmeye
beklerilmeyi
beklerilse
beklerilsin
beklerince
beklerip
beklerir
beklerken
beklerme
beklermesin
beklermeye
beklermeyi
beklermis
beklerse
beklersin
beklese
beklesin
bekleyen
bekleyin
bekleyince
bekleyip
bekliyoruz
belediye
belediyeler
belediyenin
belediyesi
belediyespor
belge
belgeler
belgenin
belgesel
belgesi
belgeye
belirgin
belirle
belirledi
belirlediler
belirleme
belirlemesin
belirlemeye
belirlemeyi
belirlemis
belirlen
belirlendiler
belirlenen
belirlenince
belirlenip
belirlenme
belirlenmesin
belirlenmeye
belirlenmeyi
belirlenmis
belirlense
belirlensin
belirler
belirlese
belirlesin
belirleyen
belirleyince
belirleyip
belirli
belirten
belirtti
belki
belkide
bellek
bende
benden
benim
benimki
benimle
benle
benzer
benzeri
benzeyen
benzin
beraber
beraberlik
berbat
beri
besin
besinci
beslenme
beyaz
beyin
beyler
beyni
beynin
bicak
bicim
bicimde
bicimi
bicimimizi
biktim
bildigim
bildigimiz
bildigin
bildir
bildirdi
bildirdiyse
bildirim
bildirimin
bilemem
bilen
bilet
bileti
bileyim
bilgi
bilgide
bilgiler
bilgilere
bilgin
bilgisayar
bilgisi
bilgiye
bilgiyi
bilim
bilimi
bilimler
bilimsel
bilin
bilincli
bilinen
bilinmeyen
bilir
bilirim
bilirsin
bilisim
biliyorsun
biliyoruz
bilmedigim
bilmek
bilmem
bilmeyen
bilmez
bilmiyorsan
bilmiyoruz
binada
binalar
binali
binanin
binasi
binbasi
binlerce
bir
birak
birakan
birakar
birakil
birakilan
birakildilar
birakilip
birakilma
birakilmadan
birakilmak
birakilmasin
birakilmaya
birakilmayi
birakilmissa
birakilsa
birakilsin
birakin
birakip
birakir
birakma
birakmadan
birakmak
birakmasin
birakmaya
birakmayi
birakmis
biraksa
biraksin
birakti
biraktigi
biraktiginda
biraktiktan
biraktilar
biraktim
biraz
birazcik
birazdan
birbirimize
birbirimizi
birbirine
birbirini
birbiriyle
birbirleriyle
bircok
birde
birden
birer
birey
bireyler
bireysel
biridir
birikir
birim
birimde
birimden
birime
birimi
birimin
birimine
birimini
biriminin
birimiyle
birimle
birimler
birimlerde
birimlere
birimli
birimlik
birinci
birincisi
birine
birini
birinin
birisi
birisidir
birisine
birisini
birisinin
biriydi
biriyim
biriyle
birkac
birlesik
birlesmis
birlik
birlikte
birsey
birseyler
bisey
bisiklet
biten
biter
biti
bitil
bitildiler
bitilince
bitilip
bitilme
bitilmesin
bitilmeye
bitilmeyi
bitilse
bitilsin
bitince
bitip
bitir
bitirdi
bitirdiler
bitiren
bitirer
bitiril
bitirildiler
bitirilince
bitirilip
bitirilme
bitirilmesin
bitirilmeye
bitirilmeyi
bitirilse
bitirilsin
bitirince
bitirip
bitirir
bitirme
bitirmesin
bitirmeye
bitirmeyi
bitirmis
bitirse
bitirsin
bitis
bitise
bitisi
bitisin
bitisine
bitisini
bitisinin
bitisiyle
bitisle
bitisler
bitislerde
bitislere
bitisli
bitislik
bitiste
bitisten
bitiyle
bitki
bitkiler
bitkisel
bitler
bitleridir
bitme
bitmek
bitmesin
bitmeye
bitmeyi
bitmez
bitmis
bitse
bitsin
bitti
bittigi
bittikten
bittiler
biyoloji
biyolojik
bizans
bizde
bizden
bizim
bizimle
biziz
bizler
bizlere
bizzat
blogunda
blogunu
bobrek
bocek
bogaz
bogazici
boktan
bolca
bolge
bolgede
bolgeden
bolgeler
bolgelerde
bolgenin
bolgesel
bolgesi
bolgesine
bolgesinin
bolgeye
bolgeyi
bolum
bolumde
bolumden
bolume
bolumle
bolumler
bolumlerde
bolumlere
bolumlu
bolumu
bolumun
bolumunde
bolumunden
bolumune
bolumunu
bolumuyle
bolundu
bombasi
borcu
bosalt
bosaltma
bosanma
bosluk
boslukla
bosna
bosta
bosuna
bosver
boylece
boyledir
boylelikle
boylesi
boylesine
boylu
boyun
boyunda
boyut
boyutlu
boyutu
bozan
bozar
bozdu
bozduktan
bozdular
bozma
bozmadan
bozmak
bozmasin
bozmaya
bozmayi
bozmaz
bozmus
bozsa
bozsun
bozuk
bozul
bozulan
bozular
bozulduktan
bozuldular
bozulma
bozulmadan
bozulmak
bozulmasin
bozulmaya
bozulmayi
bozulsa
bozulsun
bozulun
bozulunan
bozulundu
bozulunduktan
bozulundular
bozulunma
bozulunmadan
bozulunmak
bozulunmasin
bozulunmaya
bozulunmayi
bozulunsa
bozulunsun
bozulunup
bozulup
bozup
bozur
brezilya
bucuk
budur
bugday
bugun
bugunden
bugune
bugunku
bugunlerde
buhar
bulamadigin
bulamadim
bulamazsan
bular
buldu
buldugum
buldugun
bulduk
bulduktan
buldular
buldum
bulma
bulmadan
bulmadim
bulmak
bulmana
bulmasin
bulmaya
bulmayi
bulmaz
bulmus
bulsa
bulsun
bulun
bulunan
bulundu
bulunduktan
bulundular
bulunma
bulunmadan
bulunmak
bulunmakta
bulunmasin
bulunmaya
bulunmayan
bulunmayi
bulunsa
bulunsun
bulunup
bulup
bulur
bulursa
bulusma
bulustu
bunca
bunda
bundan
bunlar
bunlarla
bunun
bununla
burada
buradan
buralarda
burasi
buraya
burayi
burdan
burnu
burosu
bursaspor
burun
butce
butun
buydu
buyrun
buysa
buyuk
buyukelcisi
buyuksehir
buyuktur
buyume
buyurdu
buyut
buyutur
buyuyen
cabuk
cadde
caddesi
cagdas
cagiran
cagirar
cagirdi
cagirdilar
cagiril
cagirilan
cagirildilar
cagirilip
cagirilirsa
cagirilma
cagirilmadan
cagirilmak
cagirilmasin
cagirilmaya
cagirilmayi
cagirilsa
cagirilsin
cagirip
cagirir
cagirirsin
cagirma
cagirmadan
cagirmak
cagirmasin
cagirmaya
cagirmayi
cagirmis
cagirsa
cagirsin
cagri
cagrida
cagrilan
cagrilanlar
cagrilar
cagrilirsa
cagrisi
cagrisinin
cahit
cakisan
cakisir
cakmak
calan
calar
caldi
calis
calisan
calisani
calisanlar
calisar
calisil
calisilan
calisildilar
calisilip
calisilma
calisilmadan
calisilmak
calisilmasin
calisilmaya
calisilmayi
calisilsa
calisilsin
calisin
calisip
calisir
calisirken
calisiyorlar
calisiyoruz
calisma
calismadan
calismadiysa
calismak
calismalar
calismasa
calismasin
calismaya
calismayi
calismis
calissa
calissin
calisti
calistigi
calistiginda
calistigini
calistik
calistiktan
calistilar
calistim
calistir
calistiran
calistirar
calistirdi
calistirdilar
calistiril
calistirilan
calistirildilar
calistirilip
calistirilma
calistirilmadan
calistirilmak
calistirilmasin
calistirilmaya
calistirilmayi
calistirilsa
calistirilsin
calistirip
calistirir
calistirma
calistirmada
calistirmadan
calistirmak
calistirmasin
calistirmaya
calistirmayan
calistirmayi
calistirmis
calistirsa
calistirsin
camasir
camii
camur
canim
canimi
canini
cankaya
canli
capinda
capraz
carpti
carsamba
carsi
catisma
cavus
cehennem
cehenneme
ceken
ceker
cekici
cekil
cekildiler
cekilince
cekilip
cekilme
cekilmesin
cekilmeye
cekilmeyi
cekilse
cekilsin
cekim
cekimi
cekin
cekince
cekip
cekir
cekirdek
cekme
cekmek
cekmesin
cekmeye
cekmeyi
cekmez
cekmis
cekse
ceksin
cekti
cektigi
cektikten
cektiler
cektim
celal
celisen
cemaat
cenaze
cenazesi
cennet
cennete
cephe
cerceve
cercevede
cerceveden
cerceveler
cercevelerde
cercevelere
cerceveli
cercevelik
cercevenin
cercevesi
cercevesine
cercevesini
cercevesinin
cerceveye
cerceveyi
cerceveyle
cerrahi
cesaret
cesit
cesitli
cesme
cesur
cevabi
cevabin
cevabini
cevabinin
cevap
cevapla
cevaplar
cevaplariyla
cevaptan
cevirdi
cevirdiler
ceviren
cevirer
ceviri
ceviril
cevirildiler
cevirilince
cevirilip
cevirilme
cevirilmesin
cevirilmeye
cevirilmeyi
cevirilse
cevirilsin
cevirince
cevirip
cevirir
cevirme
cevirmesin
cevirmeye
cevirmeyi
cevirmis
cevirse
cevirsin
cevre
cevresel
cevresi
cevrim
cevrimde
cevrimden
cevrime
cevrimi
cevrimici
cevrimin
cevrimine
cevrimini
cevriminin
cevrimiyle
cevrimle
cevrimler
cevrimlerde
cevrimlere
cevrimli
cevrimlik
ceyrek
cezasi
cezasina
cezasini
cicegi
cicek
cicekler
cidden
ciddi
ciddiye
ciftci
cifte
cifti
ciftler
ciftlik
ciglik
cihaz
cihazi
cihazlar
cikalim
cikan
cikar
cikaran
cikarar
cikardi
cikardilar
cikaril
cikarilan
cikarildilar
cikarilip
cikarilma
cikarilmadan
cikarilmak
cikarilmasin
cikarilmaya
cikarilmayi
cikarilsa
cikarilsin
cikarin
cikarip
cikarir
cikarken
cikarma
cikarmadan
cikarmak
cikarmasin
cikarmaya
cikarmayi
cikarmis
cikarsa
cikarsin
cikil
cikilan
cikildilar
cikilip
cikilma
cikilmadan
cikilmak
cikilmasin
cikilmaya
cikilmayi
cikilsa
cikilsin
cikin
cikip
cikir
cikis
cikisa
cikisi
cikisin
cikisina
cikisini
cikisinin
cikisla
cikislar
cikislarda
cikisli
cikislik
cikista
cikistan
cikma
cikmadan
cikmak
cikmasin
cikmasina
cikmaya
cikmayan
cikmayi
cikmaz
cikmis
cikolata
ciksa
ciksin
cikti
ciktida
ciktigi
ciktiginda
ciktigini
ciktik
ciktiktan
ciktilar
ciktim
ciktisi
ciktisini
cilgin
cinar
cinayet
cinli
cinsel
cinsiyet
ciplak
cirkin
civari
civarinda
cizgi
coban
cocuga
cocugu
cocugum
cocugun
cocugunu
cocuk
cocukken
cocuklar
cocuklarimiz
cocuklarla
cografi
cografya
cogu
cogunlukla
cogunu
cok
coklu
cokluda
cokludan
coklular
coklularda
coklulu
coklusu
coklusuna
coklusunda
coklusunu
cokluya
cokluyla
cokluyu
coktan
corap
cozmek
cozum
cozumu
cumartesi
cumhurbaskani
cumhuriyet
cumhuriyeti
cumhuriyetin
cumle
cumlede
cumlelik
cumlesini
cumleyle
cuneyt
cunku
dagilimi
dagitan
dagitar
dagitil
dagitilan
dagitildilar
dagitilip
dagitilma
dagitilmadan
dagitilmak
dagitilmasin
dagitilmaya
dagitilmayi
dagitilsa
dagitilsin
dagitim
dagitip
dagitir
dagitma
dagitmadan
dagitmak
dagitmasin
dagitmaya
dagitmayi
dagitmis
dagitsa
dagitsin
dagitti
dagittigi
dagittiginda
dagittiktan
dagittilar
daglar
daha
dahasi
dahi
dahil
daima
daimi
daire
dairesi
dakika
dakikada
dakikalar
dakikalik
dalga
dalgada
dalgadan
dalgayla
dalinda
damat
danisma
danisman
danismani
danismanlik
dansi
darbe
darbogaz
davada
davanin
davasi
davet
davranis
davranisa
davranisi
davranisin
davranisina
davranisini
davranisinin
davranisla
davranislar
davranislarda
davranisli
davranislik
davranista
davranistan
davutoglu
dayali
dayanagi
dayanakli
dayanan
dayanikli
dayanisma
dedektif
dedigi
dedigim
dedigimiz
dedigin
dedik
dediler
dedim
dedin
defa
defalarca
defteri
deger
degerde
degerden
degere
degeri
degerin
degerine
degerini
degerinin
degeriyle
degerle
degerlendirilmeyen
degerlendirme
degerler
degerlerde
degerlere
degerli
degerlik
degil
degildir
degilim
degiliz
degiller
degilse
degilsin
degisen
degiser
degisik
degisiklik
degisiklikle
degisiklikler
degisil
degisildiler
degisilince
degisilip
degisilme
degisilmesin
degisilmeye
degisilmeyi
degisilse
degisilsin
degisim
degisimi
degisince
degisip
degisir
degisirse
degisken
degiskenine
degiskeninin
degisme
degismesin
degismeye
degismeyi
degismis
degisse
degissin
degisti
degistigi
degistikten
degistiler
degistirdi
degistirdigin
degistirdiler
degistirdiysen
degistiren
degistirer
degistiril
degistirildiler
degistirildiyse
degistirilince
degistirilip
degistirilme
degistirilmesin
degistirilmeye
degistirilmeyi
degistirilse
degistirilsin
degistirince
degistirip
degistirir
degistirirse
degistirme
degistirmediysen
degistirmesin
degistirmeye
degistirmeyi
degistirmis
degistirse
degistirsin
degistiyse
delik
delikanli
delil
demedim
demek
demektir
demet
demeye
demirel
demirtas
demiryolu
demistim
demokrasi
demokrat
demokratik
denedi
denediler
denedim
deneme
denemede
denemedim
denemeler
denemelerde
denemelere
denemelik
denemenin
denemesin
denemesinin
denemeye
denemeyi
denemeyle
denemis
denen
denendi
denendiler
denenen
denenince
denenip
denenir
denenme
denenmesin
denenmeye
denenmeyi
denenmis
denense
denensin
dener
denese
denesin
denetci
denetcide
denetciden
denetciler
denetcilerde
denetcilere
denetcili
denetcilik
denetcinin
denetcisi
denetcisin
denetcisine
denetcisini
denetcisinin
denetciye
denetciyi
denetciyle
denetim
denetimde
denetimden
denetime
denetimi
denetimin
denetimine
denetimini
denetiminin
denetimiyle
denetimle
denetimler
denetimlerde
denetimlere
denetimli
denetimlik
denetle
denetledi
denetlediler
denetleme
denetlemesin
denetlemeye
denetlemeyi
denetlemis
denetlen
denetlendiler
denetlenen
denetlenince
denetlenip
denetlenme
denetlenmesin
denetlenmeye
denetlenmeyi
denetlenmis
denetlense
denetlensin
denetler
denetlese
denetlesin
denetleyen
denetleyince
denetleyip
deney
deneyen
deneyim
deneyin
deneyince
deneyip
denge
denir
denizde
denizden
denize
denizi
denizin
denli
deplasmanda
deprem
derdi
derdim
derdin
derece
derecede
dergi
dergisi
derhal
derim
derin
derinlige
derinligin
derinligine
derinligini
derinliginin
derinligiyle
derinlik
derinlikle
derinlikler
derinliklerde
derinliklere
derinlikli
derinliklik
derinlikte
derinlikten
derken
derle
derledi
derlediler
derleme
derlemede
derlemenin
derlemesin
derlemeye
derlemeyi
derlemis
derlen
derlendigine
derlendiler
derlenen
derlenince
derlenip
derlenme
derlenmesin
derlenmeye
derlenmeyen
derlenmeyi
derlenmis
derlenmiste
derlense
derlensin
derler
derlese
derlesin
derleyen
derleyici
derleyince
derleyip
dernegi
dernek
derse
dersi
dersin
dersler
desem
desen
deseni
destegi
destegini
desteginin
destegiyle
destek
destekler
destekleyen
destekli
detay
detaylar
detayli
devam
devami
devamini
devamli
devasa
devlet
devlete
devleti
devletin
devletinin
devletler
devre
devreye
devri
devrim
devrimci
devrimi
deyin
deyince
deyip
deyisle
deyse
dibine
diger
digeri
digerine
diken
dikey
dikkat
dikkate
dikkatini
dikkatli
dilde
dilerim
dileriz
dilim
dilin
dilini
dinamik
dinin
dinle
dinledi
dinlediler
dinleme
dinlemesin
dinlemeye
dinlemeyi
dinlemis
dinlen
dinlendiler
dinlenen
dinlenince
dinlenip
dinlenme
dinlenmesin
dinlenmeye
dinlenmeyi
dinlenmis
dinlense
dinlensin
dinler
dinlese
dinlesin
dinleyen
dinleyin
dinleyince
dinleyip
diplomatik
direk
direkt
direktifi
direktor
direktoru
direnis
disarda
disari
disarida
disaridan
disariya
disina
disindaysa
disiplin
diyanet
diyebilirim
diyecegim
diyeceksin
diyelim
diyen
diyet
diyeyim
diyor
diyorlar
diyorsun
diyoruz
dizi
dizide
dizini
dizinin
dizinler
dizisi
dizisinin
dogal
dogalgaz
dogdu
dogmus
dogru
dogrudan
dogrudur
dogrula
dogruladi
dogruladilar
dogrulamada
dogrulamadan
dogrulamalar
dogrulamalarda
dogrulamalik
dogrulamanin
dogrulamasin
dogrulamasina
dogrulamasinin
dogrulamaya
dogrulamayi
dogrulamayla
dogrulamis
dogrulan
dogrulanan
dogrulandi
dogrulandilar
dogrulanip
dogrulanma
dogrulanmadan
dogrulanmak
dogrulanmasin
dogrulanmaya
dogrulanmayi
dogrulanmis
dogrulansa
dogrulansin
dogrular
dogrulasa
dogrulasin
dogrulayan
dogrulayip
dogrultusunda
dogrusu
dogruyu
dogum
dogumlu
dogustan
doktora
doktorlar
doktoru
dokuman
dokumani
dokumanla
dokunman
dokunmayan
dokuz
dolana
dolar
dolara
dolari
dolarlik
dolarsa
dolasan
dolasir
dolayi
dolayli
doldu
dolduktan
doldular
dolduran
doldurar
doldurdu
doldurduktan
doldurdular
doldurma
doldurmadan
doldurmak
doldurmasin
doldurmaya
doldurmayi
doldurmus
doldursa
doldursun
doldurul
doldurulamayan
doldurulan
doldurulduktan
dolduruldular
doldurulma
doldurulmadan
doldurulmak
doldurulmasin
doldurulmaya
doldurulmayi
doldurulsa
doldurulsun
doldurulup
doldurup
doldurur
dolduysa
dolma
dolmadan
dolmak
dolmasin
dolmaya
dolmayi
dolmaz
dolmus
dolsa
dolsun
dolun
dolunan
dolundu
dolunduktan
dolundular
dolunma
dolunmadan
dolunmak
dolunmasin
dolunmaya
dolunmayi
dolunsa
dolunsun
dolunup
dolup
dolur
dolusu
dolusunu
doluyken
domuz
donanim
dondu
dondugunde
dondukten
donduler
dondum
dondur
dondurdu
dondurdugunde
dondurdukten
dondurduler
donduren
dondurer
dondurma
dondurme
dondurmesin
dondurmeye
dondurmeyi
dondurmus
dondurse
dondursun
dondurul
donduruldugunde
donduruldukten
dondurulduler
dondurulen
dondurulme
dondurulmesin
dondurulmeye
dondurulmeyi
dondurulse
dondurulsun
dondurulunce
dondurulup
dondurunce
dondurup
dondurur
donem
donemde
doneme
donemi
donemin
donemine
doneminin
donemlerde
donen
donerse
dongulu
donme
donmek
donmesin
donmeye
donmeyi
donmez
donmus
donse
donsun
donuk
donul
donuldugunde
donuldukten
donulduler
donulen
donulme
donulmesin
donulmeye
donulmeyi
donulse
donulsun
donulunce
donulup
donum
donunce
donup
donur
donus
donustu
donusu
donusum
dorduncu
dort
dostlar
dostlarim
dostu
dosya
dosyada
dosyadan
dosyalar
dosyalarda
dosyali
dosyalik
dosyani
dosyanin
dosyasi
dosyasina
dosyasini
dosyasinin
dosyaya
dosyayi
dosyayla
dosyaysa
doviz
dovme
dovus
dudak
dugun
dunku
dunyaca
dunyada
dunyadan
dunyanin
dunyasi
dunyasina
dunyasinin
dunyaya
dunyayi
durar
durdu
durduktan
durdular
durduran
durdurar
durdurdu
durdurduktan
durdurdular
durdurma
durdurmadan
durdurmak
durdurmasin
durdurmaya
durdurmayi
durdurmus
durdursa
durdursun
durdurul
durdurulan
durdurulduktan
durduruldular
durdurulma
durdurulmadan
durdurulmak
durdurulmasin
durdurulmaya
durdurulmayi
durdurulsa
durdurulsun
durdurulup
durdurup
durdurur
durma
durmadan
durmak
durmasin
durmaya
durmayi
durmaz
durmus
dursa
dursun
durul
durulan
durulduktan
duruldular
durulma
durulmadan
durulmak
durulmasin
durulmaya
durulmayi
durulsa
durulsun
durulup
durum
duruma
durumda
durumdan
durumla
durumlar
durumlarda
durumlu
durumluysa
durumu
durumun
durumuna
durumunda
durumunu
durumuyla
durun
durup
durur
durust
durusu
dusen
dusende
dusenden
dusene
duseni
dusenin
dusenine
dusenini
duseninin
duseniyle
dusenle
dusenler
dusenlerde
dusenlere
dusenli
dusenlik
dusman
dusmani
dusme
dusmek
dusmesin
dusmeye
dusmeyi
dusmez
dusmus
dusse
dussun
dustu
dustugu
dustugunde
dustukten
dustuler
dustum
dusuk
dusul
dusuldugunde
dusuldukten
dusulduler
dusulen
dusulme
dusulmesin
dusulmeye
dusulmeyi
dusulse
dusulsun
dusulunce
dusulup
dusun
dusunce
dusuncesi
dusundugum
dusundum
dusunen
dusunme
dusunmeye
dusunsene
dusunup
dusunuyoruz
dusup
dusur
dusurdu
dusurdugunde
dusurdukten
dusurduler
dusuren
dusurer
dusurme
dusurmesin
dusurmeye
dusurmeyi
dusurmus
dusurse
dusursun
dusurul
dusuruldugunde
dusuruldukten
dusurulduler
dusurulen
dusurulme
dusurulmesin
dusurulmeye
dusurulmeyi
dusurulse
dusurulsun
dusurulunce
dusurulup
dusurunce
dusurup
dusurur
duvar
duvara
duvari
duyan
duyar
duyarli
duydugum
duydum
duygu
duygular
duygusal
duygusu
duymak
duyulan
duyurdu
duyuru
duyuyoruz
duzeldi
duzelince
duzelt
duzelten
duzelter
duzeltil
duzeltildiler
duzeltilince
duzeltilip
duzeltilme
duzeltilmesin
duzeltilmeye
duzeltilmeyi
duzeltilse
duzeltilsin
duzeltince
duzeltip
duzeltir
duzeltme
duzeltmesin
duzeltmeye
duzeltmeyi
duzeltmis
duzeltse
duzeltsin
duzeltti
duzelttigi
duzelttikten
duzelttiler
duzelttin
duzen
duzene
duzeni
duzenledi
duzenleme
duzenlenen
duzenli
duzey
duzeyde
duzeyi
duzgun
edebiyat
edebiyati
edecegim
edecegiz
edecek
edelim
edemez
edeni
edenler
ederek
ederim
ederiz
ederken
ederler
ederse
ederseniz
edersin
edeyim
edici
edildi
edilebilirlik
edilen
edilip
edilir
edince
ediyor
ediyorlar
ediyorsun
ediyoruz
efendim
efendimiz
efendisi
efsane
efsanevi
egemen
eger
egik
egitim
egitime
egitimi
egitimin
egitimini
eglence
eglenceli
ejderha
ekibi
ekibin
ekle
ekledi
ekledigim
ekledigin
eklediler
ekleme
eklemesin
eklemeye
eklemeyi
eklemis
eklen
eklendiler
eklenen
eklenenler
eklenince
eklenip
eklenme
eklenmesin
eklenmeye
eklenmeyi
eklenmis
eklense
eklensin
ekler
eklersen
eklersin
eklese
eklesin
ekleyecegim
ekleyen
ekleyince
ekleyip
ekmek
ekonomi
ekonomik
ekonomisi
ekran
ekrana
ekrem
eksigi
eksik
eksikten
eksiktir
ekstra
elbette
elbise
elektrikli
eleman
elemanina
elestiri
elimde
elimden
elime
elimi
elimizde
elimizden
elinde
eline
elini
elinizde
eliyle
elleri
elmas
elveda
emanet
emegi
emekli
eminim
emniyet
endise
endustri
endustriyel
enerji
enerjisi
enfeksiyon
engelledi
engellediler
engelleme
engellemesin
engellemeye
engellemeyen
engellemeyi
engellemis
engellen
engellendiler
engellenen
engellenince
engellenip
engellenme
engellenmesin
engellenmeye
engellenmeyi
engellenmis
engellense
engellensin
engeller
engellese
engellesin
engelleyen
engelleyince
engelleyip
engelli
engelliyken
enjeksiyonu
enjeksiyonuydu
enstitusu
entegre
envanterden
envanteri
erdal
erhan
erisen
erisim
erisimden
erisimlerde
erkege
erkegi
erkegin
erkek
erkekler
erkeklerde
erkeklere
erken
erkenden
ermeni
ersoy
ertesi
ertugrul
erzincan
escinsel
eseri
eserler
esige
esigi
esigin
esigine
esigini
esiginin
esigiyle
esik
esikle
esikler
esiklerde
esiklere
esikli
esiklik
esikte
esikten
esinin
esit
esitledi
esitlediler
esitleme
esitlemesin
esitlemeye
esitlemeyi
esitlemis
esitlen
esitlendiler
esitlenen
esitlenince
esitlenip
esitlenme
esitlenmesin
esitlenmeye
esitlenmeyi
esitlenmis
esitlense
esitlensin
esitler
esitlese
esitlesin
esitleyen
esitleyince
esitleyip
esitlik
eskiden
eskimis
eskisi
esleme
eslesen
esleser
eslesil
eslesildiler
eslesilince
eslesilip
eslesilme
eslesilmesin
eslesilmeye
eslesilmeyi
eslesilse
eslesilsin
eslesince
eslesip
eslesir
eslesme
eslesmede
eslesmeler
eslesmelerde
eslesmelere
eslesmelik
eslesmenin
eslesmesin
eslesmesinin
eslesmeye
eslesmeyi
eslesmeyle
eslesmis
eslesse
eslessin
eslesti
eslestigi
eslestikten
eslestiler
eslestir
eslestirme
eslik
esmer
esnaf
espri
essiz
estetik
etiket
etiketi
etkilenmesin
etkiler
etkilesim
etkileyen
etkileyici
etkili
etkin
etkinlestirdi
etkinlestirdiler
etkinlestiren
etkinlestirer
etkinlestiril
etkinlestirildiler
etkinlestirilince
etkinlestirilip
etkinlestirilme
etkinlestirilmesin
etkinlestirilmeye
etkinlestirilmeyi
etkinlestirilse
etkinlestirilsin
etkinlestirince
etkinlestirip
etkinlestirir
etkinlestirme
etkinlestirmesin
etkinlestirmeye
etkinlestirmeyi
etkinlestirmis
etkinlestirse
etkinlestirsin
etkinlik
etkinlikler
etkisi
etkisini
etkisiyle
etmedi
etmek
etmekle
etmekte
etmekten
etmektir
etmeli
etmem
etmenin
etmeniz
etmesi
etmeye
etmeyen
etmeyi
etmeyin
etmez
etmis
etnik
etrafi
etrafinda
etsem
etsin
ettigi
ettigim
ettigimiz
ettigin
ettigini
ettik
ettikten
ettiler
ettim
ettin
evcil
evdeki
evden
evet
evimde
evinde
evine
evini
evinin
evinizde
evinize
evlat
evlenme
evler
evleri
evlilik
evren
evrenin
evrensel
evrim
evvel
eyalet
eylem
eylemi
eylul
ezemez
ezme
ezmez
faaliyet
fabrika
fabrikasi
fakat
fakultesi
falan
fantastik
fark
farka
farki
farkina
farkinda
farkli
farklidir
farklilasirsa
farklilik
farkliyken
farkliysa
farktir
fasist
favori
fayda
faydali
faydasi
fazil
fazini
fazla
fazladir
fazlar
fazlasi
fazlasini
fazlaysa
federasyon
federasyonu
felaket
felsefe
felsefesi
ferdi
festivali
fidan
fikir
fikri
fikrim
fikrini
filan
filistin
filistinli
filmde
filmi
filmin
filmini
filminin
filmler
finali
finans
finansal
findik
firsat
firsati
firtina
fiyat
fiyata
fiyati
fiziksel
fonksiyonda
fonksiyonla
fonksiyonlar
formu
forvet
fotograf
fotografi
fotografini
fotograflar
fragmani
fransizca
futbolcu
futbolcular
futbolu
galiba
galibiyet
galip
garanti
garip
gayet
gayret
gayri
gazete
gazeteci
gazeteciler
gazetecilik
gazetede
gazetesi
gazze
gecede
geceden
geceler
gecelik
gecelim
gecen
gecenin
gecer
gecerken
gecerli
gecersizde
gecersizden
gecersize
gecersizi
gecersizin
gecersizine
gecersizini
gecersizinin
gecersiziyle
gecersizle
gecersizler
gecersizlerde
gecersizlere
gecersizli
gecersizlik
gecesi
geceye
geceyi
gecici
gecikme
gecikmede
gecikmeler
gecikmelerde
gecikmelere
gecikmelik
gecikmenin
gecikmesinin
gecikmeye
gecikmeyi
gecikmeyle
gecil
gecildiler
gecilince
gecilip
gecilme
gecilmesin
gecilmeye
gecilmeyi
gecilse
gecilsin
gecin
gecince
gecip
gecir
gecirdi
gecirdiler
geciren
gecirer
geciril
gecirildiler
gecirilince
gecirilip
gecirilme
gecirilmesin
gecirilmeye
gecirilmeyi
gecirilse
gecirilsin
gecirince
gecirip
gecirir
gecirme
gecirmesin
gecirmeye
gecirmeyi
gecirmis
gecirse
gecirsin
gecis
gecise
gecisi
gecisin
gecisine
gecisini
gecisinin
gecisiyle
gecisle
gecisler
gecislerde
gecislere
gecisli
gecislik
geciste
gecisten
gecit
gecme
gecmek
gecmesin
gecmeye
gecmeyi
gecmez
gecmis
gecmise
gecmisi
gecmiste
gecse
gecsin
gecti
gectigi
gectigimiz
gectigini
gectik
gectikce
gectikten
gectiler
gectim
gectiyse
geldi
geldik
geldiler
geldim
geldin
gelecege
gelecegin
gelecekte
gelen
gelene
gelenek
geleneksel
geleni
gelenler
geler
gelin
gelince
gelindi
gelindiler
gelinen
gelinince
gelinip
gelinme
gelinmesin
gelinmeye
gelinmeyi
gelinse
gelinsin
gelip
gelir
gelirim
gelirken
gelirler
gelirse
gelis
gelisen
gelisim
gelisimi
gelisme
gelismeler
gelismis
gelistirme
geliyoruz
gelme
gelmediler
gelmek
gelmeme
gelmemesin
gelmemeye
gelmemeyi
gelmen
gelmendi
gelmendiler
gelmenen
gelmenince
gelmenip
gelmenir
gelmenme
gelmenmesin
gelmenmeye
gelmenmeyi
gelmenmis
gelmense
gelmensin
gelmer
gelmese
gelmesin
gelmeye
gelmeyen
gelmeyi
gelmeyince
gelmeyip
gelmez
gelmis
gelse
gelsin
geminin
gemisi
gencler
genclere
genclik
genelde
genelkurmay
genellikle
genetik
genis
genisletmeyi
genislige
genisligin
genisligine
genisligini
genisliginin
genisligiyle
genislik
genislikle
genislikler
genisliklerde
genisliklere
genislikli
genisliklik
genislikte
genislikten
gercegi
gercek
gercekci
gercekler
gerceklesen
gerceklesende
gerceklesenden
gerceklesene
gercekleseni
gerceklesenin
gerceklesenine
gerceklesenini
gercekleseninin
gercekleseniyle
gerceklesenle
gerceklesenler
gerceklesenlerde
gerceklesenlere
gerceklesenli
gerceklesenlik
gercekleser
gerceklesil
gerceklesildiler
gerceklesilince
gerceklesilip
gerceklesilme
gerceklesilmesin
gerceklesilmeye
gerceklesilmeyi
gerceklesilse
gerceklesilsin
gerceklesince
gerceklesip
gerceklesir
gerceklesme
gerceklesmesin
gerceklesmeye
gerceklesmeyi
gerceklesmis
gerceklesse
gerceklessin
gerceklesti
gerceklestigi
gerceklestikten
gerceklestiler
gerceklestirdi
gerceklik
gercekte
gercekten
gerci
geregi
gerek
gerekcelendir
gerekcesini
gerekcesiyle
gereken
gereker
gerekil
gerekildiler
gerekilince
gerekilip
gerekilme
gerekilmesin
gerekilmeye
gerekilmeyi
gerekilse
gerekilsin
gerekince
gerekip
gerekir
gerekirse
gerekli
gereklidir
gerekme
gerekmesin
gerekmeye
gerekmeyi
gerekmis
gerekse
gereksin
gereksinim
gereksinimde
gereksinimden
gereksinime
gereksinimi
gereksinimin
gereksinimine
gereksinimini
gereksiniminin
gereksinimiyle
gereksinimle
gereksinimler
gereksinimlerde
gereksinimlere
gereksinimli
gereksinimlik
gerekti
gerektigi
gerektigini
gerektikten
gerektiler
gerektiren
gerektirir
geride
gerilim
gerisi
gerisini
geriye
getir
getirdi
getirdik
getirdiler
getiren
getirer
getiril
getirildiler
getirilince
getirilip
getirilme
getirilmesin
getirilmeye
getirilmeyi
getirilse
getirilsin
getirin
getirince
getirip
getirir
getirme
getirmesin
getirmeye
getirmeyi
getirmis
getirse
getirsin
gezegen
gezen
gibi
gibidir
gibiler
gibisin
gibiydi
gibiyim
gidelim
giden
gider
giderim
giderken
giderse
gidin
gidince
gidip
gidiyoruz
girdi
girdik
girdiler
girdim
girdisi
giren
girer
girerken
giril
girildiler
girilince
girilip
girilme
girilmesin
girilmeye
girilmeyi
girilse
girilsin
girin
girince
girip
girir
giris
girise
girisi
girisim
girisimi
girisin
girisine
girisini
girisinin
girisiyle
girisle
girisler
girislerde
girislere
girisli
girislik
giriste
giristen
girme
girmek
girmesin
girmeye
girmeyi
girmez
girmis
girse
girsin
gitar
gitme
gitmek
gitmem
gitmesin
gitmeye
gitmeyi
gitmez
gitmis
gitsin
gitti
gittigi
gittigim
gittigini
gittik
gittikce
gittiler
gittim
gittin
giyen
giyim
giymis
gizemli
gizledi
gizlediler
gizleme
gizlemesin
gizlemeye
gizlemeyi
gizlemis
gizlen
gizlendiler
gizlenen
gizlenince
gizlenip
gizlenme
gizlenmesin
gizlenmeye
gizlenmeyi
gizlenmis
gizlense
gizlensin
gizler
gizlerdi
gizlese
gizlesin
gizleyen
gizleyince
gizleyip
gizli
gizlice
gizlilik
gobek
gocmen
gogus
gokyuzu
gokyuzunde
golge
gomlek
gonder
gonderdi
gonderdiler
gonderen
gonderer
gonderil
gonderildiler
gonderilende
gonderilenden
gonderilene
gonderileni
gonderilenin
gonderilenine
gonderilenini
gonderileninin
gonderileniyle
gonderilenle
gonderilenler
gonderilenlerde
gonderilenlere
gonderilenli
gonderilenlik
gonderilince
gonderilip
gonderilme
gonderilmesin
gonderilmeye
gonderilmeyi
gonderilse
gonderilsin
gonderim
gonderimde
gonderince
gonderip
gonderir
gonderirsin
gonderme
gondermesin
gondermeye
gondermeyi
gondermis
gonderse
gondersin
gonul
gonullu
gordu
gordugum
gordugumuz
gordugunde
gorduk
gordukten
gorduler
gordum
gordun
gorduysen
gore
gorecegiz
gorelim
gorenler
gorer
gorev
gorevde
gorevden
goreve
gorevi
gorevine
gorevini
gorevler
gorevli
gorevlisi
gorme
gormedigin
gormedim
gormediysen
gormek
gormelisin
gormesin
gormeye
gormeyi
gormez
gormezden
gormus
gorsel
gorsun
gorul
goruldugunde
goruldukten
gorulduler
gorulen
gorulme
gorulmesin
gorulmeye
gorulmeyi
gorulse
gorulsun
gorulunce
gorulup
gorulurse
gorun
gorunce
gorundu
gorundugunde
gorundukten
gorunduler
gorunen
goruner
gorunme
gorunmesin
gorunmeye
gorunmeyi
gorunse
gorunsun
goruntu
goruntuler
goruntusu
gorunul
gorunuldugunde
gorunuldukten
gorunulduler
gorunulen
gorunulme
gorunulmesin
gorunulmeye
gorunulmeyi
gorunulse
gorunulsun
gorunulunce
gorunulup
gorunum
gorunumu
gorununce
gorunup
gorup
gorur
gorurse
gorursun
gorus
gorusme
gorusu
gorusuruz
goruyoruz
goster
gosterdi
gosterdiler
gosteren
gosterer
gosteri
gosteril
gosterildiler
gosterilince
gosterilip
gosterilme
gosterilmesin
gosterilmeye
gosterilmeyen
gosterilmeyi
gosterilse
gosterilsin
gosterin
gosterince
gosterip
gosterir
gosterirsin
gosterisi
gosterme
gostermesin
gostermeye
gostermeyi
gostermis
gosterse
gostersin
goturdu
goturur
govde
govdeler
gozaltina
gozde
gozden
gozle
gozlem
gozlenen
gozlenende
gozlenenden
gozlenene
gozleneni
gozlenenin
gozlenenine
gozlenenini
gozleneninin
gozleneniyle
gozlenenle
gozlenenler
gozlenenlerde
gozlenenlere
gozlenenli
gozlenenlik
gozler
gozlerim
gozlerimi
gozlu
goztepe
gozum
gozumun
gozun
gozunde
gozune
gozunu
gozyasi
grafik
gruba
grubu
grubun
grubuna
grubunda
gruplar
grupta
gucler
guclu
gucun
gucune
gucunu
gumruk
gumus
gunah
gunaydin
guncel
guncelle
guncelledi
guncellediler
guncelleme
guncellemesin
guncellemeye
guncellemeyi
guncellemis
guncellen
guncellendiler
guncellenen
guncellenince
guncellenip
guncellenme
guncellenmesin
guncellenmeye
guncellenmeyi
guncellenmis
guncellense
guncellensin
gunceller
guncellese
guncellesin
guncelleyen
guncelleyince
guncelleyip
gunde
gundem
gundeme
gunden
gundur
gunduz
gunesin
guney
guneydogu
guneye
gunku
gunler
gunlerde
gunluk
gunum
gunumuz
gunumuzde
gunumuze
gunun
gununde
gunune
gununu
gurultu
gurur
guven
guvenli
guvenligine
guvenligini
guvenlik
guzel
guzeldi
guzeldir
guzeli
guzelim
guzeller
guzellik
guzelmis
guzelsin
haberdar
haberi
haberim
haberin
haberler
hacmi
hadis
hafif
hafiza
hafta
haftada
haftadir
haftalik
haftanin
haftasi
haftaya
hakaret
hakem
hakikaten
hakki
hakkim
hakkimda
hakkin
hakkina
hakkinda
hakkini
haklar
hakli
haklisin
haksiz
haksizlik
halbuki
halde
haline
halini
haliyle
halka
halki
halkin
halkina
halkinin
haluk
hamile
hangi
hangisi
hanim
hanimefendi
hapis
hapse
hareket
harekete
hareketi
hareketin
hareketler
hareketli
harfi
haric
harici
harika
harita
haritasi
hasar
hassas
hassasiyeti
hassasiyetindeyse
hassasiyetli
hastaligin
hastalik
hastaliklar
hastane
hastanede
hastanesi
hastaneye
hastanin
hastasi
hata
hatada
hatadan
hatadir
hatalar
hatalarda
hatali
hatalida
hatalidan
hatalidir
hatalik
hatalilar
hatalilarda
hatalili
hatalilik
hatalinin
hatalisi
hatalisina
hatalisini
hatalisinin
hataliya
hataliyi
hataliyla
hatanin
hatasi
hatasina
hatasini
hatasinin
hatasiysa
hataya
hatayi
hatayla
hatip
hatira
hatirla
hatti
hatun
havaalani
havacilik
havada
havadan
havale
havali
havalimani
havasi
havaya
havayolu
havuz
hayal
hayalet
hayali
hayalini
hayata
hayati
hayatim
hayatima
hayatimda
hayatimi
hayatimin
hayatin
hayatina
hayatinda
hayatini
hayatinin
hayatta
hayattan
haydar
haydi
hayir
hayirli
hayli
hayran
hayvan
hayvanat
hayvancilik
hayvanlar
hazine
hazir
haziran
haziriz
hazirladi
hazirladilar
hazirlamadan
hazirlamasin
hazirlamaya
hazirlamayi
hazirlamis
hazirlan
hazirlanan
hazirlandi
hazirlandilar
hazirlanip
hazirlanma
hazirlanmadan
hazirlanmak
hazirlanmasin
hazirlanmaya
hazirlanmayi
hazirlanmis
hazirlansa
hazirlansin
hazirlar
hazirlasa
hazirlasin
hazirlayan
hazirlayip
hazirlik
hazirliyorsun
hedef
hedefe
hedefi
hedefinin
hediye
hediyesi
hekim
helal
helikopter
hemde
hemen
hemsire
henuz
hepimiz
hepimizi
hepimizin
hepinize
hepinizi
hepinizin
hepsi
hepsine
hepsini
hepsinin
hergun
herhalde
herhangi
herif
herkes
herkese
herkesi
herkesin
herkesten
herseyi
herseyin
hesaba
hesabi
hesabini
hesap
hesapla
hesapladi
hesapladilar
hesaplamadan
hesaplamasin
hesaplamaya
hesaplamayi
hesaplamis
hesaplan
hesaplanan
hesaplandi
hesaplandilar
hesaplanip
hesaplanma
hesaplanmadan
hesaplanmak
hesaplanmasin
hesaplanmaya
hesaplanmayi
hesaplanmis
hesaplansa
hesaplansin
hesaplar
hesaplasa
hesaplasin
hesaplayan
hesaplayip
heyecan
heyecanla
heyecanli
heyeti
heykel
hic
hicbir
hicbiri
hicbirinin
hikaye
hikayesi
hikayesini
hilmi
hindistan
hirsiz
hirsizlik
hisse
hissettim
hissi
hitap
hiyerarsi
hiyerarsik
hizla
hizli
hizlica
hizmet
hizmete
hizmeti
hizmetler
hocam
hocasi
hoscakal
hosgeldin
hosuma
hosuna
hucre
hucreye
hucum
hukuk
hukuki
hukuku
hukumet
hukumeti
hukumetin
hurriyet
huzur
huzurlu
ibadet
ibaret
icecek
icerde
iceren
iceri
iceride
icerige
icerigi
icerigin
icerigine
icerigini
iceriginin
icerigiyle
icerik
icerikle
icerikler
iceriklerde
iceriklere
icerikli
iceriklik
icerikte
icerikten
icerir
icidir
icimde
icimden
icime
icin
icinde
icindekiler
icindekine
icindeyse
icindir
icine
icini
icleri
icmek
icten
idare
idaresi
idari
iddaa
iddia
iddiasi
ifade
ifadesi
ifadeye
iflas
igrenc
ihanet
ihbar
ihlal
ihmal
ihrac
ihracat
ihtimal
ihtimalle
ihtiyac
ihtiyaci
ihtiyacim
ihtiyacimiz
ihtiyacin
ikamet
iki
ikili
ikinci
ikincisi
ikinciyi
ikisi
ikisini
ikisinin
ikiye
iklim
iktidar
iktidara
iktidari
iktisadi
iktisat
ilaci
ilaclar
ilahi
ilahiyat
ilani
ilave
ilcede
ilcesi
ilcesine
ile
ileri
ileride
ileriye
ilerledi
ilerlediler
ilerleme
ilerlemesin
ilerlemeye
ilerlemeyi
ilerlemis
ilerlen
ilerlendiler
ilerlenen
ilerlenince
ilerlenip
ilerlenme
ilerlenmesin
ilerlenmeye
ilerlenmeyi
ilerlenmis
ilerlense
ilerlensin
ilerler
ilerlese
ilerlesin
ilerleyen
ilerleyince
ilerleyip
iletisim
iletisime
ilgilenen
ilgili
ilginc
ilgisi
ilgisini
ilinde
iliski
iliskiler
iliskili
iliskin
iliskisi
iliskiye
iliskiyi
ilk
ilkogretim
ilkokul
imkan
imkani
imparator
inanan
inanc
inanci
inanin
inanir
inaniyoruz
inanmak
incele
inceledi
incelediler
inceleme
incelemen
incelemesin
incelemeye
incelemeyi
incelemis
incelen
incelendiler
incelenen
incelenince
incelenip
incelenme
incelenmesin
incelenmeye
incelenmeyi
incelenmis
incelense
incelensin
inceler
incelese
incelesin
inceleyen
inceleyince
inceleyip
indan
indirim
infaz
ingiliz
ingilizce
inkar
insaat
insaati
insallah
insan
insana
insani
insanin
insanlar
insanlarda
insanlarla
insanligin
insanlik
internete
internetli
internette
internetten
intihar
intikam
iptal
iptalan
iptalar
iptaldi
iptaldilar
iptalin
iptalinan
iptalindi
iptalindilar
iptalinip
iptalinma
iptalinmadan
iptalinmak
iptalinmasin
iptalinmaya
iptalinmayi
iptalinsa
iptalinsin
iptalip
iptalir
iptalma
iptalmadan
iptalmak
iptalmasin
iptalmaya
iptalmayi
iptalmis
iptalsa
iptalsin
irade
irtibat
isabet
isaret
isarete
isareti
isaretin
isaretine
isaretini
isaretinin
isaretiyle
isaretle
isaretledi
isaretlediler
isaretleme
isaretlemesin
isaretlemeye
isaretlemeyi
isaretlemis
isaretlen
isaretlendiler
isaretlenen
isaretlenince
isaretlenip
isaretlenme
isaretlenmesin
isaretlenmeye
isaretlenmeyi
isaretlenmis
isaretlense
isaretlensin
isaretler
isaretlerde
isaretlere
isaretlese
isaretlesin
isaretleyen
isaretleyince
isaretleyip
isaretli
isaretlik
isarette
isaretten
isgal
isigi
isigin
isiginda
isim
isimiz
isimler
isimli
isine
isini
isiniz
isinle
iskeleti
iskeletle
iskence
iskender
islak
isledi
islediler
islem
islemde
islemden
isleme
islemesin
islemeye
islemeyi
islemi
islemin
islemine
islemini
isleminin
islemis
islemiyle
islemle
islemler
islemlerde
islemlere
islemli
islemlik
islen
islendiler
islenen
islenince
islenip
islenme
islenmesin
islenmeye
islenmeyi
islenmis
islense
islensin
islere
isleri
islese
islesin
isletim
isletme
isleyen
isleyince
isleyip
ismin
ismini
isminin
ispanyol
ispat
israil
israr
issiz
issizlik
istasyon
istasyonu
istatistik
istedi
istedigim
istedigimi
istedigimiz
istedigin
istedik
istediler
istedim
istegi
istek
istekte
isteme
istemem
istemesin
istemeye
istemeyen
istemeyi
istemezsin
istemis
istemiyoruz
isten
istendi
istendiler
istenen
istenince
istenip
istenir
istenme
istenmesin
istenmeye
istenmeyi
istenmis
istense
istensin
isterdim
isterim
isteriz
isterse
istersen
isterseniz
istersin
istese
istesin
isteyen
isteyenler
isteyince
isteyip
istifa
istihbarat
istihdam
istiklal
istikrar
istiyordum
istiyorlar
istiyorsan
istiyorsaniz
istiyorsun
istiyoruz
isvec
isyan
itaat
italyan
ithal
itibar
itibaren
itibariyla
itibariyle
itiraf
itiraz
ittifak
iyice
iyidir
iyiler
iyilik
iyisi
iyisini
iyiydi
iyiyim
iyle
izinler
izinli
izledi
izlediler
izledim
izleme
izlemesin
izlemeye
izlemeyi
izlemis
izlen
izlendiler
izlenen
izlenince
izlenip
izlenme
izlenmesin
izlenmeye
izlenmeyi
izlenmis
izlense
izlensin
izler
izleri
izlerken
izlese
izlesin
izleyen
izleyici
izleyicide
izleyiciden
izleyiciler
izleyicilerde
izleyicilere
izleyicili
izleyicilik
izleyicinin
izleyicisi
izleyicisine
izleyicisini
izleyicisinin
izleyiciye
izleyiciyi
izleyiciyle
izleyin
izleyince
izleyip
izmit
jandarma
japonya
kablo
kabulden
kacak
kacan
kacar
kaci
kacirir
kacis
kacmak
kacti
kadar
kadardir
kadariyla
kaderi
kadin
kadina
kadini
kadinim
kadinin
kadinla
kadinlar
kadro
kadrosu
kadrosuna
kadroya
kafam
kafama
kafamda
kafami
kafana
kafasi
kafasina
kafasini
kafayi
kagidi
kagit
kahraman
kahramani
kahvalti
kahve
kahverengi
kalabalik
kalan
kalanlar
kalar
kalbi
kalbim
kalbimi
kalbin
kalbine
kalbini
kaldi
kaldik
kaldilar
kaldim
kaldiran
kaldirar
kaldirdi
kaldirdilar
kaldiril
kaldirilan
kaldirildilar
kaldirilip
kaldirilma
kaldirilmadan
kaldirilmak
kaldirilmasin
kaldirilmaya
kaldirilmayi
kaldirilsa
kaldirilsin
kaldirip
kaldirir
kaldirma
kaldirmadan
kaldirmak
kaldirmasin
kaldirmaya
kaldirmayi
kaldirmis
kaldirsa
kaldirsin
kaleci
kalem
kaleme
kalesi
kalici
kalifikasyon
kalinan
kalindi
kalindilar
kalinip
kalinma
kalinmadan
kalinmak
kalinmasin
kalinmaya
kalinmayi
kalinsa
kalinsin
kalip
kalir
kalirsa
kalite
kaliteli
kalitesi
kalkan
kalkinma
kalkip
kalkti
kalma
kalmadan
kalmak
kalmasin
kalmaya
kalmayi
kalmaz
kalmis
kalsa
kalsin
kampanya
kampanyasi
kampi
kamyon
kanali
kanalinda
kanat
kanit
kaniti
kanitin
kanitiyla
kanitla
kanitlar
kanka
kanli
kanser
kanseri
kanun
kanuni
kanunu
kapagi
kapak
kapali
kapaliyken
kapanan
kapanar
kapandi
kapandilar
kapanil
kapanilan
kapanildilar
kapanilip
kapanilma
kapanilmadan
kapanilmak
kapanilmasin
kapanilmaya
kapanilmayi
kapanilsa
kapanilsin
kapanip
kapanirken
kapanis
kapanisa
kapanisi
kapanisin
kapanisina
kapanisini
kapanisinin
kapanisla
kapanislar
kapanislarda
kapanisli
kapanislik
kapanista
kapanistan
kapanma
kapanmadan
kapanmak
kapanmasin
kapanmaya
kapanmayi
kapanmis
kapansa
kapansin
kapasitesi
kapat
kapatan
kapatar
kapatil
kapatilan
kapatildilar
kapatilip
kapatilma
kapatilmadan
kapatilmak
kapatilmasin
kapatilmaya
kapatilmayi
kapatilsa
kapatilsin
kapatin
kapatip
kapatir
kapatma
kapatmadan
kapatmak
kapatmasin
kapatmaya
kapatmayi
kapatmis
kapatsa
kapatsin
kapatti
kapattigi
kapattiginda
kapattiktan
kapattilar
kapattiysa
kapattiysan
kapida
kapidan
kapilar
kapinin
kapisi
kapisini
kapiya
kapiyi
kapli
kapsama
kapsamada
kapsamadan
kapsamalar
kapsamalarda
kapsamalik
kapsamanin
kapsamasina
kapsamasinin
kapsamaya
kapsamayi
kapsamayla
kapsaminda
kapsamli
kapsayan
kaptan
karaciger
karadeniz
karakter
karakteri
karakterini
karaman
karanlik
karanlikta
karar
karara
karari
kararini
karariyla
kararlar
kararlastir
kararli
karayolu
karbon
kardes
kardesi
kardesim
kardesinin
kardesler
kardeslerim
kardeslik
kargo
karisi
karisik
karisimi
karisini
karisti
kariyer
karmasik
karsi
karsilastir
karsilastiran
karsilastirar
karsilastirdi
karsilastirdilar
karsilastiril
karsilastirilan
karsilastirildilar
karsilastirilip
karsilastirilma
karsilastirilmadan
karsilastirilmak
karsilastirilmasin
karsilastirilmaya
karsilastirilmayi
karsilastirilsa
karsilastirilsin
karsilastirip
karsilastirir
karsilastirma
karsilastirmada
karsilastirmadan
karsilastirmak
karsilastirmalar
karsilastirmalarda
karsilastirmalik
karsilastirmanin
karsilastirmasin
karsilastirmasina
karsilastirmasinin
karsilastirmaya
karsilastirmayi
karsilastirmayla
karsilastirmis
karsilastirsa
karsilastirsin
karsiliginda
karsiligini
karsilik
karsilikli
karsima
karsin
karsinizda
karsisina
karsiti
karsiya
karsiyaka
kartal
karti
kasaba
kasabanin
kasimpasa
katar
katil
katilan
katili
katilim
katilimci
katilimi
katilimiyla
katilma
katilmak
katinda
katki
katkida
katkisi
katli
katliami
katmandir
katmani
katolik
kavga
kavram
kavrami
kayan
kaybeden
kaybetme
kaybetmis
kaybetti
kaybettigi
kaybettik
kaybettim
kaybi
kaybolan
kaybolmasin
kayda
kaydeder
kaydet
kaydeten
kaydeter
kaydetil
kaydetildiler
kaydetilince
kaydetilip
kaydetilme
kaydetilmesin
kaydetilmeye
kaydetilmeyi
kaydetilse
kaydetilsin
kaydetince
kaydetip
kaydetir
kaydetme
kaydetmesin
kaydetmeye
kaydetmeyi
kaydetmis
kaydetse
kaydetsin
kaydetti
kaydettigi
kaydettikten
kaydettiler
kaydi
kaydinda
kaydinin
kaydiran
kaydirar
kaydirdi
kaydirdilar
kaydiril
kaydirilan
kaydirildilar
kaydirilip
kaydirilma
kaydirilmadan
kaydirilmak
kaydirilmasin
kaydirilmaya
kaydirilmayi
kaydirilsa
kaydirilsin
kaydirip
kaydirir
kaydirma
kaydirmadan
kaydirmak
kaydirmasin
kaydirmaya
kaydirmayi
kaydirmis
kaydirsa
kaydirsin
kayida
kayidi
kayidin
kayidina
kayidinda
kayidini
kayidinin
kayidiyla
kayip
kayit
kayitla
kayitlar
kayitlarda
kayitli
kayitlik
kayitta
kayittan
kaynagi
kaynak
kaynaklanan
kaynaklar
kaynakli
kazakistan
kazanan
kazandi
kazandim
kazandiran
kazanma
kazanmak
kazanmaya
kazanmis
kazasi
kelebek
kelime
kelimeler
kelimesinin
kemer
kemik
kenar
kenara
kenarda
kenardan
kenari
kenarin
kenarina
kenarinda
kenarini
kenarinin
kenariyla
kenarla
kenarlar
kenarlarda
kenarli
kenarlik
kendi
kendim
kendimden
kendime
kendimi
kendimiz
kendimize
kendimizi
kendin
kendine
kendini
kendinize
kendinizi
kendisi
kendisine
kendisini
kendisinin
kendisiyle
kenti
kentin
kentsel
kentte
kere
keser
kesif
kesildiler
kesiler
kesilin
kesilince
kesilindi
kesilindiler
kesilinen
kesilinince
kesilinip
kesilinme
kesilinmesin
kesilinmeye
kesilinmeyi
kesilinse
kesilinsin
kesilip
kesilirse
kesilme
kesilmesin
kesilmeye
kesilmeyi
kesilse
kesilsin
kesim
kesin
kesinlesen
kesinleser
kesinlesil
kesinlesildiler
kesinlesilince
kesinlesilip
kesinlesilme
kesinlesilmesin
kesinlesilmeye
kesinlesilmeyi
kesinlesilse
kesinlesilsin
kesinlesince
kesinlesip
kesinlesir
kesinlesme
kesinlesmesin
kesinlesmeye
kesinlesmeyi
kesinlesmis
kesinlesse
kesinlessin
kesinlesti
kesinlestigi
kesinlestikten
kesinlestiler
kesinlikle
kesip
keske
kesme
kesmede
kesmek
kesmeler
kesmelerde
kesmelere
kesmelik
kesmenin
kesmesinin
kesmeye
kesmeyi
kesmeyle
keyfi
keyfini
keyif
keyifli
kez
kibar
kibris
kilan
kilicdaroglu
kilise
kilit
kilitle
kilitledi
kilitlediler
kilitleme
kilitlemesin
kilitlemeye
kilitlemeyi
kilitlemis
kilitlen
kilitlendiler
kilitlenen
kilitlenince
kilitlenip
kilitlenme
kilitlenmesin
kilitlenmeye
kilitlenmeyi
kilitlenmis
kilitlense
kilitlensin
kilitler
kilitlersin
kilitlese
kilitlesin
kilitleyen
kilitleyince
kilitleyip
kilitliyse
kimdir
kimin
kiminle
kimler
kimligini
kimlik
kimse
kimsenin
kimseye
kimseyi
kimseyle
kimsin
kimya
kimyasal
kipin
kipine
kipini
kipinin
kipiyle
kiple
kipler
kiplerde
kiplere
kipli
kiplik
kipsiz
kipte
kipten
kiralik
kiraz
kirdi
kirik
kirikligina
kirim
kirli
kirmizi
kirsal
kisa
kisaca
kisacasi
kisiden
kisiler
kisilere
kisilik
kisim
kisin
kisinin
kisisel
kisiye
kisiyi
kisiyle
kismen
kismi
kismina
kisminda
kismini
kisminin
kitabi
kitabin
kitabinda
kitabini
kitap
kitaplar
kitapta
kitle
kiyafet
kiyamet
kiyasla
kiymetli
kizgin
kizil
kizilay
kizim
kizin
kizini
kizinin
kizla
kizlar
kizlarla
klasik
klasor
klasorde
klasorden
klasordur
klasore
klasorle
klasorler
klasorlerde
klasorlere
klasorlu
klasoru
klasorun
klasorunde
klasorunden
klasorune
klasorunu
klasoruyle
klavye
koalisyon
kocaman
kocasi
kodda
koddan
kodlar
kodunuzu
kofte
kokenli
koklu
kokusu
kokusunu
kolay
kolayca
kolaydir
koleji
koltuk
kombine
komedi
komik
komisyon
komisyonu
komitesi
komple
komplo
komsu
komunist
komur
komuta
komutan
komutani
komutlar
komuttan
komutu
komutun
komutunu
konak
konferans
konferansi
kongre
kongresi
konser
konseri
konseyi
kontrol
kontrole
kontroleten
kontroleter
kontroletil
kontroletildiler
kontroletilince
kontroletilip
kontroletilme
kontroletilmesin
kontroletilmeye
kontroletilmeyi
kontroletilse
kontroletilsin
kontroletince
kontroletip
kontroletir
kontroletme
kontroletmesin
kontroletmeye
kontroletmeyi
kontroletmis
kontroletse
kontroletsin
kontroletti
kontrolettigi
kontrolettikten
kontrolettiler
kontrolu
kontrolunu
konuda
konuk
konular
konularda
konulu
konum
konumu
konus
konusalim
konusan
konusma
konusmak
konusmaya
konusmayi
konustu
konustuk
konusu
konusulan
konusunda
konusunu
konusup
konusur
konusurken
konut
konuya
konuyla
konuyu
koparsa
kopegi
kopegin
kopek
kopekler
kopru
koprusu
kopya
kopyala
kopyaladi
kopyaladilar
kopyalamadan
kopyalamasin
kopyalamaya
kopyalamayi
kopyalamis
kopyalan
kopyalanan
kopyalandi
kopyalandilar
kopyalanip
kopyalanma
kopyalanmadan
kopyalanmak
kopyalanmasin
kopyalanmaya
kopyalanmayi
kopyalanmis
kopyalansa
kopyalansin
kopyalar
kopyalasa
kopyalasin
kopyalayan
kopyalayip
korfez
korkak
korkma
korku
korkunc
korkusu
korsan
korudu
koruduktan
korudular
koruma
korumadan
korumak
korumasin
korumaya
korumayi
korumus
korun
korunan
korundu
korunduktan
korundular
korunma
korunmadan
korunmak
korunmasin
korunmaya
korunmayi
korunsa
korunsun
korunup
korur
korusa
korusun
koruyan
koruyucu
koruyup
kosan
kosede
kosma
kosmadan
kosmak
kosmasin
kosmaya
kosmayi
kosmaz
kosmus
kossa
kossun
kostu
kostugu
kostugunda
kostuktan
kostular
kosturan
kosturar
kosturdu
kosturduktan
kosturdular
kosturma
kosturmadan
kosturmak
kosturmasin
kosturmaya
kosturmayi
kosturmus
kostursa
kostursun
kosturul
kosturulan
kosturulduktan
kosturuldular
kosturulma
kosturulmadan
kosturulmak
kosturulmasin
kosturulmaya
kosturulmayi
kosturulsa
kosturulsun
kosturulup
kosturup
kosturur
kosuda
kosudan
kosul
kosula
kosulan
kosular
kosularda
kosulda
kosuldan
kosulduktan
kosuldular
kosulla
kosullar
kosullarda
kosullu
kosulma
kosulmadan
kosulmak
kosulmasin
kosulmaya
kosulmayi
kosulsa
kosulsun
kosulu
kosulun
kosuluna
kosulunda
kosulunu
kosulup
kosuluyla
kosup
kosur
kosusu
kosusuna
kosusunda
kosusunu
kosuya
kosuyu
kotusu
kotuye
koyan
koyar
koyde
koydu
koyduktan
koydular
koydum
koylu
koyma
koymadan
koymak
koymasin
koymaya
koymayi
koymaz
koymus
koysa
koysun
koyul
koyulan
koyulduktan
koyuldular
koyulma
koyulmadan
koyulmak
koyulmasin
koyulmaya
koyulmayi
koyulsa
koyulsun
koyulup
koyun
koyunde
koyup
koyur
krali
kralice
kralicesi
kralin
kraliyet
kredi
krizi
kronik
kucucuk
kucuk
kucukken
kudus
kufur
kulesi
kullan
kullanan
kullanar
kullandi
kullandigin
kullandilar
kullanici
kullanicilar
kullanil
kullanilan
kullanildilar
kullanilip
kullanilma
kullanilmadan
kullanilmak
kullanilmasin
kullanilmaya
kullanilmayi
kullanilsa
kullanilsin
kullanim
kullanima
kullanimi
kullanimiyla
kullanin
kullanip
kullaniyorsan
kullanma
kullanmadan
kullanmadigin
kullanmak
kullanmasin
kullanmaya
kullanmayan
kullanmayi
kullanmis
kullansa
kullansin
kulturel
kulturu
kulubu
kulubun
kulup
kupasi
kurabiye
kural
kurali
kuralina
kurallar
kuran
kurar
kurban
kurdu
kurduktan
kurdular
kurek
kuresel
kurgu
kurma
kurmadan
kurmak
kurmasin
kurmaya
kurmayi
kurmaz
kurmus
kursa
kursun
kurtarma
kurtarmak
kurtce
kurtlar
kurtler
kurtulmak
kurtulus
kurucu
kurucusu
kurul
kurulan
kurulduktan
kuruldular
kurulma
kurulmadan
kurulmak
kurulmasin
kurulmaya
kurulmayi
kurulsa
kurulsun
kurulu
kurulum
kurulumda
kurulup
kurulus
kuruluslar
kurulusu
kurum
kurumlar
kurumsal
kurumu
kurup
kurur
kurus
kuslar
kusura
kutlu
kutsal
kutuphane
kutuphanesinin
kutusu
kuvvet
kuvvetli
kuyruga
kuyrugu
kuyrugun
kuyruguna
kuyrugunda
kuyrugunu
kuyruguyla
kuyruk
kuyrukla
kuyruklar
kuyruklarda
kuyruklu
kuyrukta
kuyruktan
kuzey
kuzeye
laboratuvar
lanet
lastik
layik
lazim
lehine
lerde
lerin
lezbiyen
lezzetli
lider
lideri
liderlik
ligde
ligin
liralik
liraya
lisans
lisesi
listede
listeden
listele
listeler
listelerde
listelere
listeli
listelik
listende
listene
listesi
listesidir
listesine
listesini
listesinin
listeye
listeyi
listeyle
logda
londra
lutfen
maalesef
macera
macin
macina
macinda
macini
macinin
maclar
macta
madalya
madde
maddeler
maddenin
maddesi
madem
maden
mafya
magara
magdur
maglup
mahalle
mahallede
mahallesi
mahalli
mahkeme
mahkemeye
mahkum
mahrum
makale
makam
makarna
makine
makinede
makineden
makinesi
makrolar
maksimum
makul
makyaj
maliye
maliyeti
maltepe
malzeme
malzemeler
manevi
mantik
mantikli
manyak
manyetik
manzara
marka
markasi
marsi
maruz
masaj
masal
maske
maskesini
maskeyi
masum
matematik
matris
matrisi
mayis
mecbur
meclis
meclise
meclisi
mecliste
medeni
medeniyet
medya
medyada
medyanin
mekan
mekani
meksika
mektubu
mektup
melih
memleketi
memnun
memur
memuru
menderes
mensubu
merak
meral
merdiven
merhaba
merhabalar
merhamet
merkez
merkeze
merkezi
merkezine
merkezinin
merkezli
mermer
mermi
mesafe
mesafede
mesai
mesaj
mesaja
mesajda
mesajdan
mesaji
mesajin
mesajina
mesajinda
mesajini
mesajinin
mesajiyla
mesajla
mesajlar
mesajlarda
mesajli
mesajlik
mesela
mesele
meselesi
mesgul
meshur
meslek
mesleki
mesru
metindekini
metinle
metinlerde
metni
metnidir
metnini
metniyle
metrelik
mevcut
mevcuttur
mevlana
mevsim
mevsimi
meydana
meydani
meyve
mezar
mezun
mezunu
midir
mikro
mikrosaniye
miktar
miktarda
miktari
milleti
milletimizin
milletin
milletler
milletvekili
milliyet
milliyetci
milyar
milyon
milyonlarca
mimar
mimari
mimarlik
minik
miras
misafir
misin
misir
miydi
miyim
miyiz
mizah
modelde
modele
modeli
modelle
modelleme
moskova
motorlu
motoru
muamele
muazzam
mubarek
mucadele
mucadelesi
mucadeleye
mucize
mudahale
mudur
muduru
muglak
muhabbet
muhafaza
muhakkak
muhalefet
muhalif
muharrem
muhendis
muhendisi
muhendisine
muhendisisin
muhendislik
muhendissin
muhim
muhtac
muhtar
muhtemel
muhtemelen
muhtesem
mukemmel
multeci
mumkun
mumkundur
mumkunse
musaade
musait
musluman
muslumanlar
musteri
musun
mutfagi
mutfak
muthis
mutlak
mutlaka
mutlu
mutluyum
mutsuz
muydu
muyum
muyuz
muzesi
muzigi
muzigin
naber
nakit
nakliye
namazi
nasil
nasilsa
nasilsin
nasip
nazik
necdet
necip
neden
nedeni
nedenini
nedeniyle
nedenle
nedense
nedir
nefes
nefis
nefret
negatif
nehir
nehri
neler
nemli
nerde
nerden
nerdeyse
nerede
nereden
neredeyse
neresi
nereye
neseli
nesil
nesli
nesne
nesnesini
nesneyi
neydi
neyin
neymis
neyse
nicin
nihai
nihayet
nilufer
nitekim
niyet
niyetli
nobet
nokta
noktada
noktali
noktasi
noktasina
noktaya
noktayla
normalde
normaldir
notlarim
notuna
nufus
nufusu
nukleer
numara
numarali
numarasi
numarasini
ocagi
odada
odasi
odasina
odaya
odeme
odemek
odullu
odulu
odulunu
ofisi
ogleden
oglen
oglum
oglunu
ogren
ogrenci
ogrenciler
ogrencilere
ogrencisi
ogrendi
ogrendik
ogrendim
ogrenen
ogrenim
ogrenme
ogretim
ogretmen
ogretmeni
ogretmenler
ogretmenlik
oksijen
oktay
okudu
okudugun
okuduktan
okudular
okudum
okula
okulda
okuldan
okullar
okullarda
okulu
okulun
okuma
okumada
okumadan
okumak
okumasin
okumaya
okumayi
okumaz
okumus
okunan
okunana
okunanda
okunandan
okunani
okunanin
okunanina
okunaninda
okunanini
okunaninin
okunaniyla
okunanla
okunanlar
okunanlarda
okunanli
okunanlik
okundu
okunduktan
okundular
okunma
okunmadan
okunmak
okunmasin
okunmaya
okunmayan
okunmayi
okunsa
okunsun
okunup
okunur
okur
okurken
okusa
okusun
okuyamazsin
okuyan
okuyor
okuyun
okuyup
okyanus
olabildigince
olabilecekler
olabilirdi
olabilirim
olabilirler
olabilirsin
olacagim
olacagina
olacagiz
olacak
olacaklar
olacaksin
olacakti
olagan
olaganustu
olalim
olamaz
olamazsin
olan
olana
olanak
olani
olanin
olanlar
olarak
olasi
olay
olaya
olaydan
olayi
olayim
olayin
olaylar
olcekli
olcen
olcenler
olcer
olcme
olcmek
olcmesin
olcmeye
olcmeyen
olcmeyi
olcmez
olcmezsin
olcmus
olcse
olcsun
olctu
olctugu
olctugunde
olctukten
olctuler
olcude
olcudur
olcul
olculdugunde
olculdukten
olculduler
olculemeyen
olculen
olculenin
olculme
olculmesin
olculmeye
olculmeyi
olculse
olculsun
olculunce
olculup
olcum
olcumde
olcumden
olcume
olcumle
olcumler
olcumlerde
olcumlere
olcumlu
olcumu
olcumun
olcumunde
olcumunden
olcumune
olcumunu
olcumuyle
olcunce
olcup
olcur
oldu
oldugu
oldugum
oldugumu
oldugumuz
oldugumuzu
oldugun
olduguna
oldugunuzu
olduk
oldukca
olduktan
oldukten
oldular
oldum
oldun
oldurdu
olduren
oldurulen
oldurur
olene
olgun
olimpiyat
olmadan
olmadi
olmadigina
olmak
olmakla
olmaktan
olmali
olmam
olmamak
olmamiz
olman
olmanin
olmaniz
olmasa
olmasaydi
olmasi
olmasidir
olmasin
olmasina
olmasinin
olmaya
olmayan
olmayani
olmayi
olmaz
olmazdi
olmazsa
olmek
olmus
olsam
olsan
olsaydi
olsaydim
olsun
olumcul
olumden
olume
olumlu
olumu
olumun
olumunden
olumune
olunan
olunca
olundu
olunduktan
olundular
olunma
olunmadan
olunmak
olunmasin
olunmaya
olunmayi
olunsa
olunsun
olunup
olunur
olur
olurdu
olurken
olurlar
olursa
olursak
olursan
olursaniz
olursun
olurum
oluruz
olusan
olusar
olusma
olusmadan
olusmak
olusmasin
olusmaya
olusmayi
olusmazsa
olusmus
olussa
olussun
olustu
olustugu
olustugunda
olustuktan
olustular
olusturan
olusturar
olusturdu
olusturduktan
olusturdular
olusturma
olusturmadan
olusturmak
olusturmasin
olusturmaya
olusturmayi
olusturmus
olustursa
olustursun
olusturul
olusturulan
olusturulduktan
olusturuldular
olusturulma
olusturulmadan
olusturulmak
olusturulmasin
olusturulmaya
olusturulmayi
olusturulsa
olusturulsun
olusturulup
olusturup
olusturur
olusu
olusul
olusulan
olusulduktan
olusuldular
olusulma
olusulmadan
olusulmak
olusulmasin
olusulmaya
olusulmayi
olusulsa
olusulsun
olusulup
olusup
olusur
oluyor
oluyorlar
oluyorsun
oluyoruz
onaydan
onayini
onayla
onayladi
onayladigin
onayladilar
onaylamadan
onaylamasin
onaylamaya
onaylamayi
onaylamis
onaylan
onaylanan
onaylandi
onaylandilar
onaylanip
onaylanma
onaylanmadan
onaylanmak
onaylanmasin
onaylanmaya
onaylanmayi
onaylanmis
onaylansa
onaylansin
onaylar
onaylarsin
onaylasa
onaylasin
onaylayan
onaylayip
onceden
onceki
oncekide
oncekiden
oncekiler
oncekilerde
oncekilere
oncekili
oncekilik
oncekinin
oncekisi
oncekisine
oncekisini
oncekisinin
oncekiye
oncekiyi
oncekiyle
oncelige
onceligin
onceligine
onceligini
onceliginin
onceligiyle
oncelik
oncelikle
oncelikler
onceliklerde
onceliklere
oncelikli
onceliklik
oncelikte
oncelikten
oncesi
oncesine
ondan
onek
onemi
onemini
onemli
onemlidir
onemlisi
oner
onerdigin
oneriler
onerir
onerisi
onerme
onlar
onlara
onlarca
onlarda
onlari
onlarla
onunde
onunden
onune
onunla
onunu
onurlu
operasyon
operasyonu
orada
oradan
oranda
orani
oraninda
oranla
orasi
oraya
ordusu
organik
organizasyon
organizasyonu
orgut
orgutu
orgutun
orijinal
orjinal
ornege
ornegi
ornegin
ornegine
ornegini
orneginin
ornegiyle
ornek
ornekle
ornekledi
orneklediler
ornekleme
orneklemesin
orneklemeye
orneklemeyi
orneklemis
orneklen
orneklendiler
orneklenen
orneklenince
orneklenip
orneklenme
orneklenmesin
orneklenmeye
orneklenmeyi
orneklenmis
orneklense
orneklensin
ornekler
orneklerde
orneklere
orneklese
orneklesin
ornekleyen
ornekleyince
ornekleyip
ornekli
orneklik
ornekte
ornekten
ornektir
orospu
ortada
ortadan
ortadogu
ortagi
ortak
ortalik
ortam
ortama
ortamda
ortamdan
ortami
ortamin
ortamina
ortaminda
ortamini
ortaminin
ortamiyla
ortamla
ortamlar
ortamlarda
ortamli
ortamlik
ortasina
ortaya
orumcek
osmanli
oteki
otelde
otele
oteller
otesi
otobus
otobuse
otobusu
otomasyon
otomasyonu
otomobil
otomotiv
oturan
oturdu
oturma
oturmus
oturu
oturumda
oturumdan
oturup
ovme
oylece
oylesine
oyleyse
oynadi
oynama
oynamak
oynamaya
oynanan
oynandi
oynanmis
oynar
oynarken
oynayan
oyuna
oyuncak
oyuncu
oyuncular
oyuncusu
oyunda
oyunlar
oyunu
oyunun
oyununda
oyununu
ozbek
ozel
ozelligini
ozellik
ozellikle
ozellikler
ozete
ozeti
ozetin
ozetine
ozetini
ozetinin
ozetiyle
ozetle
ozetledi
ozetlediler
ozetleme
ozetlemesin
ozetlemeye
ozetlemeyi
ozetlemis
ozetlen
ozetlendiler
ozetlenen
ozetlenince
ozetlenip
ozetlenme
ozetlenmesin
ozetlenmeye
ozetlenmeyi
ozetlenmis
ozetlense
ozetlensin
ozetler
ozetlerde
ozetlere
ozetlese
ozetlesin
ozetleyen
ozetleyince
ozetleyip
ozetli
ozetlik
ozette
ozetten
ozgun
ozledim
padisah
pahali
paket
pakete
paketi
paketin
paketine
paketini
paketinin
paketininki
paketiyle
paketle
paketler
paketlerde
paketlere
paketli
paketlik
pakette
paketten
pantolon
papaz
paralar
paralel
parali
parametresinin
paranin
parasi
parasini
paraya
parayi
parayla
parca
parcada
parcadan
parcala
parcalar
parcalarda
parcali
parcalik
parcanin
parcasi
parcasina
parcasini
parcasinin
parcaya
parcayi
parcayla
parki
parlak
parmak
partiler
partili
partinin
partisi
partisinin
partiye
pasaport
pasif
patates
patlayici
paylasim
paylasimi
paylasimli
paylasmak
paylasti
paylastigi
pazar
pazari
pazarlik
pazartesi
pembe
penalti
pencere
perde
performans
performansi
periyoda
periyodu
periyodun
periyoduna
periyodunda
periyodunu
periyoduyla
periyot
periyotla
periyotlar
periyotlarda
periyotlu
periyotta
periyottan
persembe
personeli
pesine
peygamber
peynir
pilotla
pilottan
pirinc
pislik
pisman
pismanlik
piyano
piyasa
piyasaya
planda
plani
planlanan
plastik
platformu
polise
polisi
polisin
polisler
politikasi
populer
portakal
potansiyel
pozisyon
pozitif
pratik
prens
prenses
primitifi
primitifler
problemi
profesor
profesyonel
profili
programda
programi
programin
programina
programinda
programini
programinin
programlar
projeden
projeler
projende
projene
projenin
projenle
projesi
projeyle
protesto
protokolden
prova
psikoloji
psikolojik
puani
puanla
puanlamada
puanlamadan
puanlamalar
puanlamalarda
puanlamalik
puanlamanin
puanlamasina
puanlamasinin
puanlamaya
puanlamayi
puanlamayla
rabbim
radikal
radyasyon
radyo
ragmen
rahatca
rahip
rahmet
rakam
rakibi
rakip
randevu
rapor
raporladi
raporladilar
raporlamadan
raporlamasin
raporlamaya
raporlamayi
raporlamis
raporlan
raporlanan
raporlandi
raporlandilar
raporlanip
raporlanma
raporlanmadan
raporlanmak
raporlanmasin
raporlanmaya
raporlanmayi
raporlanmis
raporlansa
raporlansin
raporlar
raporlasa
raporlasin
raporlayan
raporlayip
raporu
rastgele
reddederse
reddedilirse
refah
referandum
referans
referansi
rehberi
rehin
rejim
rejimi
rekabet
reklam
rekor
rekoru
rektor
rengi
renkler
renkli
resetle
resim
resimler
resmen
resmi
resmini
ressam
restoran
reti
rette
rezil
riski
riskli
romantik
roportaj
ruhsal
ruhun
ruhunu
ruslar
rusvet
ruyalar
ruzgar
saadet
saata
saate
saati
saatin
saatina
saatinda
saatini
saatinin
saatiyla
saatla
saatlar
saatlarda
saatler
saatlerce
saatlerde
saatli
saatlik
saatta
saattan
saatte
saatten
saattir
sabaha
sabahi
sabahin
sabirli
sabit
sabiti
sabitler
sabitlerle
sacli
sacma
sadece
safak
sagir
sagladi
saglam
saglar
saglayan
saglayicilar
saglik
saglikli
sagol
sahada
sahane
sahasi
sahaya
sahibi
sahibine
sahip
sahiptir
sahis
sahit
sahne
sahnede
sahnesi
sahneye
sahsen
sahsi
sahte
sakat
sakin
sakiz
sakladi
sakladilar
saklamadan
saklamasin
saklamaya
saklamayi
saklamis
saklan
saklanan
saklandi
saklandilar
saklanip
saklanma
saklanmadan
saklanmak
saklanmasin
saklanmaya
saklanmayi
saklanmis
saklansa
saklansin
saklar
saklasa
saklasin
saklayan
saklayip
sakli
salak
saldirdi
saldirgan
saldiri
saldirida
saldirilar
saldirinin
saldirisi
saldiriya
saldiriyi
salonu
salonunda
samimi
sampiyon
sampiyonasi
sampiyonlar
sampiyonu
sanal
sanat
sanatci
sanatcisi
sanati
sanatlar
sanatsal
sanayi
sandalye
sandik
sandim
sanilmasin
sanirim
saniye
saniyede
sanki
sansi
sansini
sansli
sapan
sapik
saptadi
saptadilar
saptama
saptamadan
saptamak
saptamasin
saptamaya
saptamayi
saptamis
saptan
saptanan
saptandi
saptandilar
saptanip
saptanma
saptanmadan
saptanmak
saptanmasin
saptanmaya
saptanmayi
saptanmis
saptansa
saptansin
saptar
saptasa
saptasin
saptayan
saptayip
sarap
saray
sarayi
sarhos
sarisin
sarki
sarkici
sarkilar
sarkinin
sarkisi
sarkisini
sarkiyi
sarti
sartlar
sasirtici
satilan
satilik
satir
satira
satirda
satirdan
satiri
satirin
satirina
satirinda
satirini
satirinin
satiriyla
satirla
satirlar
satirlarda
satirli
satirlik
satisa
satisi
satmak
satranc
savas
savasa
savasci
savasi
savasin
savasta
savastan
savci
savunan
savunma
sayac
sayaca
sayaci
sayacin
sayacina
sayacinda
sayacini
sayacinin
sayaciyla
sayacla
sayaclar
sayaclarda
sayacli
sayaclik
sayacta
sayactan
sayar
saydi
saydilar
sayede
sayet
sayfa
sayfasi
saygi
saygili
saygin
sayi
sayida
sayil
sayilan
sayilar
sayildilar
sayili
sayilip
sayilma
sayilmadan
sayilmak
sayilmasin
sayilmaya
sayilmayi
sayilsa
sayilsin
sayim
sayima
sayip
sayir
sayisal
sayisi
sayisina
sayisini
sayisinin
sayma
saymadan
saymak
saymasin
saymaya
saymayi
saymaz
saymis
saysa
saysin
sebebi
sebebini
sebebiyle
sebep
sebeple
sebepten
sebze
secen
secenek
secer
secil
secildiler
secilince
secilip
secilme
secilmesin
secilmeye
secilmeyi
secilse
secilsin
secim
secimde
secime
secimi
secimler
secimlerde
secince
secip
secir
seckin
secme
secmek
secmen
secmesin
secmeye
secmeyi
secmez
secmis
secse
secsin
secti
sectigi
sectikten
sectiler
seferde
seferlik
sehir
sehirde
sehirden
sehirler
sehit
sehre
sehri
sehrin
seker
sekil
sekilde
sekiz
sekli
seklini
sekme
sekmeyle
sekreter
sekreteri
seksi
sektoru
sektorunde
selahattin
selamlar
selcuklu
sembolu
semih
senaryo
senaryoda
senaryodan
senaryolar
senaryolarda
senaryolu
senaryosu
senaryosuna
senaryosunda
senaryosunu
senaryoya
senaryoyla
senaryoyu
sende
senden
sendromu
senedir
sener
senin
seninle
senle
senol
sensin
sensiz
seramik
serbest
serdar
seref
sergisi
serisi
sermaye
sertifikasyon
servet
servis
servisi
sesin
sesini
sesle
sesler
sesli
sessiz
sessizce
sessizlik
sevda
sevdigim
sevdigimi
sevdigin
sevdim
severim
severler
sevgiler
sevgili
sevgililer
sevgilim
sevgilisi
sevgisi
sevimli
sevinc
sevindim
sevinirim
seviye
seviyede
seviyeden
seviyeler
seviyelerde
seviyelere
seviyeli
seviyelik
seviyenin
seviyesi
seviyesine
seviyesini
seviyesinin
seviyeye
seviyeyi
seviyeyle
seviyoruz
sevmek
sevmem
sevmez
seyahat
seyden
seydir
seyim
seyin
seyir
seyirci
seyirler
seyler
seylere
seylerle
seytan
seytanin
sezen
sezon
sezonda
sezonu
sezonunda
sicak
sicaklik
siddet
siddete
siddeti
siddetle
siddetli
sifir
sifirla
sifirladi
sifirladilar
sifirlamada
sifirlamadan
sifirlamalar
sifirlamalarda
sifirlamalik
sifirlamanin
sifirlamasin
sifirlamasina
sifirlamasinin
sifirlamaya
sifirlamayi
sifirlamayla
sifirlamis
sifirlan
sifirlanan
sifirlandi
sifirlandilar
sifirlanip
sifirlanma
sifirlanmadan
sifirlanmak
sifirlanmasin
sifirlanmaya
sifirlanmayi
sifirlanmis
sifirlansa
sifirlansin
sifirlar
sifirlasa
sifirlasin
sifirlayan
sifirlayip
sifre
sigara
sigorta
sihirli
siiri
siirler
sikayet
sikca
sikeyim
sikici
sikildim
sikinti
sikintisi
siklikla
siktir
silah
silahi
silahla
silahlar
silahli
sildi
sildiler
silen
siler
silin
silince
silindi
silindiler
silinen
silinince
silinip
silinme
silinmesin
silinmeye
silinmeyi
silinse
silinsin
silip
silir
silme
silmek
silmesin
silmeye
silmeyi
silmez
silmis
silse
silsin
simdi
simdiden
simdiki
simdikide
simdikiden
simdikiler
simdikilerde
simdikilere
simdikili
simdikilik
simdikinin
simdikisi
simdikisine
simdikisini
simdikisinin
simdikiye
simdikiyi
simdikiyle
simdilik
simdiye
simulasyona
simulasyondan
simulasyonla
sinadi
sinadilar
sinama
sinamadan
sinamak
sinamasin
sinamaya
sinamayi
sinamis
sinanan
sinandi
sinandilar
sinanip
sinanma
sinanmadan
sinanmak
sinanmasin
sinanmaya
sinanmayi
sinanmis
sinansa
sinansin
sinar
sinasa
sinasin
sinav
sinava
sinavi
sinayan
sinayip
sinemaya
sinif
sinifa
sinifi
sinifini
sinifta
sinir
sinira
sinirda
sinirdan
sinirdir
siniri
sinirin
sinirina
sinirinda
sinirini
sinirinin
siniriyla
sinirla
sinirladi
sinirladilar
sinirlamadan
sinirlamasin
sinirlamaya
sinirlamayi
sinirlamis
sinirlan
sinirlanan
sinirlandi
sinirlandilar
sinirlanip
sinirlanma
sinirlanmadan
sinirlanmak
sinirlanmasin
sinirlanmaya
sinirlanmayi
sinirlanmis
sinirlansa
sinirlansin
sinirlar
sinirlarda
sinirlasa
sinirlasin
sinirlayan
sinirlayip
sinirli
sinirlik
sinyal
sinyala
sinyalda
sinyaldan
sinyale
sinyali
sinyalin
sinyalina
sinyalinda
sinyalini
sinyalinin
sinyaliyla
sinyalla
sinyallar
sinyallarda
sinyalli
sinyallik
siparis
sira
sirada
siradan
sirala
siralar
siralarda
sirali
siralik
siranin
sirasi
sirasina
sirasini
sirasinin
siraya
sirayi
sirayla
sirin
sirket
sirketi
sirketin
sirketinin
sirketler
sirnak
sirri
sisli
sisman
sistemde
sisteme
sistemi
sistemin
sistemine
sistemini
sisteminin
sistemler
sitede
sitesi
siteye
sivil
siyah
siyasal
siyaset
siyasete
siyaseti
siyasi
sizce
sizde
sizden
sizin
sizinkilerde
sizinle
sizler
sizlere
sizlerle
sofor
sogan
soguk
sohbet
sokaga
sokagi
sokak
sokaklarda
sokakta
soldan
soluk
solunum
somut
sonbahar
sonra
sonrada
sonradan
sonraki
sonrakide
sonrakiden
sonrakiler
sonrakilerde
sonrakilere
sonrakili
sonrakilik
sonrakinin
sonrakisi
sonrakisine
sonrakisini
sonrakisinin
sonrakiye
sonrakiyi
sonrakiyle
sonrasi
sonsuz
sonsuza
sonuc
sonuca
sonucla
sonuclar
sonuclarda
sonuclu
sonucta
sonuctan
sonucu
sonucun
sonucuna
sonucunda
sonucunu
sonucuyla
sonuna
sonunda
sonunu
sorar
sordu
sorduktan
sordular
sordum
sorma
sormadan
sormak
sormasin
sormaya
sormayi
sormaz
sormus
sorsa
sorsun
soru
sorudur
sorul
sorulan
sorular
sorulduktan
soruldular
sorulma
sorulmadan
sorulmak
sorulmasin
sorulmaya
sorulmayi
sorulsa
sorulsun
sorulup
sorumlu
sorumludur
sorumlunla
sorumlusu
sorun
sorundur
sorunlar
sorunu
sorup
sorur
sorusturma
sorusu
sorusuna
soruya
soruyu
sosyal
sosyalist
sovyet
soyadi
soykirim
soyle
soyledi
soylediler
soyledim
soyleme
soylemeye
soylemis
soylenen
soyler
soylerken
soyleyen
soyleyeyim
soyleyin
soyleyip
soylu
sozcusu
sozde
sozler
sozlesme
sozlu
sozluk
sozunu
sporcu
strateji
stratejik
stres
subat
subay
subesi
suclar
suclu
suikast
sukru
sukur
sukurler
sulama
sular
sunar
sundu
sunnet
sunucu
sunucusuna
sunulan
suphe
supheleridir
supheli
surada
suraya
surdu
surdugunde
surdukten
surduler
surdurdu
surduren
surec
surece
sureci
surecte
surede
sureden
suredi
surediler
suredir
surekli
sureler
surelerde
surelere
sureli
sureligine
surelik
sureme
suremesin
suremeye
suremeyi
suremis
surendi
surendiler
surenen
surenin
surenince
surenip
surenir
surenme
surenmesin
surenmeye
surenmeyi
surenmis
surense
surensin
surer
surese
suresi
suresidir
suresin
suresince
suresine
suresini
suresinin
suretiyle
sureye
sureyen
sureyi
sureyince
sureyip
sureyle
suriyeli
surme
surmek
surmesin
surmeye
surmeyi
surmez
surmus
surpriz
surse
sursun
surucu
surucude
surucuden
suruculer
suruculerde
suruculere
suruculu
surucusu
surucusunde
surucusunden
surucusune
surucusunu
surucuye
surucuyle
surucuyu
surul
suruldugunde
suruldukten
surulduler
surulen
suruler
surulme
surulmesin
surulmeye
surulmeyi
surulse
surulsun
surulun
surulunce
surulundu
surulundugunde
surulundukten
surulunduler
surulunen
surulunme
surulunmesin
surulunmeye
surulunmeyi
surulunse
surulunsun
surulununce
surulunup
surulup
surumde
surume
surumu
surumun
surunce
surup
surur
susar
susturan
sutun
sutuna
sutunda
sutunla
sutunlar
sutunlarda
sutunlu
sutunu
sutununa
sutununda
sutununu
sutunuyla
suudi
suyun
tabanli
tabii
tabiki
tablodan
tablosu
tablosunu
taciz
tadina
tadini
tahliye
tahmin
tahmini
tahminle
tahrik
tahta
takas
takdim
takdir
takdirde
takibi
takilan
takim
takima
takimda
takimi
takimin
takimina
takimini
takiminin
takimlar
takip
taklit
takma
taksi
taktik
takvim
takviye
talebi
talep
tamam
tamamen
tamami
tamamini
tamamiyla
tamamla
tamamladi
tamamladilar
tamamlamadan
tamamlamasin
tamamlamaya
tamamlamayi
tamamlamis
tamamlan
tamamlanan
tamamlandi
tamamlandilar
tamamlanip
tamamlanma
tamamlanmadan
tamamlanmak
tamamlanmasin
tamamlanmaya
tamamlanmayi
tamamlanmis
tamamlansa
tamamlansin
tamamlar
tamamlasa
tamamlasin
tamamlayan
tamamlayip
tanesi
tanidigim
tanidik
tanik
taniklik
tanim
tanima
tanimak
tanimi
tanimini
tanimladi
tanimladilar
tanimlamadan
tanimlamasin
tanimlamaya
tanimlamayi
tanimlamis
tanimlan
tanimlanan
tanimlandi
tanimlandilar
tanimlanip
tanimlanma
tanimlanmadan
tanimlanmak
tanimlanmasin
tanimlanmaya
tanimlanmayi
tanimlanmis
tanimlansa
tanimlansin
tanimlar
tanimlasa
tanimlasin
tanimlayan
tanimlayip
tanimli
tanimliysa
tanimsiza
tanimsizda
tanimsizdan
tanimsizi
tanimsizin
tanimsizina
tanimsizinda
tanimsizini
tanimsizinin
tanimsiziyla
tanimsizla
tanimsizlar
tanimsizlarda
tanimsizli
tanimsizlik
taninan
taninmayan
tanir
tanismak
tanitim
tanitimi
taniyan
tanri
taraf
tarafa
tarafi
tarafin
tarafina
tarafinda
tarafli
tarafta
taraftan
taraftar
tarama
tarar
tarayicisi
tarifi
tarih
tarihe
tarihi
tarihin
tarihine
tarihini
tarihinin
tarihli
tarihsel
tarihte
tarihten
tarimsal
tartisma
tarzi
tasan
tasar
tasarim
tasarimi
tasarlanan
tasarlanmis
tasfiye
tasidi
tasidilar
tasil
tasilan
tasildilar
tasilip
tasilma
tasilmadan
tasilmak
tasilmasin
tasilmaya
tasilmayi
tasilsa
tasilsin
tasima
tasimadan
tasimak
tasimasin
tasimaya
tasimayi
tasimis
tasin
tasinan
tasindi
tasindilar
tasinip
tasinma
tasinmadan
tasinmak
tasinmasin
tasinmaya
tasinmayi
tasinsa
tasinsin
tasip
tasir
tasisa
tasisin
tasiyan
tasiyip
tasklar
taslagi
taslagini
taslakci
taslakta
taslaktir
tasma
tasmadan
tasmak
tasmasin
tasmaya
tasmayi
tasmaz
tasmis
tassa
tassin
tasti
tastigi
tastiginda
tastiktan
tastilar
tatil
tatile
tatili
tatli
tatlim
tatmin
tavan
tavir
tavsiye
tavuk
tayin
tazeyken
tazminat
tebrik
tebrikler
tecavuz
tecrube
tedavi
tedavisi
tehdit
tehlike
tehlikeli
tehlikeye
teker
tekerlekli
tekil
tekilde
tekilden
tekile
tekili
tekilin
tekiline
tekilini
tekilinin
tekiliyle
tekille
tekiller
tekillerde
tekillere
tekilli
tekillik
teklif
teklifi
tekne
teknigi
teknik
teknoloji
teknolojik
teknolojisi
tekrar
tekrardan
tekrarini
tekrarla
tekrarladi
tekrarladilar
tekrarlamadan
tekrarlamasin
tekrarlamaya
tekrarlamayi
tekrarlamis
tekrarlan
tekrarlanan
tekrarlandi
tekrarlandilar
tekrarlanip
tekrarlanma
tekrarlanmadan
tekrarlanmak
tekrarlanmasin
tekrarlanmaya
tekrarlanmayi
tekrarlanmis
tekrarlansa
tekrarlansin
tekrarlar
tekrarlasa
tekrarlasin
tekrarlayan
tekrarlayip
tekstil
telefon
telefona
telefonda
telefonla
telefonu
televizyon
televizyonda
telif
temali
temas
temasi
temel
temeli
temelli
temin
temiz
temizledi
temizlediler
temizleme
temizlemesin
temizlemeye
temizlemeyi
temizlemis
temizlen
temizlendiler
temizlenen
temizlenince
temizlenip
temizlenme
temizlenmesin
temizlenmeye
temizlenmeyi
temizlenmis
temizlense
temizlensin
temizler
temizlese
temizlesin
temizleyen
temizleyince
temizleyip
temizlik
temizse
temmuz
temsil
temsilcisi
tenis
teorik
tepki
tepkiler
tercih
tercume
terfi
terim
termal
teror
terorist
terorle
tersi
tersine
tesaduf
tesekkur
tesekkurler
teshis
tesis
tesisi
teskil
teskilat
teskilati
teslim
tespit
teste
testin
testine
testini
testle
testlerde
testlerle
testte
tesvik
tetik
tetikledi
tetiklediler
tetikleme
tetiklemesin
tetiklemeye
tetiklemeyi
tetiklemis
tetiklen
tetiklendiler
tetiklenen
tetiklenince
tetiklenip
tetiklenirse
tetiklenme
tetiklenmesin
tetiklenmeye
tetiklenmeyi
tetiklenmis
tetiklense
tetiklensin
tetikler
tetiklese
tetiklesin
tetikleyen
tetikleyince
tetikleyip
teyze
tibbi
ticaret
ticareti
ticari
tiklayin
tipe
tipik
tipini
tipki
tiple
tiptir
tiyatro
tiyatrosu
tolerans
toleransa
toleransi
toleransin
toleransina
toleransini
toleransinin
toleransla
toleranslar
toleranslarda
toleransli
toleranslik
toleransta
toleranstan
topcu
topla
topladi
topladilar
toplam
toplamadan
toplamasin
toplamaya
toplamayi
toplamda
toplamis
toplan
toplanan
toplandi
toplandilar
toplanip
toplanma
toplanmadan
toplanmak
toplanmasin
toplanmaya
toplanmayi
toplanmis
toplansa
toplansin
toplanti
toplantisi
toplar
toplasa
toplasin
toplayan
toplayip
toplu
toplum
topluma
toplumda
toplumsal
toplumu
toplumun
topraga
topragi
topragin
topraklarda
toreni
trafik
trakya
transferi
tufek
tuhaf
tum
tumu
tumuyle
tunel
turden
turesin
turist
turistik
turizm
turkce
turkler
turlu
turuncu
tutan
tutar
tutarsa
tutma
tutmadan
tutmak
tutmasin
tutmaya
tutmayan
tutmayi
tutmaz
tutmazsa
tutmus
tutsa
tutsun
tuttu
tuttugu
tuttugunda
tuttuktan
tuttular
tutuklandi
tutuklu
tutul
tutulan
tutulduktan
tutuldular
tutulma
tutulmadan
tutulmak
tutulmasin
tutulmaya
tutulmayi
tutulsa
tutulsun
tutulup
tutun
tutup
tutur
tuvalet
tuvalete
tuzak
ucagi
ucagin
ucret
ucreti
ucretli
ucuncu
ucunda
ucunde
ugradi
ugramis
ugrayan
ugruna
ukraynali
ulasan
ulasim
ulasmak
ulasti
ulastirma
ulkede
ulkeden
ulkeler
ulkelerde
ulkelere
ulkemiz
ulkemizde
ulkemize
ulkemizi
ulkemizin
ulkenin
ulkesi
ulkeye
ulkeyi
ulusal
uluslar
uluslararasi
umarim
umrumda
undan
universitede
universiteler
universitenin
universitesi
universiteye
unutan
unutar
unutma
unutmadan
unutmak
unutmasin
unutmaya
unutmayi
unutmayin
unutmus
unutsa
unutsun
unuttu
unuttugu
unuttugunda
unuttuktan
unuttular
unuttum
unutul
unutulan
unutulduktan
unutuldular
unutulma
unutulmadan
unutulmak
unutulmasin
unutulmaya
unutulmayi
unutulsa
unutulsun
unutulup
unutup
unutur
unutursan
uretebilsin
ureten
uretil
uretildiler
uretilince
uretilip
uretilme
uretilmesin
uretilmeye
uretilmeyi
uretilse
uretilsin
uretim
uretimi
uretince
uretip
uretir
uretme
uretmesin
uretmeye
uretmeyi
uretmis
uretse
uretsin
uretti
urettigi
urettikten
urettiler
urunler
urunu
ustasi
ustelik
ustume
ustun
ustunde
ustunden
ustune
ustunu
usulu
utanc
uyanik
uyaran
uyarana
uyarani
uyarar
uyardi
uyardilar
uyari
uyarida
uyaridan
uyaril
uyarilan
uyarilar
uyarilarda
uyarildilar
uyarili
uyarilik
uyarilip
uyarilma
uyarilmadan
uyarilmak
uyarilmasin
uyarilmaya
uyarilmayi
uyarilsa
uyarilsin
uyarinin
uyarip
uyarir
uyarisi
uyarisina
uyarisini
uyarisinin
uyariya
uyariyi
uyariyla
uyarla
uyarma
uyarmadan
uyarmak
uyarmasin
uyarmaya
uyarmayi
uyarmis
uyarsa
uyarsin
uyeler
uyelik
uyenin
uyesi
uyesine
uygula
uyguladi
uyguladilar
uygulamadan
uygulamalar
uygulamasin
uygulamaya
uygulamayi
uygulamis
uygulan
uygulanan
uygulandi
uygulandilar
uygulanip
uygulanma
uygulanmadan
uygulanmak
uygulanmasin
uygulanmaya
uygulanmayi
uygulanmis
uygulansa
uygulansin
uygular
uygulasa
uygulasin
uygulayan
uygulayip
uygun
uykuya
uyumak
uyumlu
uyumsuzluga
uyumsuzlugun
uyumsuzluguna
uyumsuzlugunda
uyumsuzlugunu
uyumsuzluguyla
uyumsuzlukla
uyumsuzluklar
uyumsuzluklarda
uyumsuzluklu
uyumsuzlukta
uyumsuzluktan
uyumunu
uyurken
uyusturucu
uyuyor
uzaklikta
uzakta
uzaktan
uzanan
uzatan
uzatar
uzatil
uzatilan
uzatildilar
uzatilip
uzatilma
uzatilmadan
uzatilmak
uzatilmasin
uzatilmaya
uzatilmayi
uzatilsa
uzatilsin
uzatip
uzatir
uzatma
uzatmadan
uzatmak
uzatmasin
uzatmaya
uzatmayi
uzatmis
uzatsa
uzatsin
uzatti
uzattigi
uzattiginda
uzattiktan
uzattilar
uzere
uzeri
uzerime
uzerine
uzgun
uzgunum
uzman
uzmani
uzmanlik
uzucu
uzuldum
uzulme
uzun
uzunluga
uzunlugun
uzunluguna
uzunlugunda
uzunlugunu
uzunluguyla
uzunlukla
uzunluklar
uzunluklarda
uzunluklu
uzunlukta
uzunluktan
uzunsa
vadisi
vahsi
vakfi
vakif
vakit
vakti
valisi
vampir
vardi
vardir
varim
varken
varligini
varlik
varmis
varsa
varsayilan
varsayilana
varsayilanda
varsayilandan
varsayilani
varsayilanin
varsayilanina
varsayilaninda
varsayilanini
varsayilaninin
varsayilaniyla
varsayilanla
varsayilanlar
varsayilanlarda
varsayilanli
varsayilanlik
varsayim
varsayma
varsin
vatan
vatandas
vatandasi
vefat
vekil
vekili
verdigim
verdigimiz
verdigin
verdik
verdiler
verdim
verecegim
verecegiz
verelim
veren
verer
vereyim
vergi
verici
veride
veril
verildiler
verildiyse
verileni
veriler
verilince
verilip
verilme
verilmediyse
verilmesin
verilmeye
verilmeyi
verilmezse
verilse
verilsin
verimli
verin
verince
verinin
verip
verir
veririm
verirken
verirler
veriyolu
veriyoluda
veriyoludan
veriyolular
veriyolularda
veriyolulu
veriyolusu
veriyolusuna
veriyolusunda
veriyolusunu
veriyoluya
veriyoluyla
veriyoluyu
veriyorlar
veriyoruz
verme
vermek
vermem
vermese
vermesin
vermeye
vermeyen
vermeyi
vermeyin
vermez
vermis
versin
versiyonu
vesile
veteriner
veya
vicdan
videosu
videoyu
voleybol
vucudu
vucudun
vucut
vuran
vurdu
vurmak
yaban
yabanci
yagis
yagli
yagmur
yahudi
yakaladi
yakaladilar
yakalamadan
yakalamasin
yakalamaya
yakalamayi
yakalamis
yakalan
yakalanan
yakalandi
yakalandilar
yakalanip
yakalanma
yakalanmadan
yakalanmak
yakalanmasin
yakalanmaya
yakalanmayi
yakalanmis
yakalansa
yakalansin
yakalar
yakalasa
yakalasin
yakalayan
yakalayip
yakinda
yakininda
yakisikli
yakit
yaklasan
yaklasik
yaklasim
yalan
yalanci
yalin
yalniz
yalnizca
yanan
yandan
yangin
yani
yanima
yanimda
yanimizda
yaninda
yaninizda
yanit
yanlis
yanlislikla
yanlissa
yapabiliriz
yapacagim
yapacagimiz
yapacagiz
yapalim
yapan
yapanlar
yapar
yaparim
yapariz
yaparken
yaparlar
yaparsan
yaparsaniz
yaparsin
yapay
yapayim
yapil
yapilacaklar
yapilamayan
yapilan
yapilar
yapildilar
yapilip
yapilirsa
yapilma
yapilmadan
yapilmak
yapilmasin
yapilmaya
yapilmayi
yapilsa
yapilsin
yapim
yapimi
yapin
yapinin
yapip
yapir
yapisal
yapisi
yapisini
yapisir
yapistir
yapistiracaksan
yapiya
yapiyorlar
yapiyorsun
yapiyoruz
yapma
yapmadan
yapmadim
yapmadiysa
yapmak
yapmakta
yapmaktan
yapmam
yapmamiz
yapmanin
yapmaniz
yapmasin
yapmaya
yapmayi
yapmayin
yapmaz
yapmazsa
yapmis
yaprak
yapsa
yapsin
yapti
yaptigi
yaptigim
yaptigimiz
yaptigin
yaptiginda
yaptigini
yaptik
yaptiktan
yaptilar
yaptim
yaptin
yaralandi
yarali
yarar
yararli
yaratan
yaratici
yaratmak
yaratti
yarattigi
yardim
yardima
yardimci
yardimcisi
yardimi
yardimiyla
yargi
yargitay
yarida
yarim
yarin
yarina
yarisi
yarisini
yarisma
yarismaya
yasadi
yasadigim
yasadigimiz
yasadik
yasadim
yasadisi
yasagi
yasak
yasal
yasam
yasama
yasamak
yasamaya
yasamayi
yasami
yasamin
yasamini
yasamis
yasanan
yasandi
yasasi
yasasin
yasayan
yasina
yasindayim
yasindayken
yasiyoruz
yasli
yasta
yataga
yatak
yatakta
yatan
yatay
yatirim
yavas
yavaslatir
yavru
yavrum
yaygin
yayilan
yayilsa
yayimlanan
yayimlandi
yayin
yayina
yayincilik
yayinevi
yayini
yayinladi
yayinladilar
yayinlamadan
yayinlamasin
yayinlamaya
yayinlamayi
yayinlamis
yayinlan
yayinlanan
yayinlandi
yayinlandilar
yayinlanip
yayinlanma
yayinlanmadan
yayinlanmak
yayinlanmasin
yayinlanmaya
yayinlanmayi
yayinlanmis
yayinlansa
yayinlansin
yayinlar
yayinlasa
yayinlasin
yayinlayan
yayinlayip
yazamiyorsan
yazan
yazar
yazari
yazarin
yazarlar
yazarsan
yazdi
yazdilar
yazdim
yazdiran
yazdirar
yazdirdi
yazdirdilar
yazdiril
yazdirilan
yazdirildilar
yazdirilip
yazdirilma
yazdirilmadan
yazdirilmak
yazdirilmasin
yazdirilmaya
yazdirilmayi
yazdirilsa
yazdirilsin
yazdirip
yazdirir
yazdirma
yazdirmadan
yazdirmak
yazdirmasin
yazdirmaya
yazdirmayi
yazdirmis
yazdirsa
yazdirsin
yazdiysa
yazdiysan
yazik
yazil
yazilan
yazilana
yazilanda
yazilandan
yazilani
yazilanin
yazilanina
yazilaninda
yazilanini
yazilaninin
yazilaniyla
yazilanla
yazilanlar
yazilanlarda
yazilanli
yazilanlik
yazilar
yazildilar
yazili
yazilim
yazilimi
yazilip
yazilirsa
yazilma
yazilmadan
yazilmak
yazilmasin
yazilmaya
yazilmayi
yazilsa
yazilsin
yazim
yazin
yazip
yazir
yazisi
yazma
yazmac
yazmaca
yazmaci
yazmacin
yazmacina
yazmacinda
yazmacini
yazmacinin
yazmaciyla
yazmacla
yazmaclar
yazmaclarda
yazmacli
yazmaclik
yazmacta
yazmactan
yazmadan
yazmadin
yazmak
yazmana
yazmanin
yazmasin
yazmaya
yazmayi
yazmaz
yazmis
yazsa
yazsin
yedek
yedim
yedinci
yelken
yemege
yemegi
yemek
yemekler
yemekten
yemeye
yemin
yemis
yeni
yeniden
yeniledi
yenilediler
yenileme
yenilemesin
yenilemeye
yenilemeyi
yenilemis
yenilendiler
yenilenen
yenilenince
yenilenip
yenilenme
yenilenmesin
yenilenmeye
yenilenmeyi
yenilenmis
yenilense
yenilensin
yeniler
yenilese
yenilesin
yenileyen
yenileyince
yenileyip
yepyeni
yeralti
yerde
yerden
yerdir
yerel
yerim
yerin
yerine
yerini
yerle
yerler
yerlerde
yerlere
yerlesen
yerleser
yerlesil
yerlesildiler
yerlesilince
yerlesilip
yerlesilme
yerlesilmesin
yerlesilmeye
yerlesilmeyi
yerlesilse
yerlesilsin
yerlesim
yerlesince
yerlesip
yerlesir
yerlesme
yerlesmesin
yerlesmeye
yerlesmeyi
yerlesmis
yerlesse
yerlessin
yerlesti
yerlestigi
yerlestikten
yerlestiler
yerli
yeryuzunde
yesil
yetenegi
yetenek
yetenekli
yeter
yeteri
yeterince
yeterli
yetinen
yetisen
yetiskin
yetki
yetkili
yetkililer
yetkisi
yetmez
yilan
yilda
yildan
yildir
yildizi
yildizlar
yildonumu
yilin
yilina
yilinda
yilini
yilinin
yillar
yillarca
yillarda
yillardir
yillik
yirmi
yitirdi
yiyen
yiyip
yiyor
yogun
yogunsa
yok
yokken
yokmus
yoksa
yoksul
yoksun
yoktu
yoktur
yolcu
yolda
yoldan
yolla
yolladi
yolladilar
yollamadan
yollamasin
yollamaya
yollamayi
yollamis
yollan
yollanan
yollandi
yollandilar
yollanip
yollanma
yollanmadan
yollanmak
yollanmasin
yollanmaya
yollanmayi
yollanmis
yollansa
yollansin
yollar
yollasa
yollasin
yollayan
yollayip
yolun
yoluna
yolunda
yolunu
yoluyla
yonde
yonden
yonelik
yoneten
yonetici
yoneticisi
yonetim
yonetimi
yonetimine
yonetiminin
yonetir
yonetmen
yonetmeni
yonettigi
yonle
yonlendirmeyi
yonler
yonlerde
yonlere
yonlu
yonluk
yonsuz
yontem
yontemi
yontemler
yonun
yonunde
yonunden
yonune
yonunu
yonuyle
yorgun
yorgunum
yoruldum
yorum
yoruma
yorumda
yorumdan
yorumla
yorumlar
yorumlarda
yorumlu
yorumu
yorumun
yorumuna
yorumunda
yorumunu
yorumuyla
yucel
yukarida
yukle
yukledi
yuklediler
yukleme
yuklemesin
yuklemeye
yuklemeyi
yuklemis
yuklen
yuklendiler
yuklenen
yuklener
yuklenil
yuklenildiler
yuklenilince
yuklenilip
yuklenilme
yuklenilmesin
yuklenilmeye
yuklenilmeyi
yuklenilse
yuklenilsin
yuklenince
yuklenip
yuklenme
yuklenmesin
yuklenmeye
yuklenmeyi
yuklenmis
yuklense
yuklensin
yukler
yuklese
yuklesin
yukleyen
yukleyince
yukleyip
yuklu
yuksek
yuksekokulu
yuksektir
yukseldi
yukseldiler
yukselen
yukselende
yukselenden
yukselene
yukseleni
yukselenin
yukselenine
yukselenini
yukseleninin
yukseleniyle
yukselenle
yukselenler
yukselenlerde
yukselenlere
yukselenli
yukselenlik
yukseler
yukselin
yukselince
yukselindi
yukselindiler
yukselinen
yukselinince
yukselinip
yukselinme
yukselinmesin
yukselinmeye
yukselinmeyi
yukselinse
yukselinsin
yukselip
yukselir
yukselme
yukselmesin
yukselmeye
yukselmeyi
yukselmis
yukselse
yukselsin
yukselten
yukselter
yukseltil
yukseltildiler
yukseltilince
yukseltilip
yukseltilme
yukseltilmesin
yukseltilmeye
yukseltilmeyi
yukseltilse
yukseltilsin
yukseltince
yukseltip
yukseltir
yukseltme
yukseltmesin
yukseltmeye
yukseltmeyi
yukseltmis
yukseltse
yukseltsin
yukseltti
yukselttigi
yukselttikten
yukselttiler
yumurta
yumusak
yunan
yurdu
yurek
yururken
yururluge
yurutme
yurutulen
yuruyen
yuruyus
yuvarlak
yuzbasi
yuzde
yuzden
yuzey
yuzlerce
yuzlu
yuzme
yuzuk
yuzume
yuzun
yuzunde
yuzunden
yuzune
yuzunu
yuzyil
yuzyilda
yuzyilin
zaferi
zahmet
zalim
zaman
zamana
zamanda
zamandan
zamandir
zamani
zamanin
zamanina
zamaninda
zamanini
zamaninin
zamaniyla
zamanki
zamanla
zamanlar
zamanlarda
zamanlayici
zamanlayicidir
zamanli
zamanlik
zarar
zarari
zararli
zaten
zavalli
zayif
zehir
zehirli
zenci
zengin
zevkli
zeytin
zihinsel
zincir
zinciri
zincirleme
ziraat
zirve
zirveye
ziyade
ziyaret
ziyarete
ziyareti
zordur
zorla
zorladi
zorladilar
zorlamadan
zorlamasin
zorlamaya
zorlamayi
zorlamis
zorlan
zorlanan
zorlandi
zorlandilar
zorlanip
zorlanma
zorlanmadan
zorlanmak
zorlanmasin
zorlanmaya
zorlanmayi
zorlanmis
zorlansa
zorlansin
zorlar
zorlasa
zorlasin
zorlayan
zorlayip
zorlu
zorluk
zorunda
zorundadir
zorundayiz
zorunlu
zulum
DV_END_OF_FILE
if [ -n "$bad" ]; then for f in $list; do rm -f "$D/$f.part"; done; printf 'HATA: yolda bozulmuş:%s. Hiçbir şey değiştirilmedi. Dosyayı yeniden indir, içini kopyala-yapıştır yapma\n' "$bad" >&2; exit 1; fi
for f in $list; do mv "$D/$f.part" "$D/$f"; done
printf '%s dosya güncellendi\n' "$n"; exec bash "$D/tools/setup.sh" "$@"
