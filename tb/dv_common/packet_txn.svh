// Protocol-independent packet: content and time. For interfaces that send constant or periodic packets.
// (Register-type accesses use bus_txn.)
class packet_txn extends uvm_sequence_item;
  word_t   data[$];      // in the order seen on the line; one item is one byte or word, unused upper bits are 0
  realtime t_start;      // start of the packet, from the start function of the VIP
  realtime t_end;        // end of the packet, from the end function of the VIP
  realtime resolution;   // time unit of the VIP: measured times can be off by this much
  bit      err;          // 1 if the VIP reported the packet as bad (parity, CRC, framing...)

  int unsigned seen_by;  // number of subscribers that received it
  int unsigned owned_by; // number of subscribers that check it: is_mine() == 1

  `uvm_object_utils(packet_txn)

  function new(string name = "packet_txn");
    super.new(name);
  endfunction

  // A number that comes from the VIP has no unit: 5000 means 5ns from a VIP compiled with 1ps and 5us from one
  // compiled with 1ns. vip_unit_ps is the time unit of the VIP in ps (1ns: 1000, 1ps: 1).
  function void set_times(realtime start_raw, realtime end_raw, real vip_unit_ps);
    if (start_raw < 0 || end_raw < 0 || start_raw > 1.0e18 || end_raw > 1.0e18)
      `uvm_fatal("PACKET_TXN", "the VIP did not set the start or end time of the packet (-1). Use another time function")
    resolution = vip_unit_ps * 1ps;
    t_start    = start_raw * resolution;
    t_end      = end_raw * resolution;
  endfunction

  virtual function void do_copy(uvm_object rhs);
    packet_txn r;
    super.do_copy(rhs);
    if (!$cast(r, rhs)) `uvm_fatal("PACKET_TXN", "do_copy: type mismatch")
    data       = r.data;
    t_start    = r.t_start;
    t_end      = r.t_end;
    resolution = r.resolution;
    err        = r.err;
  endfunction

  virtual function string convert2string();
    return $sformatf("%0d items [%s] start=%0.3fus end=%0.3fus err=%0b", data.size(), content(), t_start / 1us, t_end / 1us, err);
  endfunction

  function string content();
    string s;
    s = "";
    foreach (data[i]) begin
      if (i == 16) begin
        s = {s, " ..."};
        break;
      end
      s = {s, (i == 0) ? "" : " ", $sformatf("%0h", data[i])};
    end
    return s;
  endfunction
endclass
