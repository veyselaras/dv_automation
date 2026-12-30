// Tests a checker on its own: made-up packets or bus accesses go straight into it, neither the DUT nor the VIP takes part.
// A sequence that follows the requirement must stay quiet, a wrong one must give an error.
//
// The cases come from a list that a person approved (checker_tests/<checker>.cases). tools/checker_test.sh writes a class with
// create_checker() and cases() from it, nothing in that class is written by a model or by hand.
//
// Every case has its own copy of the checker, all of them run at the same time. An error of a copy is counted for its case and shown as
// UVM_INFO. If a case does not behave as the list says, that is a UVM_ERROR of this test.
//
// A checker that takes another type than packet_txn or bus_txn, for example the item of the VIP: derive a class from this one in the
// project, override start_checker(), stop_checker() and deliver_...(), and write its name into CHECKER_BASE in settings.sh.
typedef enum int {STEP_PACKET, STEP_WAIT, STEP_OPEN, STEP_CLOSE, STEP_RESET, STEP_BUS, STEP_IN, STEP_OUT} dv_step_e;

class dv_step;
  dv_step_e  kind;
  word_t     data[$];
  real       after_us;     // packet: from the start of the packet before it, or from the opening of the interface, to its start
  real       lasts_us;     // packet: from its start to its end; wait: how long
  bit        bad;          // packet that the VIP reports as bad
  bus_dir_e  dir;
  addr_t     addr;
  data_t     value;
  bus_resp_e resp;
endclass

class dv_case;
  string        name;
  string        req_id;
  bit           expect_error;
  dv_step       steps[$];
  uvm_component unit;          // the copy of the checker
  bit           counting;      // between the first and the last step
  int unsigned  n_errors;
  string        messages;      // the first three
endclass

typedef class dv_checker_test;

// Errors of a copy of the checker are the result of its case, not of the simulation
class dv_case_catcher extends uvm_report_catcher;
  dv_checker_test owner;

  function new(string name = "dv_case_catcher");
    super.new(name);
  endfunction

  virtual function action_e catch();
    uvm_report_object client;
    if (get_severity() != UVM_ERROR && get_severity() != UVM_FATAL) return THROW;
    client = get_client();
    if (client == null || !owner.belongs_to_case(client.get_full_name(), get_message())) return THROW;
    set_severity(UVM_INFO);
    set_action(UVM_DISPLAY);
    return THROW;
  endfunction
endclass

