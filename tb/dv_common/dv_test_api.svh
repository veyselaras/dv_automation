// The only interface that generated tests use. Under configuration control.
// A generated test only writes scenario(); reset, objections, counting and the "no checks" rule are here.
//
// dv_parent_test: the base test of the project. It is defined in one line before this file:
//   typedef project_base_test dv_parent_test;
//
// The prim_* tasks are written once per project in generated_base_test.svh, on top of the VIP.
// Tests cannot call them (check.sh rejects such a test).
virtual class dv_test_api extends dv_parent_test;

  local bus_resp_e m_resp;                 // response of the last bus access: tests read it with last_resp()
  int        drain_cycles = 20;            // cycles to wait at the end of the scenario for accesses in flight
  time       test_timeout = 10ms;          // UVM_FATAL if the test hangs. A longer test sets it in new()

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  // ============ PRIMITIVES (written once per project) ============
  // Leave out a primitive that the project does not use: a call gives a UVM_FATAL, it does not pass silently.
  protected virtual task prim_ready();                                              endtask  // wait until the environment is ready
  protected virtual task prim_reset(int cycles);                                    prim_missing("prim_reset"); endtask
  protected virtual task prim_wait(int cycles);                                     prim_missing("prim_wait");  endtask
  protected virtual task prim_write(addr_t addr, data_t data, output bus_resp_e resp);  resp = RESP_ERR; prim_missing("prim_write"); endtask
  protected virtual task prim_read(addr_t addr, output data_t data, output bus_resp_e resp); data = 'x; resp = RESP_ERR; prim_missing("prim_read"); endtask
  protected virtual task prim_error(bus_err_e kind, addr_t addr, data_t data, output bus_resp_e resp); resp = RESP_ERR; prim_missing("prim_error"); endtask
  protected virtual task prim_irq(int idx, output logic level);                     level = 1'bx; prim_missing("prim_irq"); endtask
  protected virtual task prim_set(string name, data_t value);                       prim_missing("prim_set"); endtask
  protected virtual task prim_get(string name, output data_t value);                value = 'x; prim_missing("prim_get"); endtask

  protected function void prim_missing(string name);
    `uvm_fatal("DV_API", $sformatf("%s is not implemented in this project (generated_base_test.svh)", name))
  endfunction

  // ============ STIMULUS TASKS ============
  task do_reset(int cycles = 10);
    packet_checks(1'b0);
    prim_reset(cycles);
    packet_checks(1'b1);
  endtask

  // No packet is awaited during reset. When reset ends, interfaces that start by themselves wait for their first packet.
  local function void packet_checks(bit on);
    base_packet_subscriber::set_all(on);
    packet_watchdog::set_all(on);
  endfunction

  local function void packet_check(string name, bit on);
    if (base_packet_subscriber::set_one(name, on)) return;
    if (packet_watchdog::set_one(name, on)) return;
    `uvm_fatal("DV_API", $sformatf("packets_on/off: there is no packet subscriber named '%s'", name))
  endfunction

  // Call right after the test opened a packet interface (wrote its enable bit): the first packet is awaited from here.
  function void packets_on(string name);
    packet_check(name, 1'b1);
  endfunction

  // Call after the test closed a packet interface: a packet that starts later is an error.
  function void packets_off(string name);
    packet_check(name, 1'b0);
  endfunction

  task wait_cycles(int n);
    prim_wait(n);
  endtask

  task bus_write(addr_t addr, data_t data);
    prim_write(addr, data, m_resp);
    `uvm_info("DV_API", $sformatf("bus_write addr=0x%0h data=0x%0h resp=%s", addr, data, m_resp.name()), UVM_MEDIUM)
  endtask

  task bus_read(addr_t addr, output data_t data);
    prim_read(addr, data, m_resp);
    `uvm_info("DV_API", $sformatf("bus_read addr=0x%0h data=0x%0h resp=%s", addr, data, m_resp.name()), UVM_MEDIUM)
  endtask

  function bus_resp_e last_resp();
    return m_resp;
  endfunction

  // Illegal bus access (undefined address, wrong size...). It drives a bad stimulus, it does not modify the RTL.
  task send_error(bus_err_e kind, addr_t addr, data_t data = '0);
    prim_error(kind, addr, data, m_resp);
    `uvm_info("DV_API", $sformatf("send_error kind=%s addr=0x%0h resp=%s", kind.name(), addr, m_resp.name()), UVM_MEDIUM)
  endtask

  // Waits for the interrupt, does NOT check. Use check_irq to check.
  task wait_irq(int idx, int max_cycles, output bit seen);
    logic level;
    seen = 1'b0;
    for (int i = 0; i <= max_cycles; i++) begin
      prim_irq(idx, level);
      if (level === 1'b1) begin
        seen = 1'b1;
        break;
      end
      if (i < max_cycles) prim_wait(1);
    end
  endtask

  // Waits until this checker (subscriber, scoreboard, SVA) has made at least 'count' new checks.
  // Does NOT check: it just returns on timeout. The checker itself reports a packet that never arrives.
  task wait_checks(string source, int count, int max_cycles);
    int unsigned base;
    int          chunk, elapsed;
    base    = dv_counter::count(source);
    chunk   = (max_cycles > 1000) ? max_cycles / 1000 : 1;
    elapsed = 0;
    while (elapsed < max_cycles && dv_counter::count(source) < base + count) begin
      prim_wait(chunk);
      elapsed += chunk;
    end
    `uvm_info("DV_API", $sformatf("wait_checks %s: %0d checks in %0d cycles", source, dv_counter::count(source) - base, elapsed), UVM_MEDIUM)
  endtask

  task set_input(string name, data_t value);
    prim_set(name, value);
  endtask

  task get_output(string name, output data_t value);
    prim_get(name, value);
  endtask

  // ============ CHECK TASKS: the first argument is always the Req ID ============
  function void check_eq(string req_id, string what, data_t act, data_t exp);
    result(req_id, (act === exp) && !$isunknown(exp), $sformatf("%s expected=0x%0h actual=0x%0h", what, exp, act));
  endfunction

  task check_reg(string req_id, addr_t addr, data_t exp, data_t mask = '1);
    data_t act;
    bus_read(addr, act);
    result(req_id, ((act & mask) === (exp & mask)) && !$isunknown(exp & mask) && (m_resp === RESP_OK),
           $sformatf("reg[0x%0h] mask=0x%0h expected=0x%0h actual=0x%0h resp=%s",
                     addr, mask, exp & mask, act & mask, m_resp.name()));
  endtask

  // Response of the last bus access
  function void check_resp(string req_id, bus_resp_e exp);
    result(req_id, m_resp === exp, $sformatf("resp expected=%s actual=%s", exp.name(), m_resp.name()));
  endfunction

  // The interrupt must come within [min_cycles, max_cycles] after the call.
  task check_irq(string req_id, int idx, int min_cycles, int max_cycles);
    logic level;
    int   elapsed;
    elapsed = -1;
    for (int i = 0; i <= max_cycles; i++) begin
      prim_irq(idx, level);
      if (level === 1'b1) begin
        elapsed = i;
        break;
      end
      if (i < max_cycles) prim_wait(1);
    end
    result(req_id, (elapsed >= 0) && (elapsed >= min_cycles),
           $sformatf("irq[%0d] expected=%0d..%0d cycles actual=%0d (-1: never)", idx, min_cycles, max_cycles, elapsed));
  endtask

  // The interrupt must stay 0 for this many cycles.
  task check_no_irq(string req_id, int idx, int cycles);
    logic level;
    int   first;
    first = -1;
    for (int i = 0; i <= cycles; i++) begin
      prim_irq(idx, level);
      if (level !== 1'b0) begin
        first = i;
        break;
      end
      if (i < cycles) prim_wait(1);
    end
    result(req_id, first < 0, $sformatf("irq[%0d] expected=0 for %0d cycles, first violation at cycle %0d (-1: none)", idx, cycles, first));
  endtask

  task check_output(string req_id, string name, data_t exp, data_t mask = '1);
    data_t act;
    prim_get(name, act);
    result(req_id, ((act & mask) === (exp & mask)) && !$isunknown(exp & mask),
           $sformatf("%s expected=0x%0h actual=0x%0h", name, exp & mask, act & mask));
  endtask

  local function void result(string req_id, bit ok, string text);
    dv_counter::add(req_id, ok);
    if (ok) `uvm_info("DV_CHECK", $sformatf("[%s] PASS %s", req_id, text), UVM_LOW)
    else    `uvm_error("DV_CHECK", $sformatf("[%s] FAIL %s", req_id, text))
  endfunction

  // ============ TEST FLOW ============
  virtual task scenario();
    `uvm_fatal("DV_API", "scenario() is not written")
  endtask

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this, "scenario");
    fork
      super.run_phase(phase);
      begin
        #(test_timeout);
        `uvm_fatal("DV_API", $sformatf("the test did not end within %0t (test_timeout)", test_timeout))
      end
    join_none
    prim_ready();
    packet_checks(1'b1);
    scenario();
    prim_wait(drain_cycles);
    phase.drop_objection(this, "scenario");
  endtask

  virtual function void check_phase(uvm_phase phase);
    super.check_phase(phase);
    if (dv_counter::total == 0) `uvm_error("DV_COUNT", "0 checks: this test did not check anything")
  endfunction

  virtual function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    dv_counter::report();
  endfunction
endclass
