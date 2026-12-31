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
