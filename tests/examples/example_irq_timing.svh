// Test case : example_irq_timing
// Req       : REQ-DEMO-003
// Example from the made-up project. Delete it once the project has its own clean examples.
class example_irq_timing extends generated_base_test;
  `uvm_component_utils(example_irq_timing)

  function new(string name = "example_irq_timing", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task scenario();
    int period;
    // The requirement does not fix the period, so it is random
    repeat (5) begin
      period = $urandom_range(40, 8);
      bus_write(ADDR_PERIOD, data_t'(period));
      bus_write(ADDR_CTRL, BIT_EN | BIT_IRQ_EN);

      // irq must stay 0 while DONE is 0 (4 cycles: measurement margin of the write access)
      check_no_irq("REQ-DEMO-003", IRQ_TIMER, period - 4);
      // The interrupt must come. The a_irq assertion measures the 2-cycle limit between DONE and irq,
      // the range here only shows that the interrupt arrived.
      check_irq("REQ-DEMO-003", IRQ_TIMER, 0, 8);
      check_reg("REQ-DEMO-003", ADDR_STATUS, BIT_DONE);

      // irq returns to 0 after DONE is cleared
      bus_write(ADDR_STATUS, BIT_DONE);
      wait_cycles(3);
      check_no_irq("REQ-DEMO-003", IRQ_TIMER, 10);
    end
  endtask
endclass
