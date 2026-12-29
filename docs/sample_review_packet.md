<!-- Example: built by packet.sh for a test of the made-up project, after the review. The answers of the model were written by hand. -->

# Review packet: tc_demo_003_01

The script found no warning.

## 1. Identification

| Field | Value |
| --- | --- |
| Test case | tc_demo_003_01 |
| Req ID | REQ-DEMO-003 |
| Date of the run | 2026-12-29 16:38:08 |
| Test in the VP | Timer interrupt, the VP lists the requirement there |
| RTL revision | rtl:1 |
| Testbench revision | tb:1 |
| Simulator | Verilator 5.054 (example project, not Questa) |
| Machine | vm |
| Test written by | local/deepseek, skill 4-34de0463 |
| Expected result approved by | A. Engineer, 2026-12-29 16:34:16 |
| Test sha256 | `7539a8868e2b1175549f79e174d9b68f800a4fa41fb5725f8afaf80e2b806601` |
| Test case sha256 | `4e29295a1eabe938459ea49b7800f06550dcecfcb1de6b4a53baf8e0e00ed160` |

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
   15  bus_write(ADDR_PERIOD, data_t'(period))
   16  bus_write(ADDR_CTRL, BIT_EN | BIT_IRQ_EN)
   23  bus_write(ADDR_STATUS, BIT_DONE)
   24  wait_cycles(3)
```

## 4. Checks

Selected checker: `sva a_irq`
Lock: tb/demo_sva.sv, 2026-12-29 16:25:55, A. Engineer, evidence: review RVW-DEMO-2: delays of 1, 2 and 3 cycles tried by hand

```
   18  check_no_irq("REQ-DEMO-003", IRQ_TIMER, period - 4)
   20  check_irq("REQ-DEMO-003", IRQ_TIMER, 0, 8)
   21  check_reg("REQ-DEMO-003", ADDR_STATUS, BIT_DONE)
   25  check_no_irq("REQ-DEMO-003", IRQ_TIMER, 10)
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

> - line 20: check_irq("REQ-DEMO-003", IRQ_TIMER, 0, 8) | The range is 8 cycles, the requirement says 2. This check would not catch an interrupt that comes late | Verify that the a_irq assertion is in the check counts of the log
> - line 18: check_no_irq(..., period - 4) | The last 4 cycles before DONE are not checked | Look at irq in this range in the waveform
> - line -: what happens if DONE becomes 1 while IRQ_EN is 0 is not tried | The requirement does not say it, not sure | Ask the owner of the requirement

## 8. Checklist

Mark every item that is true with `[x]`. The test is accepted only if all items are marked.

- [x] The expected result comes from the requirement
- [x] The stimulus really creates the condition in the requirement
- [x] The check looks at the right signal or value at the right time
- [x] Boundary and error cases are covered

Reviewer notes: the 2-cycle limit is measured by a_irq, checked in the counters of the log.

<!-- seal: 646156cc7720c43fda98cff1b3d0624df470678fb6a01687218426b7892b9282 -->

## Appendix: test code

```systemverilog
     1	// Test case : tc_demo_003_01
     2	// Req       : REQ-DEMO-003
     3	// VP test   : Timer interrupt
     4	class tc_demo_003_01 extends generated_base_test;
     5	  `uvm_component_utils(tc_demo_003_01)
     6	
     7	  function new(string name = "tc_demo_003_01", uvm_component parent = null);
     8	    super.new(name, parent);
     9	  endfunction
    10	
    11	  virtual task scenario();
    12	    int period;
    13	    repeat (5) begin
    14	      period = $urandom_range(40, 8);
    15	      bus_write(ADDR_PERIOD, data_t'(period));
    16	      bus_write(ADDR_CTRL, BIT_EN | BIT_IRQ_EN);
    17	      // No interrupt while DONE is 0
    18	      check_no_irq("REQ-DEMO-003", IRQ_TIMER, period - 4);
    19	      // The a_irq assertion measures the 2-cycle limit between DONE and irq
    20	      check_irq("REQ-DEMO-003", IRQ_TIMER, 0, 8);
    21	      check_reg("REQ-DEMO-003", ADDR_STATUS, BIT_DONE);
    22	      // Clear it, the interrupt must go away
    23	      bus_write(ADDR_STATUS, BIT_DONE);
    24	      wait_cycles(3);
    25	      check_no_irq("REQ-DEMO-003", IRQ_TIMER, 10);
    26	    end
    27	  endtask
    28	endclass
```

## Decision

ACCEPTED: A. Engineer, 2026-12-29 16:38:48
