// Detects packets that never arrive. Why it is needed: write() is only called when a packet arrives. If none
// arrives, no check in a subscriber runs and the test would pass silently.
//
// base_packet_subscriber has one inside. To add it to an existing subscriber:
//   build_phase : watchdog = packet_watchdog::type_id::create("watchdog", this);
//                 watchdog.configure_us("REQ-...", get_name(), first_max, period_max, duration_max);
//   write()     : watchdog.packet_seen();
//
// Times are plain numbers in microseconds: 200ns -> 0.2, 50ms -> 50000. Do not write "2.1us": a time value loses its
// unit when it is passed from one package to another, so it is off by 1000 if their time units differ.
//
// When it starts: in tests based on dv_test_api, automatically after each reset. A test that drives reset itself calls
// deactivate() when reset starts and activate() when it ends. If nobody does, the test ends with a UVM_ERROR.
// If an enable bit, not reset, opens the interface: set start_after_reset = 0, the test calls packets_on("<name>").
class packet_watchdog extends uvm_component;
  `uvm_component_utils(packet_watchdog)

  int unsigned n_missing;
  int unsigned max_messages      = 3;    // then silent, so the log does not fill up; the report has the total
  bit          start_after_reset = 1'b1; // 1: the interface starts by itself after reset
  bit          has_owner         = 1'b0; // 1: inside a base_packet_subscriber
  static packet_watchdog registry[string];

  local string   m_req;
  local string   m_source;
  local realtime m_first;            // max time from activate() to the first packet. 0: not checked
  local realtime m_period;           // max time from one packet to the next. 0: not checked
  local realtime m_duration;         // duration of a packet: packet_seen() is called when the packet ends
  local bit      m_ever_started;
  local bit      m_active;           // there is a reference time and a packet is awaited
  local bit      m_is_first;
  local realtime m_ref;              // time of activate() or of the last packet_seen()

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  // Give 0 for a time that is not checked
  function void configure_us(string req_id, string source, real first_max, real period_max, real duration_max);
    m_req      = req_id;
    m_source   = source;
    m_first    = first_max * 1us;
    m_period   = period_max * 1us;
    m_duration = duration_max * 1us;
    dv_counter::register_source(source);
    registry[source] = this;
  endfunction

  function void activate();
    m_ref          = $realtime;
    m_is_first     = 1'b1;
    m_active       = 1'b1;
    m_ever_started = 1'b1;
  endfunction

  function void deactivate();
    m_active = 1'b0;
  endfunction

  function void packet_seen();
    m_ref          = $realtime;
    m_is_first     = 1'b0;
    m_active       = 1'b1;
    m_ever_started = 1'b1;
  endfunction

  // Both are called by dv_test_api. A watchdog inside a base_packet_subscriber is controlled by its owner.
  static function void set_all(bit on);
    foreach (registry[k]) begin
      if (registry[k].has_owner) continue;
      if (!on)                                registry[k].deactivate();
      else if (registry[k].start_after_reset) registry[k].activate();
    end
  endfunction

  static function bit set_one(string name, bit on);    // 0 if there is no watchdog with this name
    if (!registry.exists(name)) return 1'b0;
    if (on) registry[name].activate();
    else    registry[name].deactivate();
    return 1'b1;
  endfunction

  // Limit that applies now. The period limit is used for the first packet if it has no limit of its own.
  local function realtime limit();
    return (m_is_first && m_first > 0) ? m_first : m_period;
  endfunction

  virtual task run_phase(uvm_phase phase);
    realtime shortest;
    string   since;
    shortest = (m_period > 0 && (m_first <= 0 || m_period < m_first)) ? m_period : m_first;
    if (shortest <= 0) return;       // no limit given, nothing to watch
    forever begin
      #(shortest / 8);
      if (m_active && limit() > 0) begin
        // Without a duration, wait one more limit: a packet cannot last longer than its own period.
        if ($realtime > m_ref + limit() + ((m_duration > 0) ? m_duration : limit())) begin
          n_missing++;
          dv_counter::add(m_req, 1'b0, m_source);
          since = "end of last packet";
          if (m_is_first) since = "start";
          if (n_missing <= max_messages)
            `uvm_error("DV_PACKET", $sformatf("[%s] FAIL %s: packet missing. %s %0.3fus, limit %0.3fus, now %0.3fus",
                       m_req, m_source, since, m_ref / 1us, limit() / 1us, $realtime / 1us))
          m_ref += limit();          // wait for the next one
        end
      end
    end
  endtask

  virtual function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    if (!has_owner)
      `uvm_info("DV_PACKET", $sformatf("SUBSCRIBER %s watchdog missing=%0d limits: first=%0.3fus period=%0.3fus duration=%0.3fus",
                m_source, n_missing, m_first / 1us, m_period / 1us, m_duration / 1us), UVM_NONE)
  endfunction

  virtual function void check_phase(uvm_phase phase);
    super.check_phase(phase);
    if (start_after_reset && !m_ever_started) begin
      dv_counter::add(m_req, 1'b0, m_source);
      `uvm_error("DV_PACKET", $sformatf("[%s] FAIL %s: no packet arrived and activate() was never called, so this interface was not checked. If the test drives reset itself, call activate() when reset ends", m_req, m_source))
    end
  endfunction
endclass
