// Common subscriber for interfaces that send constant packets. The project only writes setup().
//
// Checks on every packet: content (against the constant packet), period (start to start), duration (start to end).
// The packet_watchdog inside detects packets that never arrive. The log has the smallest and largest measured times.
//
// Connection : adapter.ap.connect(status_sub.analysis_export);
// Reset      : do_reset() stops all subscribers and starts them again when reset ends. The time to the first packet
//              counts from there (use SVA if clock-cycle accuracy is needed). If an enable bit opens the interface,
//              set start_after_reset = 0 in setup(); the test calls packets_on("<name>") after it writes the bit.
// Packets with different periods on one line: one instance for each, separated by is_mine(). The adapter reports
// packets that no instance owns at the end of the test.
virtual class base_packet_subscriber extends uvm_subscriber #(packet_txn);

  // ---------------- WRITTEN IN THE PROJECT ----------------
  // Calls add_packet(), period_us(), duration_us(), first_packet_us().
  // Values come from the requirement, not from the RTL or a waveform. Times are plain numbers in microseconds:
  // 200ns -> 0.2, 50ms -> 50000. Do not write "2.1us": a time value from another package arrives without its unit.
  pure virtual function void setup();

  // Optional: is this packet for this subscriber (for example t.data[0] == 32'hA5)?
  virtual function bit is_mine(packet_txn t);
    return 1'b1;
  endfunction

  // Optional: fields that change from packet to packet (counter, checksum). Returns "" or a description of the error.
  // Leave these fields out of the constant comparison with add_packet_masked(). i: position in the packet list.
  virtual function string extra_check(packet_txn t, int i);
    return "";
  endfunction
  // --------------------------------------------------------

  // 1: the list repeats (the same constant packets keep coming). 0: the list is expected once, more is an error.
  bit cyclic = 1'b1;
  bit start_after_reset = 1'b1;   // 1: the interface starts by itself after reset
  static base_packet_subscriber registry[string];

  int unsigned n_packets;
  protected packet_watchdog watchdog;

  local word_t   m_data[$][$];
  local word_t   m_mask[$][$];    // empty: every bit is compared
  local string   m_req[$];
  local bit      m_seen[$];       // this packet of the list was compared at least once
  local int      m_next;
  local string   m_period_req, m_duration_req, m_first_req;
  local realtime m_period_min, m_period_max, m_duration_min, m_duration_max, m_first_max;
  local bit      m_closed, m_was_closed, m_started, m_has_previous;
  local realtime m_t0, m_closed_at, m_previous_start;
  local realtime m_meas_period_min, m_meas_period_max, m_meas_duration_min, m_meas_duration_max;
  local int unsigned n_content_errors, n_first, n_period, n_period_errors, n_duration, n_duration_errors, n_unexpected, n_not_mine;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    watchdog = packet_watchdog::type_id::create("watchdog", this);
    registry[get_name()] = this;
    setup();
    if (m_req.size() == 0) `uvm_fatal("DV_PACKET", $sformatf("%s: setup() has no add_packet()", get_name()))
    watchdog.has_owner         = 1'b1;
    watchdog.start_after_reset = start_after_reset;
    watchdog.configure_us((m_period_req != "") ? m_period_req : ((m_first_req != "") ? m_first_req : m_req[0]), get_name(),
                          m_first_max / 1us, m_period_max / 1us, m_duration_max / 1us);
  endfunction

  // ---------------- called from setup() ----------------
  // One expected constant packet. If called more than once, the packets are expected in this order.
  protected function void add_packet(string req_id, word_t data[$]);
    word_t all_bits[$];
    all_bits.delete();
    add_packet_masked(req_id, data, all_bits);
  endfunction

  // mask: 1 for the bits to compare. Give 0 for an item that changes.
  protected function void add_packet_masked(string req_id, word_t data[$], word_t mask[$]);
    if (data.size() == 0) `uvm_fatal("DV_PACKET", $sformatf("%s: empty packet", get_name()))
    if (mask.size() != 0 && mask.size() != data.size())
      `uvm_fatal("DV_PACKET", $sformatf("%s: mask size (%0d) differs from packet size (%0d)", get_name(), mask.size(), data.size()))
    m_req.push_back(req_id);
    m_data.push_back(data);
    m_mask.push_back(mask);
    m_seen.push_back(1'b0);
  endfunction

  // From the start of one packet to the start of the next
  protected function void period_us(string req_id, real min, real max);
    m_period_req = req_id;
    m_period_min = min * 1us;
    m_period_max = max * 1us;
  endfunction

  // From the start to the end of one packet
  protected function void duration_us(string req_id, real min, real max);
    m_duration_req = req_id;
    m_duration_min = min * 1us;
    m_duration_max = max * 1us;
  endfunction

  // From the end of reset (or from packets_on) to the start of the first packet
  protected function void first_packet_us(string req_id, real max);
    m_first_req = req_id;
    m_first_max = max * 1us;
  endfunction

  // ---------------- reset and enable ----------------
  // The interface was opened: the first packet is awaited from now on. Does nothing if packets already flow.
  function void activate();
    if (!m_closed && m_has_previous) return;
    m_t0           = $realtime;
    m_started      = 1'b1;
    m_closed       = 1'b0;
    m_has_previous = 1'b0;
    m_next         = 0;
    watchdog.activate();
  endfunction

  // The interface was closed: a packet that starts after this is an error.
  function void deactivate();
    m_closed     = 1'b1;
    m_was_closed = 1'b1;
    m_closed_at  = $realtime;
    watchdog.deactivate();
  endfunction

  // Both are called by dv_test_api: do_reset() controls all of them, packets_on/off the named one.
  static function void set_all(bit on);
    foreach (registry[k]) begin
      if (!on)                                registry[k].deactivate();
      else if (registry[k].start_after_reset) registry[k].activate();
    end
  endfunction

  static function bit set_one(string name, bit on);    // 0 if there is no subscriber with this name
    if (!registry.exists(name)) return 1'b0;
    if (on) registry[name].activate();
    else    registry[name].deactivate();
    return 1'b1;
  endfunction

  // ---------------- compare ----------------
  virtual function void write(packet_txn t);
    realtime elapsed;
    string   d;
    int      i;

    // With a wrong VIP time unit every time would be off by 1000. Catch it at the first packet.
    // The VIP rounds to its own unit, so one unit of slack is allowed.
    if (t.t_end < t.t_start || t.t_end > $realtime * (1.0 + 1.0e-9) + t.resolution || t.t_end * 100 < $realtime)
      `uvm_fatal("DV_PACKET", $sformatf("%s: inconsistent packet time: start=%0.6fus end=%0.6fus simulation=%0.6fus, simulation/end=%0.3f. If the ratio is 1000 or 0.001, vip_unit_ps in the adapter is wrong",
                 get_name(), t.t_start / 1us, t.t_end / 1us, $realtime / 1us, (t.t_end > 0) ? $realtime / t.t_end : 0.0))

    t.seen_by++;
    if (!is_mine(t)) begin
      n_not_mine++;
      return;
    end
    t.owned_by++;
    if (m_was_closed && t.t_start <= m_closed_at) return;   // packet that was in flight when the interface closed
    if (m_closed) begin
      n_unexpected++;
      failed(requirements(), {"packet while the interface is closed: ", t.convert2string()});
      return;
    end

    n_packets++;
    watchdog.packet_seen();

    // 1) content
    if (m_next >= m_req.size()) begin                       // only possible with cyclic == 0
      n_unexpected++;
      failed(requirements(), {"more packets than listed: ", t.convert2string()});
    end else begin
      i = m_next;
      d = diff(t, i);
      if (d == "") d = extra_check(t, i);
      else         m_next = matching(t, i);                 // a packet was lost: continue from there, so one loss gives one error
      if (d != "") n_content_errors++;
      m_seen[m_next] = 1'b1;
      result(m_req[i], d == "", $sformatf("packet %0d content %s%s", i, (d == "") ? "ok" : d,
             (m_next != i) ? $sformatf(" (this is packet %0d of the list)", m_next) : ""));
      m_next++;
      if (cyclic && m_next >= m_req.size()) m_next = 0;
    end

    // 2) period; for the first packet, time since the start
    if (m_has_previous) begin
      if (m_period_max > 0) begin
        elapsed = t.t_start - m_previous_start;
        if (n_period == 0 || elapsed < m_meas_period_min) m_meas_period_min = elapsed;
        if (n_period == 0 || elapsed > m_meas_period_max) m_meas_period_max = elapsed;
        n_period++;
        if (!in_range(elapsed, m_period_min, m_period_max)) n_period_errors++;
        result(m_period_req, in_range(elapsed, m_period_min, m_period_max), range("period", elapsed, m_period_min, m_period_max));
      end
    end else if (m_started && m_first_max > 0) begin
      elapsed = (t.t_start > m_t0) ? t.t_start - m_t0 : 0;
      n_first++;
      result(m_first_req, in_range(elapsed, 0, m_first_max), range("first packet", elapsed, 0, m_first_max));
    end

    // 3) duration of the packet itself
    if (m_duration_max > 0) begin
      elapsed = t.t_end - t.t_start;
      if (n_duration == 0 || elapsed < m_meas_duration_min) m_meas_duration_min = elapsed;
      if (n_duration == 0 || elapsed > m_meas_duration_max) m_meas_duration_max = elapsed;
      n_duration++;
      if (!in_range(elapsed, m_duration_min, m_duration_max)) n_duration_errors++;
      result(m_duration_req, in_range(elapsed, m_duration_min, m_duration_max), range("duration", elapsed, m_duration_min, m_duration_max));
    end

    m_previous_start = t.t_start;
    m_has_previous   = 1'b1;
  endfunction

  // All requirements of this subscriber, for an error that belongs to none of them alone
  local function string requirements();
    string ids[$];
    string s;
    ids = m_req;
    ids.push_back(m_period_req);
    ids.push_back(m_first_req);
    ids.push_back(m_duration_req);
    s = "";
    foreach (ids[i]) begin
      bit known;
      known = (ids[i] == "");
      for (int k = 0; k < i; k++) if (ids[k] == ids[i]) known = 1'b1;
      if (!known) s = {s, (s == "") ? "" : " ", ids[i]};
    end
    return s;
  endfunction

  local function string diff(packet_txn t, int i);
    word_t m;
    if (t.err) return "VIP reported a bad packet";
    if (t.data.size() != m_data[i].size())
      return $sformatf("size expected=%0d actual=%0d [%s]", m_data[i].size(), t.data.size(), t.content());
    foreach (t.data[k]) begin
      m = (m_mask[i].size() == 0) ? '1 : m_mask[i][k];
      if ((t.data[k] & m) !== (m_data[i][k] & m))
        return $sformatf("item %0d expected=0x%0h actual=0x%0h mask=0x%0h", k, m_data[i][k] & m, t.data[k] & m, m);
    end
    return "";
  endfunction

  // The expected packet (i) did not match: is it another packet of the list? Returns i if it is not.
  local function int matching(packet_txn t, int i);
    int j;
    for (int k = 1; k < m_req.size(); k++) begin
      j = i + k;
      if (j >= m_req.size()) begin
        if (!cyclic) return i;
        j -= m_req.size();
      end
      if (diff(t, j) == "") return j;
    end
    return i;
  endfunction

  // A value exactly on the limit must not fail because of floating point
  local function bit in_range(realtime x, realtime min, realtime max);
    return (x >= min * (1.0 - 1.0e-9)) && (x <= max * (1.0 + 1.0e-9));
  endfunction

  local function string range(string what, realtime x, realtime min, realtime max);
    return $sformatf("%s expected=%0.3f..%0.3fus actual=%0.3fus", what, min / 1us, max / 1us, x / 1us);
  endfunction

  local function void result(string req_id, bit ok, string text);
    dv_counter::add(req_id, ok, get_name());
    if (ok) `uvm_info("DV_PACKET", $sformatf("[%s] PASS %s: %s", req_id, get_name(), text), UVM_HIGH)
    else    `uvm_error("DV_PACKET", $sformatf("[%s] FAIL %s: %s", req_id, get_name(), text))
  endfunction

  // An error that is not the result of a comparison counts as a failed check, too: the numbers at the end of the log must not hide it
  local function void failed(string req_ids, string text);
    dv_counter::add_all(req_ids, 1'b0, get_name());
    `uvm_error("DV_PACKET", $sformatf("[%s] FAIL %s: %s", req_ids, get_name(), text))
  endfunction

  virtual function void check_phase(uvm_phase phase);
    super.check_phase(phase);
    if (!cyclic && m_started && m_next < m_req.size())
      failed(m_req[m_next], $sformatf("end of test, but %0d constant packet(s) never came", m_req.size() - m_next));
  endfunction

  virtual function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    `uvm_info("DV_PACKET", $sformatf("SUBSCRIBER %s packets=%0d content_errors=%0d period_errors=%0d duration_errors=%0d missing=%0d unexpected=%0d not_mine=%0d",
              get_name(), n_packets, n_content_errors, n_period_errors, n_duration_errors, watchdog.n_missing, n_unexpected, n_not_mine), UVM_NONE)
    if (n_period > 0)   `uvm_info("DV_PACKET", {"SUBSCRIBER ", get_name(), " ", measured("period", m_meas_period_min, m_meas_period_max, m_period_min, m_period_max)}, UVM_NONE)
    if (n_duration > 0) `uvm_info("DV_PACKET", {"SUBSCRIBER ", get_name(), " ", measured("duration", m_meas_duration_min, m_meas_duration_max, m_duration_min, m_duration_max)}, UVM_NONE)
    // Configured measurements that never happened in this test. Normal in a test of something else; if this is the
    // approved checker of the test, the run scripts do not let the test pass.
    if (m_period_max > 0 && n_period == 0)     dv_counter::not_measured(m_period_req, get_name(), "period");
    if (m_first_max > 0 && n_first == 0)       dv_counter::not_measured(m_first_req, get_name(), "first packet");
    if (m_duration_max > 0 && n_duration == 0) dv_counter::not_measured(m_duration_req, get_name(), "duration");
    foreach (m_seen[i]) if (!m_seen[i]) dv_counter::not_measured(m_req[i], get_name(), $sformatf("packet %0d content", i));
  endfunction

  local function string measured(string what, realtime a, realtime b, realtime min, realtime max);
    return $sformatf("%s measured=%0.3f..%0.3fus limit=%0.3f..%0.3fus", what, a / 1us, b / 1us, min / 1us, max / 1us);
  endfunction
endclass
