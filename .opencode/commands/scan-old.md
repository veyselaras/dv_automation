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
