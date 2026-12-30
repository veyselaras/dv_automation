// Optional: a top module without the DUT, for tools/checker_test.sh (CHECKER_RUN_CMD in settings.sh). The clock of the normal testbench does
// not run here, so checkers with long periods (milliseconds) are tested in seconds. Add it to the compile list if you use it.
module dv_checker_top;
  timeunit 1ns;
  timeprecision 1ps;
  import uvm_pkg::*;
  import generated_test_pkg::*;
  initial run_test();
endmodule