virtual class dv_checker_test extends uvm_test;
  protected string  source;          // name of the checker, as in the test cases
  local dv_case     m_cases[$];
  local dv_case_catcher m_catcher;
  local int         m_running;
  local bit         m_started;       // an error before this point is a problem of the checker or of this test, not a result
  local bit         m_check_phase;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  // ---------------- written by tools/checker_test.sh ----------------
  pure virtual function uvm_component create_checker(string name);
  pure virtual function void cases();

  protected function void add_case(string name, string req_id, bit expect_error);
    dv_case c;
    c = new();
    c.name         = name;
    c.req_id       = req_id;
    c.expect_error = expect_error;
    m_cases.push_back(c);
  endfunction

  local function dv_step add_step(dv_step_e kind);
    dv_step s;
    s = new();
    s.kind = kind;
    m_cases[m_cases.size() - 1].steps.push_back(s);
    return s;
  endfunction

  // data: hexadecimal items with a space between them, for example "A5 01 3C E2"
  protected function void packet(string data, real after_us, real lasts_us, bit bad = 1'b0);
    dv_step s;
    string  item;
    s = add_step(STEP_PACKET);
    s.after_us = after_us;
    s.lasts_us = lasts_us;
    s.bad      = bad;
    item = "";
    for (int i = 0; i <= data.len(); i++) begin
      if (i == data.len() || data.substr(i, i) == " ") begin
        if (item != "") s.data.push_back(word_t'(item.atohex()));
        item = "";
      end else begin
        item = {item, data.substr(i, i)};
      end
    end
  endfunction

  protected function void pause(real us);
    dv_step s;
    s = add_step(STEP_WAIT);
    s.lasts_us = us;
  endfunction

  protected function void control(dv_step_e kind);      // STEP_OPEN, STEP_CLOSE, STEP_RESET
    dv_step s;
    s = add_step(kind);
  endfunction

  protected function void access(dv_step_e kind, bus_dir_e dir, addr_t addr, data_t value, bus_resp_e resp);      // STEP_BUS, STEP_IN, STEP_OUT
    dv_step s;
    s = add_step(kind);
    s.dir   = dir;
    s.addr  = addr;
    s.value = value;
    s.resp  = resp;
  endfunction

  // ---------------- how a checker is driven; the project overrides these for another type of checker ----------------
  virtual function void start_checker(uvm_component unit);      // as right after a reset
    base_packet_subscriber p;
    base_scoreboard        b;
    if ($cast(p, unit))      p.activate();
    else if ($cast(b, unit)) b.on_reset();
    else no_way(unit);
  endfunction

  virtual function void stop_checker(uvm_component unit);       // nothing more is sent
    base_packet_subscriber p;
    if ($cast(p, unit)) p.deactivate();
  endfunction

  virtual function void deliver_packet(uvm_component unit, packet_txn t);
    base_packet_subscriber p;
    if ($cast(p, unit)) p.write(t);
    else no_way(unit);
  endfunction

  virtual function void deliver_access(uvm_component unit, dv_step_e kind, bus_txn t);
    base_scoreboard b;
    if (!$cast(b, unit)) no_way(unit);
    else if (kind == STEP_IN)  b.write_dv_in(t);
    else if (kind == STEP_OUT) b.write_dv_out(t);
    else                       b.write_dv_bus(t);
  endfunction

  protected function void no_way(uvm_component unit);
    `uvm_fatal("DV_CTEST", $sformatf("%s is neither a base_packet_subscriber nor a base_scoreboard for this kind of step. See CHECKER_BASE in settings.sh", unit.get_type_name()))
  endfunction
  // -------------------------------------------------------------------------------------------------------------------

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    cases();
    m_catcher = new("dv_case_catcher");
    m_catcher.owner = this;
    uvm_report_cb::add(null, m_catcher);
    foreach (m_cases[i]) m_cases[i].unit = create_checker($sformatf("c%0d_%s", i + 1, source));
  endfunction

  // Called for every error. 1: it came from a copy of the checker and was counted for its case.
  function bit belongs_to_case(string path, string message);
    string own;
    if (!m_started) return 1'b0;
    foreach (m_cases[i]) begin
      own = m_cases[i].unit.get_full_name();
      if (path != own && !(path.len() > own.len() && path.substr(0, own.len()) == {own, "."})) continue;
      if (m_cases[i].counting || m_check_phase) begin
        m_cases[i].n_errors++;
        if (m_cases[i].n_errors <= 3) m_cases[i].messages = {m_cases[i].messages, (m_cases[i].n_errors == 1) ? "" : " // ", message};
      end
      return 1'b1;
    end
    return 1'b0;
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #1us;
    m_started = 1'b1;
    m_running = m_cases.size();
    foreach (m_cases[i]) begin
      automatic dv_case c = m_cases[i];
      fork
        play(c);
      join_none
    end
    wait (m_running == 0);
    #1ns;
    m_check_phase = 1'b1;
    phase.drop_objection(this);
  endtask

  local task play(dv_case c);
    dv_step    s;
    packet_txn p;
    bus_txn    b;
    realtime   previous, t_start, t_end;
    c.counting = 1'b1;
    previous   = $realtime;
    start_checker(c.unit);
    foreach (c.steps[k]) begin
      s = c.steps[k];
      case (s.kind)
        STEP_PACKET: begin
          t_start = previous + s.after_us * 1us;
          t_end   = t_start + s.lasts_us * 1us;
          if (t_end > $realtime) #(t_end - $realtime);
          p = packet_txn::type_id::create("p");
          p.data       = s.data;
          p.t_start    = t_start;
          p.t_end      = t_end;
          p.resolution = 1ps;
          p.err        = s.bad;
          deliver_packet(c.unit, p);
          previous = t_start;
        end
        STEP_WAIT:  #(s.lasts_us * 1us);
        STEP_CLOSE: stop_checker(c.unit);
        STEP_OPEN, STEP_RESET: begin
          if (s.kind == STEP_RESET) stop_checker(c.unit);
          start_checker(c.unit);
          previous = $realtime;
        end
        default: begin
          #10ns;
          b = bus_txn::type_id::create("b");
          b.dir  = s.dir;
          b.addr = s.addr;
          b.data = s.value;
          b.resp = s.resp;
          deliver_access(c.unit, s.kind, b);
        end
      endcase
    end
    stop_checker(c.unit);
    c.counting = 1'b0;
    m_running--;
  endtask

  // The scripts read these lines, so their format must not change
  virtual function void report_phase(uvm_phase phase);
    int unsigned n_wrong;
    super.report_phase(phase);
    m_started = 1'b0;
    n_wrong   = 0;
    foreach (m_cases[i]) begin
      `uvm_info("DV_CTEST", $sformatf("CASE %0d|%s|%s|%0d|%s", i + 1, m_cases[i].req_id, m_cases[i].expect_error ? "error" : "quiet", m_cases[i].n_errors, m_cases[i].messages), UVM_NONE)
      if (m_cases[i].expect_error != (m_cases[i].n_errors != 0)) begin
        n_wrong++;
        `uvm_error("DV_CTEST", $sformatf("[%s] case %0d (%s): expected %s, the checker %s", m_cases[i].req_id, i + 1, m_cases[i].name,
                   m_cases[i].expect_error ? "an error" : "no error", m_cases[i].expect_error ? "stayed quiet" : "gave an error"))
      end
    end
    `uvm_info("DV_COUNT", $sformatf("CHECKS_TOTAL=%0d FAILED=%0d", m_cases.size(), n_wrong), UVM_NONE)
  endfunction
endclass
