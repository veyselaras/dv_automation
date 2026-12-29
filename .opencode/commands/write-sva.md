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
