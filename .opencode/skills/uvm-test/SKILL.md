---
name: uvm-test
description: Rules for writing a UVM test below tests/generated from an approved test case. Load it before writing or correcting a test.
metadata:
  version: "6"
---
# Writing a UVM test

The only job of the test is to create the condition in the requirement and to measure the `expected` field. Reset, objections, phases and counting are ready in the base class.

## Skeleton, use it as it is

```systemverilog
// Test case : tc_demo_001_01
// Req       : REQ-DEMO-001
// VP test   : Register defaults
class tc_demo_001_01 extends generated_base_test;
  `uvm_component_utils(tc_demo_001_01)

  function new(string name = "tc_demo_001_01", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task scenario();
    data_t value;                       // variables are declared at the very start of the task
    // 1) create the condition   2) give the stimulus   3) measure with check_*
  endtask
endclass
```

- File name = class name = name of the test case. One class per file.
- `VP test` is the `vp_test` field of the test case. Leave the line out if the field is empty or has a character that is not ASCII.
- Only `scenario()` is written. A helper task, if needed, goes into the same class.
- No include guard, `define, `include, `ifdef and no phase function (run_phase, check_phase...).
- For register addresses and bits use the names in `constants.svh`, not numbers.
- The whole file is in English and ASCII: names, comments, messages. The file is certification evidence.

## Rules

**1. The expected value comes from the test case, it is not read from the DUT.**
```systemverilog
// WRONG: the DUT is compared with itself, no bug is ever caught
bus_read(ADDR_PERIOD, value);
check_reg("REQ-DEMO-001", ADDR_PERIOD, value);
// RIGHT
check_reg("REQ-DEMO-001", ADDR_PERIOD, 32'h0);
```

**2. A check never depends on a condition.**
```systemverilog
// WRONG: if the interrupt never comes the test passes silently
wait_irq(IRQ_TIMER, 100, seen);
if (seen) check_reg("REQ-DEMO-003", ADDR_STATUS, BIT_DONE);
// RIGHT
check_irq("REQ-DEMO-003", IRQ_TIMER, 0, 100);
check_reg("REQ-DEMO-003", ADDR_STATUS, BIT_DONE);
```

**3. Wait exactly as long as the requirement says.** If it says "within 2 cycles", waiting longer before looking hides a signal that comes late.
```systemverilog
// WRONG
wait_cycles(1000);
check_irq("REQ-DEMO-003", IRQ_TIMER, 0, 0);
// RIGHT
check_irq("REQ-DEMO-003", IRQ_TIMER, 0, 2);
```

**4. If `expected` also says what happens without the condition, check that too** (`check_no_irq`, reading the old value with `check_reg`). If it does not say it, do not add it.

**5. Everything the requirement does not fix is random.** The test runs with 3 seeds; without a random value the 3 runs are the same.
```systemverilog
repeat (5) begin
  period = $urandom_range(40, 8);       // $urandom_range(max, min)
  bus_write(ADDR_PERIOD, data_t'(period));
end
```
Boundary values are not left to chance, they are also tried by hand: lower limit, upper limit, 0, all ones.

**6. A mask only hides the bits the test case calls "don't care".** Do not narrow a mask to hide a bit that does not match.

**7. After an illegal access** the response is checked, and it is shown that the DUT still works.
```systemverilog
send_error(ERR_ADDR, 32'h100);
check_resp("REQ-DEMO-004", RESP_ERR);
bus_write(ADDR_PERIOD, 32'h55);
check_reg("REQ-DEMO-004", ADDR_PERIOD, 32'h55);
```

**8. If the `checker` field is not `in_test`**, that checker (scoreboard, SVA, subscriber) does the real measurement. The test must produce the activity it compares: if that checker makes no comparison for this requirement, the test does not count as passed. Still measure in the test what the `check_*` tasks can measure.

**9. On an interface that sends packets by itself** (`checker: subscriber <name>`) the subscriber measures content, period and duration. The test creates the condition and waits for enough packets.
```systemverilog
// WRONG: a fixed wait, it is not clear how many packets were measured
wait_cycles(100000);
// RIGHT: wait until this checker has made 30 new comparisons (per packet content, period, duration: 10 packets)
wait_checks("status_sub", 30, 5000);
```
- The third argument is the upper limit in cycles, at least 2 times the time you expect. The subscriber itself reports a packet that never comes.
- If the test opens the interface with a register, call `packets_on("<name>")` right after the write, and `packets_off("<name>")` after it closes the interface. For an interface that starts by itself after reset call neither.
- The upper limit of a test is 10 ms of simulation time. For packets with a long period make it larger in `new()`: `test_timeout = 100ms;`

**10. Use only `uvm_info` for messages, in English.** The `check_*` tasks report the result, `uvm_error` is not called by hand.

**11. A template from another project** (`log/<test case>/template.svh`) shows a way that was accepted: keep its structure and its kind of checks. Its values, register names and times belong to the other project. Each one is replaced by the value in this test case; none may stay by accident.

**12. If the request says NEW REQUIREMENT**, there is no template and no example fits. Solve it your own way, and say so where you had to decide something:
```systemverilog
// OWN SOLUTION: the requirement gives no trigger, so the bus is kept busy for 200 cycles before the measurement
```
One line in English in front of each such part: what you chose and why. The reviewer looks at these places first. Do not write it where you follow the test case, an example or a technique. The line `// Library   :` in the header is written by a script.

**13. A technique** (skills `technique-...`) is a way this team does something that comes back, for example how a test waits until the last data of a packet has arrived. If the request shows one, or if the description of one fits a step, do the step that way:
- load it, replace every name in `<...>` by the one of this project, read its traps and its experience
- write `// Technique : <name>` below the `// Req` line
- if it needs a task that is not in `tasks.svh`, do not build it in the test: `MISSING: <task> (technique <name>)`. Only if the request does not name the technique and the tasks that are there are enough for the step, go on without it
- it says how, never what: values, limits and the expected result come from the test case. The rules above count first. If none fits, do not force one

## Common compile errors
- A variable is declared after the first statement: move all of them to the start of the task.
- `bus_read` is a task and cannot be used in an expression. Not `if (bus_read(...))`, take the value with the `output` argument.
- Where `data_t` is needed and you have an `int`, write `data_t'(x)`.
- A task that is not in `tasks.svh` was called: do not make it up, write `MISSING:`.
- `LANGUAGE ERROR`: translate the comment, message or name on that line into English.

## Ask yourself before you finish
1. Does a `check_*` or the approved checker measure every sentence of the `expected` field?
2. If the DUT did not react at all, would this test fail? If not, a check is missing.
3. If there is something in `open_questions` or `reject_note`, is it taken into account?
4. Is the first argument of every check the Req ID of the test case?
