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
