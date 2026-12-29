# Project rules

UVM verification project under DO-254 (DAL A/B/C). The AI writes, scripts measure, a person decides.

## Folders
- `req/<Req ID>.txt`: requirement text, written by a script, never edited. `.extra`: other columns such as the DAL
- `tc/<state>/<tc>.yaml`: test case. Its state is the folder it is in. Only scripts move it between folders
- `tests/generated/`: generated tests. `tests/examples/`: clean examples
- `prompt/tasks.svh`: all tasks a test may use. `prompt/constants.svh`: register addresses and bits
- `code_drafts/`: drafts of infrastructure code, a person reviews them and moves them to their place
- `reviews/`, `log/`: written by scripts, not by hand

## Language
- Everything written into a file is in English: code, comments, messages, names, test cases, documents. These files are certification evidence. Exception: the requirement text is copied word for word.
- Answer the user in Turkish, short, unless the request asks for another language. A text the user will paste into a record is in English.
- SystemVerilog files contain only ASCII characters.

## Always
- The requirement text is the only source of the expected behavior. The RTL is not read, and no expected value is written from the RTL.
- Do not make up a value, signal or class you do not know. Report it with `MISSING:`, `NOT FOUND:` or in `open_questions`.
- RTL, testbench, checkers, scoreboards, scripts and requirement files are not changed.
- Project information stays inside: nothing is sent to the web, to sharing services or to an external model.
