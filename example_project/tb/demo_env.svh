// EXAMPLE adapter: only convert() is written.
class demo_adapter extends bus_txn_adapter #(demo_vip_txn);
  `uvm_component_utils(demo_adapter)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  virtual function bus_txn convert(demo_vip_txn t);
    bus_txn b;
    b = bus_txn::type_id::create("b");
    b.dir  = t.is_write ? BUS_WRITE : BUS_READ;
    b.addr = t.address;
    b.data = t.payload;
    b.resp = t.error ? RESP_ERR : RESP_OK;
    return b;
  endfunction
endclass

// EXAMPLE packet adapter: content and time from the functions of the VIP.
class demo_packet_adapter extends packet_adapter #(demo_packet_vip_txn);
  `uvm_component_utils(demo_packet_adapter)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  virtual function packet_txn convert(demo_packet_vip_txn t);
    packet_txn p;
    p = packet_txn::type_id::create("p");
    foreach (t.payload[i]) p.data.push_back(word_t'(t.payload[i]));
    p.set_times(t.get_start_time(), t.get_end_time(), vip_unit_ps);
    return p;
  endfunction
endclass

// EXAMPLE constant-packet subscriber: only setup() is written, values from the requirements.
class demo_status_subscriber extends base_packet_subscriber;
  `uvm_component_utils(demo_status_subscriber)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  virtual function void setup();
    word_t constant_packet[$];
    constant_packet = {32'hA5, 32'h01, 32'h3C, 32'hE2};
    add_packet("REQ-DEMO-006", constant_packet);
    period_us("REQ-DEMO-006", 1.9, 2.1);
    first_packet_us("REQ-DEMO-006", 2.1);
    duration_us("REQ-DEMO-007", 0.0, 0.2);
  endfunction
endclass

// EXAMPLE scoreboard: only predict() and the state of the model are written.
// Time-dependent registers (STATUS, COUNT) are not predicted here; checks in the test and SVA cover them.
class demo_scoreboard extends base_scoreboard;
  `uvm_component_utils(demo_scoreboard)
  data_t period_m;
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  virtual function void model_reset();
    period_m = '0;                                                                  // REQ-DEMO-001
  endfunction
  virtual function void predict(bus_txn t);
    if (!(t.addr inside {ADDR_CTRL, ADDR_PERIOD, ADDR_STATUS, ADDR_COUNT})) begin
      expect_access("REQ-DEMO-004", t, t.data, RESP_ERR);                           // undefined address: error response
      return;
    end
    if (t.addr == ADDR_PERIOD) begin
      if (t.dir == BUS_WRITE) period_m = t.data & 32'h0000_FFFF;
      else                    expect_access("REQ-DEMO-001", t, period_m);
    end
  endfunction
endclass

class demo_env extends uvm_env;
  `uvm_component_utils(demo_env)
  uvm_sequencer #(demo_vip_txn) sqr;
  demo_vip_driver               drv;
  demo_vip_monitor              mon;
  demo_adapter                  adapter;
  demo_scoreboard               timer_sb;
  demo_packet_monitor           packet_mon;
  demo_packet_adapter           packet_adp;
  demo_status_subscriber        status_sub;
  virtual demo_if               vif;
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(virtual demo_if)::get(this, "", "vif", vif)) `uvm_fatal("DEMO_ENV", "vif is not set")
    sqr        = new("sqr", this);
    drv        = demo_vip_driver::type_id::create("drv", this);
    mon        = demo_vip_monitor::type_id::create("mon", this);
    adapter    = demo_adapter::type_id::create("adapter", this);
    timer_sb   = demo_scoreboard::type_id::create("timer_sb", this);
    packet_mon = demo_packet_monitor::type_id::create("packet_mon", this);
    packet_adp = demo_packet_adapter::type_id::create("packet_adp", this);
    status_sub = demo_status_subscriber::type_id::create("status_sub", this);
  endfunction
  virtual function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    drv.vif = vif;
    mon.vif = vif;
    drv.seq_item_port.connect(sqr.seq_item_export);
    mon.ap.connect(adapter.analysis_export);
    adapter.ap.connect(timer_sb.bus_imp);
    timer_sb.model_reset();
    packet_mon.vif = vif;
    packet_mon.ap.connect(packet_adp.analysis_export);
    packet_adp.ap.connect(status_sub.analysis_export);
  endfunction
endclass

// Base test of the project (a real project already has one).
class demo_base_test extends uvm_test;
  `uvm_component_utils(demo_base_test)
  demo_env env;
  function new(string name = "demo_base_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    env = demo_env::type_id::create("env", this);
  endfunction
endclass
