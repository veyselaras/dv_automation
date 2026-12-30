// Common scoreboard. The project only writes predict() and the state of the model; compare and count are here.
//
// Connection in the environment, one of:
//   Register bus : adapter.ap -> bus_imp                      (request and response in one access)
//   Data path    : input adapter -> in_imp, output adapter -> out_imp
//
// predict(t): calls expect_access(...) for every output the requirement demands after this access.
// If nothing is expected it does not call it. Expected values come from the requirement, never from the RTL.
`uvm_analysis_imp_decl(_dv_bus)
`uvm_analysis_imp_decl(_dv_in)
`uvm_analysis_imp_decl(_dv_out)

virtual class base_scoreboard extends uvm_scoreboard;
  uvm_analysis_imp_dv_bus #(bus_txn, base_scoreboard) bus_imp;
  uvm_analysis_imp_dv_in  #(bus_txn, base_scoreboard) in_imp;
  uvm_analysis_imp_dv_out #(bus_txn, base_scoreboard) out_imp;

  // 1: UVM_ERROR if this scoreboard made no check at all.
  // A test without any check always gives a UVM_ERROR (dv_test_api).
  bit mandatory = 1'b0;

  int unsigned n_in;
  int unsigned n_checks;
  int unsigned n_errors;
  protected bus_txn expected_q[$];

  function new(string name, uvm_component parent);
    super.new(name, parent);
    bus_imp = new("bus_imp", this);
    in_imp  = new("in_imp", this);
    out_imp = new("out_imp", this);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    dv_counter::register_source(get_name());
  endfunction

  // ---------------- WRITTEN IN THE PROJECT ----------------
  pure virtual function void predict(bus_txn t);

  // Resets the internal state of the model, if it has any.
  virtual function void model_reset();
  endfunction
  // --------------------------------------------------------

  // Expect an access with the address and direction of t, and with this data and response.
  protected function void expect_access(string req_id, bus_txn t, data_t exp_data, bus_resp_e exp_resp = RESP_OK);
    bus_txn b;
    b = bus_txn::type_id::create("expected");
    b.copy(t);
    b.data = exp_data;
    b.resp = exp_resp;
    expect_txn(req_id, b);
  endfunction

  // For outputs whose address or direction also differs (data path).
  protected function void expect_txn(string req_id, bus_txn b);
    b.req_id = req_id;
    expected_q.push_back(b);
  endfunction

  // Called by the environment when it sees a reset: expectations in flight are no longer valid.
  function void on_reset();
    expected_q.delete();
    model_reset();
  endfunction

  virtual function void write_dv_in(bus_txn t);
    n_in++;
    predict(t);
  endfunction

  virtual function void write_dv_bus(bus_txn t);
    n_in++;
    predict(t);
    if (expected_q.size() != 0) write_dv_out(t);
  endfunction

  virtual function void write_dv_out(bus_txn t);
    bus_txn b;
    string  d;
    if (expected_q.size() == 0) begin
      n_errors++;
      failed("NO_REQ", {"unexpected access: ", t.convert2string()});
      return;
    end
    b = expected_q.pop_front();
    d = b.diff(t);
    n_checks++;
    dv_counter::add(b.req_id, d == "", get_name());
    if (d == "") begin
      `uvm_info("DV_SB", $sformatf("[%s] PASS %s: %s", b.req_id, get_name(), t.convert2string()), UVM_MEDIUM)
    end else begin
      n_errors++;
      `uvm_error("DV_SB", $sformatf("[%s] FAIL %s:%s", b.req_id, get_name(), d))
    end
  endfunction

  // An error without a comparison counts as a failed check, too: the numbers at the end of the log must not hide it
  local function void failed(string req_id, string text);
    dv_counter::add(req_id, 1'b0, get_name());
    `uvm_error("DV_SB", $sformatf("[%s] FAIL %s: %s", req_id, get_name(), text))
  endfunction

  virtual function void check_phase(uvm_phase phase);
    super.check_phase(phase);
    if (expected_q.size() != 0) begin
      n_errors++;
      failed(expected_q[0].req_id, $sformatf("end of test, but %0d expected access(es) never came, the first one: %s", expected_q.size(), expected_q[0].convert2string()));
    end
    if (mandatory && n_checks == 0) begin
      n_errors++;
      `uvm_error("DV_SB", $sformatf("%s: 0 checks", get_name()))
    end
  endfunction

  virtual function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    `uvm_info("DV_SB", $sformatf("SCOREBOARD %s inputs=%0d checks=%0d errors=%0d leftover=%0d",
              get_name(), n_in, n_checks, n_errors, expected_q.size()), UVM_NONE)
  endfunction
endclass
