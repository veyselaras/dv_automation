<!-- Example: built by packet.sh for a test of the made-up project, after the review. The answers of the model were written by hand. -->

# Review packet: tc_demo_003_01

The script found no warning.

## 1. Identification

| Field | Value |
| --- | --- |
| Test case | tc_demo_003_01 |
| Req ID | REQ-DEMO-003 |
| Date of the run | 2026-12-29 08:10:29 |
| RTL revision | rtl:1 |
| Testbench revision | tb:1 |
| Simulator | Verilator 5.054 (example project, not Questa) |
| Machine | vm |
| Test written by | local/deepseek, skill 3-48020a67 |
| Expected result approved by | A. Engineer, 2026-12-29 08:01:32 |
| Test sha256 | `553b46db666d46225dde0bb1c00ae598e923d6acdb2fb4e85e3a6875404e6f47` |
| Test case sha256 | `da1f1d6bff5522104c6fbf275333a73f4b7f32750f007718244cea02d44ed2c7` |

## 2. Requirement and expected result

**Requirement**

> When CTRL.IRQ_EN is 1 and STATUS.DONE becomes 1, the irq output shall become 1 within 2 clock cycles.
> While STATUS.DONE is 0, the irq output shall be 0.

**Expected result**

> - irq is 0 while DONE is 0.
> - irq becomes 1 within 2 clock cycles after DONE becomes 1.
> - irq is 0 again after DONE is cleared.

## 3. Stimulus

**Description in the test case**

> 1. Write a random value between 8 and 40 to PERIOD.
> 2. Write EN=1, IRQ_EN=1 to CTRL.
> 3. Wait until the counter expires.
> 4. Write 1 to STATUS.DONE to clear it. Repeat the steps 5 times.

**Calls in the code** (tests/generated/tc_demo_003_01.svh)

```
   14  bus_write(ADDR_PERIOD, data_t'(period))
   15  bus_write(ADDR_CTRL, BIT_EN | BIT_IRQ_EN)
   22  bus_write(ADDR_STATUS, BIT_DONE)
   23  wait_cycles(3)
```

## 4. Checks

Selected checker: `sva a_irq`
Lock: tb/demo_sva.sv, 2026-12-29 08:01:33, A. Engineer, evidence: review RVW-DEMO-2: delays of 1, 2 and 3 cycles tried by hand

```
   17  check_no_irq("REQ-DEMO-003", IRQ_TIMER, period - 4)
   19  check_irq("REQ-DEMO-003", IRQ_TIMER, 0, 8)
   20  check_reg("REQ-DEMO-003", ADDR_STATUS, BIT_DONE)
   24  check_no_irq("REQ-DEMO-003", IRQ_TIMER, 10)
```

## 5. Results

| Seed | Result | UVM_ERROR | UVM_FATAL | UVM_WARNING | Checks | Log |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | PASS | 0 | 0 | 0 | 31 | log/tc_demo_003_01/seed_1.log |
| 2 | PASS | 0 | 0 | 0 | 31 | log/tc_demo_003_01/seed_2.log |
| 3 | PASS | 0 | 0 | 0 | 31 | log/tc_demo_003_01/seed_3.log |

Figures from the log for this requirement and the approved checker ('a_irq'):

```
seed_1  CHECKS_REQ REQ-DEMO-003 a_irq=5 FAILED=0
seed_1  CHECKS_REQ REQ-DEMO-003 test=20 FAILED=0
seed_2  CHECKS_REQ REQ-DEMO-003 a_irq=5 FAILED=0
seed_2  CHECKS_REQ REQ-DEMO-003 test=20 FAILED=0
seed_3  CHECKS_REQ REQ-DEMO-003 a_irq=5 FAILED=0
seed_3  CHECKS_REQ REQ-DEMO-003 test=20 FAILED=0
```

Other requirements that were also checked in this test, see the log: REQ-DEMO-006 status_sub, REQ-DEMO-007 status_sub

## 6. Warnings

None.

## 7. Auditor notes

**View of a model, not evidence.** Only a list of places to look at, not a basis for the decision.

> - line 17: check_irq("REQ-DEMO-003", IRQ_TIMER, 0, 8) | The range is 8 cycles, the requirement says 2. This check would not catch an interrupt that comes late | Verify that the a_irq assertion is in the check counts of the log
> - line 15: check_no_irq(..., period - 4) | The last 4 cycles before DONE are not checked | Look at irq in this range in the waveform
> - line -: what happens if DONE becomes 1 while IRQ_EN is 0 is not tried | The requirement does not say it, not sure | Ask the owner of the requirement

## 8. Checklist

Mark every item that is true with `[x]`. The test is accepted only if all items are marked.

- [x] The expected result comes from the requirement
- [x] The stimulus really creates the condition in the requirement
- [x] The check looks at the right signal or value at the right time
- [x] Boundary and error cases are covered

Reviewer notes: the 2-cycle limit is measured by a_irq, checked in the counters of the log.

<!-- seal: 74e074d69c98d49dc512c56fc2289c9b87ff8e7dd76f46d98ed91d0c3cbab85d -->

## Appendix: test code

```systemverilog
     1	// Test case : tc_demo_003_01
     2	// Req       : REQ-DEMO-003
     3	class tc_demo_003_01 extends generated_base_test;
     4	  `uvm_component_utils(tc_demo_003_01)
     5	
     6	  function new(string name = "tc_demo_003_01", uvm_component parent = null);
     7	    super.new(name, parent);
     8	  endfunction
     9	
    10	  virtual task scenario();
    11	    int period;
    12	    repeat (5) begin
    13	      period = $urandom_range(40, 8);
    14	      bus_write(ADDR_PERIOD, data_t'(period));
    15	      bus_write(ADDR_CTRL, BIT_EN | BIT_IRQ_EN);
    16	      // No interrupt while DONE is 0
    17	      check_no_irq("REQ-DEMO-003", IRQ_TIMER, period - 4);
    18	      // The a_irq assertion measures the 2-cycle limit between DONE and irq
    19	      check_irq("REQ-DEMO-003", IRQ_TIMER, 0, 8);
    20	      check_reg("REQ-DEMO-003", ADDR_STATUS, BIT_DONE);
    21	      // Clear it, the interrupt must go away
    22	      bus_write(ADDR_STATUS, BIT_DONE);
    23	      wait_cycles(3);
    24	      check_no_irq("REQ-DEMO-003", IRQ_TIMER, 10);
    25	    end
    26	  endtask
    27	endclass
```

## Decision

ACCEPTED: A. Engineer, 2026-12-29 08:17:05
