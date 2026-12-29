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

At the end write: 3 temporary changes to try before the lock (one bit of the expected content, upper limit of the period below the measured value, limit of the first packet below the measured one). The test must fail in all three, then the values are put back.

Answer in Turkish.
