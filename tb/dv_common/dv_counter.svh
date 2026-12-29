// Check counter. Every check reports here: checks inside a test, scoreboards, subscribers, SVA.
// The run scripts read these log lines, so their format must not change:
//   CHECKS_REQ <Req ID> <source>=<count> FAILED=<count>
//   CHECKS_TOTAL=<count> FAILED=<count>
//   NOT_MEASURED <Req ID> <source> <what>
// source: "test" (check_* tasks) or the name of the checker, the same name as in the test case. A test does not
// pass if its approved checker made no check for its requirement.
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

  static function void add(string req_id, bit ok, string source = "test");
    string k;
    k = {(req_id == "") ? "NO_REQ" : req_id, " ", source};
    if (!per_key.exists(k)) begin
      per_key[k]        = 0;
      per_key_failed[k] = 0;
    end
    total++;
    per_key[k]++;
    per_source[source] = count(source) + 1;
    if (!ok) begin
      failed++;
      per_key_failed[k]++;
    end
  endfunction

  // Checkers are identified by name in the log. If two had the same name, a working one would hide a dead one.
  static function void register_source(string source);
    if (source_known.exists(source))
      `uvm_fatal("DV_COUNT", $sformatf("two checkers are named '%s'. Give them different names in create(), for example %s_0 and %s_1", source, source, source))
    source_known[source] = 1'b1;
  endfunction

  // Number of checks this checker has made so far
  static function int unsigned count(string source);
    return per_source.exists(source) ? per_source[source] : 0;
  endfunction

  // A measurement that is configured in a checker but never happened in this test
  static function void not_measured(string req_id, string source, string what);
    `uvm_info("DV_COUNT", $sformatf("NOT_MEASURED %s %s %s", req_id, source, what), UVM_NONE)
  endfunction

  static function void sva_fail(string req_id, string name);
    add(req_id, 1'b0, name);
    `uvm_error("DV_SVA", $sformatf("[%s] assertion %s failed", req_id, name))
  endfunction

  static function void report();
    foreach (per_key[k])
      `uvm_info("DV_COUNT", $sformatf("CHECKS_REQ %s=%0d FAILED=%0d", k, per_key[k], per_key_failed[k]), UVM_NONE)
    `uvm_info("DV_COUNT", $sformatf("CHECKS_TOTAL=%0d FAILED=%0d", total, failed), UVM_NONE)
  endfunction
endclass
