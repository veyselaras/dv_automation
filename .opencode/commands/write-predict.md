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

At the end write: 5 access sequences to try by hand before the lock, with the expected value of each (for example "write 0x1FFFF to PERIOD, read: 0xFFFF expected").

Answer in Turkish.
