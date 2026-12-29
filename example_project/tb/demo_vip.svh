// Small bus model that stands in for the VIP. Its transaction type differs from bus_txn on purpose, to exercise the adapter.
class demo_vip_txn extends uvm_sequence_item;
  bit          is_write;
  logic [31:0] address;
  logic [31:0] payload;
  logic        error;
  `uvm_object_utils(demo_vip_txn)
  function new(string name = "demo_vip_txn");
    super.new(name);
  endfunction
endclass

class demo_vip_driver extends uvm_driver #(demo_vip_txn);
  `uvm_component_utils(demo_vip_driver)
  virtual demo_if vif;
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  virtual task run_phase(uvm_phase phase);
    vif.sel <= 1'b0;
    forever begin
      seq_item_port.get_next_item(req);
      @(posedge vif.clk);
      vif.sel   <= 1'b1;
      vif.wr    <= req.is_write;
      vif.addr  <= req.address;
      vif.wdata <= req.payload;
      do @(posedge vif.clk); while (vif.ready !== 1'b1);
      if (!req.is_write) req.payload = vif.rdata;
      req.error = vif.err;
      vif.sel <= 1'b0;
      seq_item_port.item_done();
    end
  endtask
endclass

class demo_vip_monitor extends uvm_monitor;
  `uvm_component_utils(demo_vip_monitor)
  virtual demo_if vif;
  uvm_analysis_port #(demo_vip_txn) ap;
  function new(string name, uvm_component parent);
    super.new(name, parent);
    ap = new("ap", this);
  endfunction
  virtual task run_phase(uvm_phase phase);
    demo_vip_txn t;
    forever begin
      @(posedge vif.clk);
      if (vif.rst_n === 1'b1 && vif.sel === 1'b1 && vif.ready === 1'b1) begin
        t = demo_vip_txn::type_id::create("t");
        t.is_write = vif.wr;
        t.address  = vif.addr;
        t.payload  = vif.wr ? vif.wdata : vif.rdata;
        t.error    = vif.err;
        ap.write(t);
      end
    end
  endtask
endclass

class demo_vip_seq extends uvm_sequence #(demo_vip_txn);
  `uvm_object_utils(demo_vip_seq)
  bit          is_write;
  logic [31:0] address;
  logic [31:0] payload;
  logic        error;
  function new(string name = "demo_vip_seq");
    super.new(name);
  endfunction
  virtual task body();
    req = demo_vip_txn::type_id::create("req");
    start_item(req);
    req.is_write = is_write;
    req.address  = address;
    req.payload  = payload;
    finish_item(req);
    payload = req.payload;
    error   = req.error;
  endtask
endclass

// Monitor that stands in for the VIP of a packet interface. Like a real VIP, it gives the start and end of a packet
// through functions, in the time unit of its own package.
class demo_packet_vip_txn extends uvm_sequence_item;
  byte unsigned payload[$];
  local time    m_start;
  local time    m_end;
  `uvm_object_utils(demo_packet_vip_txn)
  function new(string name = "demo_packet_vip_txn");
    super.new(name);
  endfunction
  function void started();
    m_start = $time;
  endfunction
  function void ended();
    m_end = $time;
  endfunction
  function time get_start_time();
    return m_start;
  endfunction
  function time get_end_time();
    return m_end;
  endfunction
endclass

class demo_packet_monitor extends uvm_monitor;
  `uvm_component_utils(demo_packet_monitor)
  virtual demo_if vif;
  uvm_analysis_port #(demo_packet_vip_txn) ap;
  function new(string name, uvm_component parent);
    super.new(name, parent);
    ap = new("ap", this);
  endfunction
  virtual task run_phase(uvm_phase phase);
    demo_packet_vip_txn t;
    forever begin
      @(posedge vif.clk);
      if (vif.rst_n !== 1'b1) begin
        t = null;
      end else if (vif.st_valid === 1'b1) begin
        if (t == null) begin
          t = demo_packet_vip_txn::type_id::create("t");
          t.started();
        end
        t.payload.push_back(vif.st_data);
        if (vif.st_last === 1'b1) begin
          t.ended();
          ap.write(t);
          t = null;
        end
      end
    end
  endtask
endclass
