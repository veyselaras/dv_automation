# DV automation package

The AI writes, scripts measure, a person decides. This package helps to write UVM tests from requirements with a local model, to run them, and to prepare the evidence for the review.

Everything the scripts, the common testbench layer and the generated tests write into a file is in English. The folder `tr/` has the translation of the screen messages and the guides for the user; the evidence does not depend on it.

## Flow

1. `tools/split_reqs.sh` copies the requirement texts word for word from the exported list. `tools/draft.sh` drafts test cases (YAML) from them, `tools/yaml_check.sh` checks the drafts.
2. `./approve.sh <tc>`: a person compares the requirement with the expected result and approves. No approval while a question is open.
3. `./nightly.sh`: the model writes a test for each approved test case. Scripts check it for forbidden constructs and for its language, compile it and run it with several seeds.
4. `./packet.sh <tc>` builds the review packet from the test case, the code and the logs. It is not written by a model, except the section marked "not evidence".
5. `./accept.sh` or `./reject.sh`: a person decides and the decision is recorded. `tools/independent.sh` records the review by another person.
6. `tools/official_run.sh` runs the finished tests again on a baseline and keeps the logs in `official/`.

A test counts as passed only if the UVM summary is in the log without errors, the right test ran, the approved checker made at least one check for the requirement of the test case, and nothing that this checker is configured to measure was left out.

## Files

| File | What it does |
| --- | --- |
| `settings.sh` | Everything specific to the project. Lines marked `[VERIFY]` must be checked |
| `approve.sh`, `accept.sh`, `reject.sh` | Decisions of a person, recorded with name, date and sha256 |
| `nightly.sh` | Writes and measures. `--rerun <tc>` measures again without the model, `--dry-run` only checks |
| `check.sh`, `compile.sh` | Forbidden constructs; compile with only the error lines |
| `packet.sh` | Review packet |
| `tools/split_reqs.sh`, `draft.sh`, `yaml_check.sh` | Requirement list to test cases |
| `tools/lock.sh`, `independent.sh`, `official_run.sh` | Lock of the checkers, independent review, official run |
| `tools/trace.sh`, `weekly.sh` | Trace matrix, weekly figures |
| `tools/lang_check.sh` | Finds text that is not in English in evidence and testbench |
| `tools/scan_vip.sh`, `scan_old.sh`, `fail_digest.sh` | Read-only: classes of a VIP folder, inventory of old tests, digest of a failure |
| `tb/dv_common/` | Common layer: test tasks, scoreboard and packet subscriber base classes, check counters |
| `.opencode/` | 4 agents with their permissions, 16 commands (prompts), 1 skill |
| `prompt/` | Tasks and constants a test may use; template (`tc_template.yaml`) and example of a test case |
| `docs/sample_review_packet.md` | A review packet from the example project |
| `example_project/` | A made-up timer to try the flow |
| `selftest/run.sh` | Tries the scripts with a fake model and a fake simulator, does not touch a project |

## Installation

```bash
bash selftest/run.sh                 # must end with "0 FAILED"
bash tools/install.sh /path/project  # does not overwrite an existing file (puts <file>.new next to it)
cd /path/project && vi settings.sh   # the lines marked [VERIFY]
tools/install.sh --permissions       # closes the RTL folders to the agents
```

OpenCode V2 is needed: V1 ignores the permission files, the scripts do not start with it.

## What was tried and what was not

| Tried | Not tried |
| --- | --- |
| Scripts: 105 checks with a fake log and a fake model (bash 5.2; gawk, mawk, busybox awk) | Questa, a real Questa log, the Makefile of a real project, bash 4.2 to 4.4 |
| Common layer and example tests: simulated with UVM 2020 (Verilator), compiled without errors with UVM 1.1d and 1.2 (slang) | Connection to a commercial VIP |
| Packet subscriber: 29 cases (late, early, corrupted, missing, extra, never sent, reset in the middle, wrong time unit...) | Real traffic with long periods |
| `scan_vip.sh`: compared with a real parser on the 328 classes of the UVM library | A real VIP folder, encrypted files |
| Permissions of the agents and the commands: OpenCode 2.6.7 with a fake model server | Quality of the answers of the real model |
| Language check: no false alarm in 425,000 lines of open-source SystemVerilog | Other languages than Turkish |
