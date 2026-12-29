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
