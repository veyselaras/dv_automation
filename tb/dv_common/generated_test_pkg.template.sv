// TEMPLATE. Save a copy as generated_test_pkg.sv and add it once to the compile list.
// Needs these include directories (+incdir): tb/dv_common, tests, prompt
package generated_test_pkg;
  timeunit 1ns;
  timeprecision 1ps;
  import uvm_pkg::*;
  import dv_common_pkg::*;
  import PROJECT_PKG::*;                   // PROJECT: package with the environment and the base test
  `include "uvm_macros.svh"

  typedef PROJECT_BASE_TEST dv_parent_test; // PROJECT: base test of the project

  `include "constants.svh"                 // register addresses and bits (prompt/)
  `include "dv_test_api.svh"
  `include "generated_base_test.svh"
  `include "generated_list.svh"            // tests/generated_list.svh: nightly.sh rewrites it for every test
endpackage
