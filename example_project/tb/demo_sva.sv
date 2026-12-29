// EXAMPLE SVA checker: REQ-DEMO-003, irq within 2 clock cycles.
module demo_sva (input logic clk, input logic rst_n, input logic done, input logic ie, input logic irq);
  import dv_common_pkg::*;
  property p_irq;
    @(posedge clk) disable iff (!rst_n) $rose(done && ie) |-> ##[0:2] irq;
  endproperty
  a_check: assert property (p_irq) else dv_counter::sva_fail("REQ-DEMO-003", "a_irq");
  // Counts the moment the condition really occurs, so a vacuous pass is not counted as a check
  always @(posedge clk) if (rst_n && $rose(done && ie)) dv_counter::add("REQ-DEMO-003", 1'b1, "a_irq");
endmodule
