// Test case : example_register_table
// Req       : REQ-DEMO-001 REQ-DEMO-008
// Example from the made-up project, for projects WITHOUT a register model: one test covers all plain registers.
// The rows come from the register document. With a register model, use the UVM built-in sequences instead
// (uvm_reg_hw_reset_seq, uvm_reg_bit_bash_seq).
class example_register_table extends generated_base_test;
  `uvm_component_utils(example_register_table)

  typedef struct {
    string req;
    addr_t addr;
    data_t reset;      // value after reset
    data_t rw;         // bits that read back as written
    data_t zero;       // bits that always read 0
    data_t avoid;      // bits that start something when written (enable, W1C): always written as 0 here
    data_t last;       // last value written
  } row_t;
  row_t rows[$];

  function new(string name = "example_register_table", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  function void add_row(string req, addr_t addr, data_t reset, data_t rw, data_t zero, data_t avoid);
    row_t r;
    r.req   = req;
    r.addr  = addr;
    r.reset = reset;
    r.rw    = rw;
    r.zero  = zero;
    r.avoid = avoid;
    r.last  = '0;
    rows.push_back(r);
  endfunction

  task write_row(int i, data_t value);
    rows[i].last = value & ~rows[i].avoid;
    bus_write(rows[i].addr, rows[i].last);
  endtask

  task read_row(int i);
    check_reg(rows[i].req, rows[i].addr, rows[i].last & rows[i].rw, rows[i].rw | rows[i].zero);
  endtask

  task check_reset_values();
    foreach (rows[i]) check_reg(rows[i].req, rows[i].addr, rows[i].reset, rows[i].rw | rows[i].zero);
  endtask

  virtual task scenario();
    //       requirement     address      reset  rw             zero           avoid
    add_row("REQ-DEMO-001", ADDR_PERIOD, 32'h0, 32'h0000_FFFF, 32'hFFFF_0000, 32'h0);
    add_row("REQ-DEMO-008", ADDR_CTRL,   32'h0, BIT_IRQ_EN,    32'h0,         BIT_EN);

    check_reset_values();

    // Each register: all ones, all zeros, then one bit at a time
    foreach (rows[i]) begin
      write_row(i, '1);
      read_row(i);
      write_row(i, '0);
      read_row(i);
      for (int b = 0; b < DV_DATA_W; b++) begin
        write_row(i, data_t'(1) << b);
        read_row(i);
      end
    end

    // Addresses do not alias: write random values to all, then read all
    repeat (5) begin
      foreach (rows[i]) write_row(i, data_t'({$urandom(), $urandom()}));
      foreach (rows[i]) read_row(i);
    end

    // Reset while the registers are not zero
    foreach (rows[i]) write_row(i, '1);
    do_reset($urandom_range(20, 3));
    check_reset_values();
  endtask
endclass
