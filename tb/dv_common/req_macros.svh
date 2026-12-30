// UVM messages with the requirement they belong to, for checkers that do not come from the base classes, for example an existing subscriber.
// Each one takes the place of a UVM message. It keeps the ID and the text, puts the requirement in front and counts the check:
//   `uvm_error(get_full_name(), "wrong data")   becomes   `req_error("REQ-DEMO-006", get_full_name(), "wrong data")
//   UVM_ERROR status_sub.svh(42) @ 1250000: uvm_test_top.env.status_sub [uvm_test_top.env.status_sub] [REQ-DEMO-006] FAIL wrong data
//
//   `req_error, `req_fatal   a check that failed
//   `req_info                a check that passed
//   `req_passed              a check that passed and has no message of its own: if (a !== b) `req_error(...) else `req_passed("REQ-DEMO-006")
//   `req_warning             only puts the requirement in front, does not count
//   `req_check               all in one, for new code: `req_check("REQ-DEMO-006", a === b, "data")
// Several requirements: "REQ-DEMO-006 REQ-DEMO-007"
//
// tools/req_ids.sh puts them into an existing file. The compile list needs dv_common_pkg.sv before the package of the environment, and
// report_phase of the base test one line, so that the log ends with the number of checks of each requirement:
//   dv_common_pkg::dv_counter::report();
`ifndef REQ_MACROS_SVH
`define REQ_MACROS_SVH

`define req_error(REQ, ID, MSG) \
  begin \
    dv_common_pkg::dv_counter::add_all(REQ, 1'b0, get_full_name()); \
    `uvm_error(ID, $sformatf("[%s] FAIL %s", REQ, MSG)) \
  end

`define req_fatal(REQ, ID, MSG) \
  begin \
    dv_common_pkg::dv_counter::add_all(REQ, 1'b0, get_full_name()); \
    `uvm_fatal(ID, $sformatf("[%s] FAIL %s", REQ, MSG)) \
  end

`define req_info(REQ, ID, MSG, VERBOSITY) \
  begin \
    dv_common_pkg::dv_counter::add_all(REQ, 1'b1, get_full_name()); \
    `uvm_info(ID, $sformatf("[%s] PASS %s", REQ, MSG), VERBOSITY) \
  end

`define req_warning(REQ, ID, MSG) \
  begin \
    `uvm_warning(ID, $sformatf("[%s] %s", REQ, MSG)) \
  end

`define req_passed(REQ) \
  begin \
    dv_common_pkg::dv_counter::add_all(REQ, 1'b1, get_full_name()); \
  end

`define req_check(REQ, OK, MSG) \
  begin \
    if (OK) `req_info(REQ, get_full_name(), MSG, UVM_LOW) \
    else    `req_error(REQ, get_full_name(), MSG) \
  end

`endif
