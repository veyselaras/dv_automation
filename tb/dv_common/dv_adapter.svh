// Adapters from VIP transactions to the common types. The project only writes convert().
//   bus_txn_adapter #(T) : register-type access -> bus_txn
//   packet_adapter  #(T) : interface that sends packets -> packet_txn (content, start time, end time)
// T: transaction type of the VIP analysis port. If the port broadcasts a base type, T is that base type:
// use $cast in convert() and `uvm_fatal if the cast fails. Never skip a transaction silently.
virtual class dv_adapter #(type T = uvm_sequence_item, type U = uvm_sequence_item) extends uvm_subscriber #(T);
  uvm_analysis_port #(U) ap;
  int unsigned n_received;
  int unsigned n_skipped;

  function new(string name, uvm_component parent);
    super.new(name, parent);
    ap = new("ap", this);
  endfunction

  // Return null to skip a transaction this adapter is not meant for. Skipped transactions are counted.
  pure virtual function U convert(T t);

  virtual function void after_send(U u);
  endfunction

  virtual function void write(T t);
    U u;
    n_received++;
    u = convert(t);
    if (u == null) begin
      n_skipped++;
      return;
    end
    `uvm_info("DV_ADAPTER", u.convert2string(), UVM_HIGH)
    ap.write(u);
    after_send(u);
  endfunction

  virtual function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    `uvm_info("DV_ADAPTER", $sformatf("ADAPTER %s received=%0d skipped=%0d", get_name(), n_received, n_skipped), UVM_NONE)
  endfunction
endclass

virtual class bus_txn_adapter #(type T = uvm_sequence_item) extends dv_adapter #(T, bus_txn);
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
endclass

// In convert(): fill p.data, then call p.set_times(<VIP start function>, <VIP end function>, vip_unit_ps)
virtual class packet_adapter #(type T = uvm_sequence_item) extends dv_adapter #(T, packet_txn);
  // Time unit of the VIP in ps (1ns: 1000, 1ps: 1). If it is wrong, the first packet gives a UVM_FATAL with the ratio.
  real vip_unit_ps = 1000;

  // Packets on the line that no subscriber checks (is_mine() returned 0 in all of them)
  bit          unowned_is_error = 1'b0;  // 1: UVM_ERROR, 0: one UVM_WARNING at the end of the test
  int unsigned n_unowned;
  local string m_first_unowned;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual function void after_send(packet_txn u);
    if (u.seen_by == 0 || u.owned_by != 0) return;
    if (n_unowned == 0) m_first_unowned = u.convert2string();
    n_unowned++;
  endfunction

  virtual function void check_phase(uvm_phase phase);
    string s;
    super.check_phase(phase);
    if (n_unowned == 0) return;
    s = $sformatf("%s: no subscriber checked %0d packet(s), the first one: %s", get_name(), n_unowned, m_first_unowned);
    if (unowned_is_error) `uvm_error("DV_PACKET", s)
    else                  `uvm_warning("DV_PACKET", s)
  endfunction
endclass
