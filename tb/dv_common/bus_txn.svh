// Protocol-independent bus access. Scoreboards and subscribers only see this type, not the VIP type.
class bus_txn extends uvm_sequence_item;
  bus_dir_e  dir;
  addr_t     addr;
  data_t     data;
  bus_resp_e resp;
  string     req_id;   // set only in an expected access: the requirement behind the expectation

  `uvm_object_utils(bus_txn)

  function new(string name = "bus_txn");
    super.new(name);
  endfunction

  virtual function void do_copy(uvm_object rhs);
    bus_txn r;
    super.do_copy(rhs);
    if (!$cast(r, rhs)) `uvm_fatal("BUS_TXN", "do_copy: type mismatch")
    dir    = r.dir;
    addr   = r.addr;
    data   = r.data;
    resp   = r.resp;
    req_id = r.req_id;
  endfunction

  virtual function string convert2string();
    return $sformatf("dir=%s addr=0x%0h data=0x%0h resp=%s", dir.name(), addr, data, resp.name());
  endfunction

  // Fields of the actual access that differ from this one; empty if none. X and Z are differences too (!==).
  virtual function string diff(bus_txn act);
    string s;
    s = "";
    if (act.dir  !== dir)  s = {s, $sformatf(" dir(expected=%b actual=%b)", dir, act.dir)};
    if (act.addr !== addr) s = {s, $sformatf(" addr(expected=0x%0h actual=0x%0h)", addr, act.addr)};
    if (act.resp !== resp) s = {s, $sformatf(" resp(expected=%b actual=%b)", resp, act.resp)};
    if (act.data !== data) s = {s, $sformatf(" data(expected=0x%0h actual=0x%0h)", data, act.data)};
    return s;
  endfunction
endclass
