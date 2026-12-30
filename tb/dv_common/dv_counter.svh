// Check counter. Every check reports here: checks inside a test, scoreboards, subscribers, SVA.
// The run scripts read these log lines, so their format must not change:
//   FIRST_CHECK <Req ID> <source>                          at the moment a checker checks a requirement for the first time
//   CHECKS_REQ <Req ID> <source>=<count> FAILED=<count>    at the end: which requirements this log checked
//   CHECKS_TOTAL=<count> FAILED=<count>
//   NOT_MEASURED <Req ID> <source> <what>
// source: "test" (check_* tasks) or the name of the checker, the same name as in the test case, or its full path
// (req_macros.svh). A test does not pass if its approved checker made no check for its requirement.
//
// The message of a check starts with its requirement: "[REQ-DEMO-003] PASS ..." or "[REQ-DEMO-003] FAIL ...".
// tools/req_log.sh lists which log checked which requirement.
//
// SVA: do not count in the pass action of "assert property", it can also run when the condition never occurs
// (vacuous pass). Count the moment the condition really occurs, and report the failure in the fail action:
//   a_check: assert property (p) else dv_counter::sva_fail("REQ-DEMO-003", "a_irq");
//   always @(posedge clk) if (rst_n && $rose(condition)) dv_counter::add("REQ-DEMO-003", 1'b1, "a_irq");
class dv_counter;
  static int unsigned total;
  static int unsigned failed;
  static int unsigned per_key[string];          // key: "<Req ID> <source>"
  static int unsigned per_key_failed[string];
  static int unsigned per_source[string];       // key: source
  static bit          source_known[string];
  static bit          reported;
  static int unsigned reported_total;

  static function void add(string req_id, bit ok, string source = "test");
    string k;
    k = {(req_id == "") ? "NO_REQ" : req_id, " ", source};
    if (!per_key.exists(k)) begin
      per_key[k]        = 0;
      per_key_failed[k] = 0;
      `uvm_info("DV_COUNT", {"FIRST_CHECK ", k}, UVM_NONE)
    end
    total++;
    per_key[k]++;
    if (!per_source.exists(source)) per_source[source] = 0;
    per_source[source]++;
    if (!ok) begin
      failed++;
      per_key_failed[k]++;
    end
  endfunction

  // One check for several requirements: "REQ-DEMO-003 REQ-DEMO-004"
  static function void add_all(string req_ids, bit ok, string source);
    string id;
    id = "";
    for (int i = 0; i <= req_ids.len(); i++) begin
      if (i == req_ids.len() || req_ids.substr(i, i) == " ") begin
        if (id != "") add(id, ok, source);
        id = "";
      end else begin
        id = {id, req_ids.substr(i, i)};
      end
    end
  endfunction

  // Checkers are identified by name in the log. If two had the same name, a working one would hide a dead one.
  static function void register_source(string source);
    if (source_known.exists(source))
      `uvm_fatal("DV_COUNT", $sformatf("two checkers are named '%s'. Give them different names in create(), for example %s_0 and %s_1", source, source, source))
    source_known[source] = 1'b1;
  endfunction

  // Number of checks this checker has made so far. The name also finds a checker that is counted under its full path
  static function int unsigned count(string source);
    int unsigned n;
    string       tail;
    n    = 0;
    tail = {".", source};
    foreach (per_source[s])
      if (s == source || (s.len() > tail.len() && s.substr(s.len() - tail.len(), s.len() - 1) == tail)) n += per_source[s];
    return n;
  endfunction

  // A measurement that is configured in a checker but never happened in this test
  static function void not_measured(string req_id, string source, string what);
    `uvm_info("DV_COUNT", $sformatf("NOT_MEASURED %s %s %s", req_id, source, what), UVM_NONE)
  endfunction

  static function void sva_fail(string req_id, string name);
    add(req_id, 1'b0, name);
    `uvm_error("DV_SVA", $sformatf("[%s] FAIL assertion %s", req_id, name))
  endfunction

  // To be called in report_phase of the test. A second call, for example from a base class, prints nothing new
  static function void report();
    if (reported && reported_total == total) return;
    reported       = 1'b1;
    reported_total = total;
    foreach (per_key[k])
      `uvm_info("DV_COUNT", $sformatf("CHECKS_REQ %s=%0d FAILED=%0d", k, per_key[k], per_key_failed[k]), UVM_NONE)
    `uvm_info("DV_COUNT", $sformatf("CHECKS_TOTAL=%0d FAILED=%0d", total, failed), UVM_NONE)
  endfunction
endclass
