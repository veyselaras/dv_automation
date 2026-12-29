module tb_top;
  timeunit 1ns;
  timeprecision 1ps;
  import uvm_pkg::*;
  import generated_test_pkg::*;

  logic clk = 1'b0;
  always #5 clk = ~clk;

  demo_if vif (.clk(clk));

  demo_timer dut (
    .clk(clk), .rst_n(vif.rst_n), .sel(vif.sel), .wr(vif.wr), .addr(vif.addr), .wdata(vif.wdata),
    .ready(vif.ready), .rdata(vif.rdata), .err(vif.err), .irq(vif.irq)
  );

  demo_status_tx status_tx (
    .clk(clk), .rst_n(vif.rst_n), .st_valid(vif.st_valid), .st_data(vif.st_data), .st_last(vif.st_last)
  );

  demo_sva sva (.clk(clk), .rst_n(vif.rst_n), .done(dut.done_q), .ie(dut.ie_q), .irq(vif.irq));

  initial begin
    vif.rst_n = 1'b0;
    vif.sel   = 1'b0;
    uvm_config_db#(virtual demo_if)::set(null, "*", "vif", vif);
    run_test();
  end
endmodule
