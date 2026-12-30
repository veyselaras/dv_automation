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
