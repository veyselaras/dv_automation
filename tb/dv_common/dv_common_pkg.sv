// Common DV layer: transactions, adapters, scoreboard, packet subscriber, check counters.
// Under configuration control: every change needs a new lock record (tools/lock.sh).
// The package does not depend on the project. The project environment imports it.
package dv_common_pkg;
  // Time checks depend on these units, so they are fixed here and not inherited from `timescale.
  timeunit 1ns;
  timeprecision 1ps;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  // PROJECT: bus address and data width
  parameter int DV_ADDR_W = 32;
  parameter int DV_DATA_W = 32;

  typedef logic [DV_ADDR_W-1:0] addr_t;
  typedef logic [DV_DATA_W-1:0] data_t;
  typedef logic [31:0]          word_t;    // one packet item: a byte or a 16/32-bit word

  typedef enum logic       {BUS_READ = 1'b0, BUS_WRITE = 1'b1} bus_dir_e;
  typedef enum logic       {RESP_OK  = 1'b0, RESP_ERR  = 1'b1} bus_resp_e;
  // PROJECT: illegal bus operations that send_error() can produce
  typedef enum int         {ERR_ADDR, ERR_SIZE, ERR_PROTOCOL}  bus_err_e;

  `include "dv_counter.svh"
  `include "bus_txn.svh"
  `include "packet_txn.svh"
  `include "dv_adapter.svh"
  `include "base_scoreboard.svh"
  `include "packet_watchdog.svh"
  `include "base_packet_subscriber.svh"
  `include "dv_checker_test.svh"
endpackage
