// Test case : example_constant_packet
// Req       : REQ-DEMO-006
// Example from the made-up project. Delete it once the project has its own clean examples.
// status_sub does the measuring (content, period, first packet). The test sets up the condition and waits for
// enough packets.
class example_constant_packet extends generated_base_test;
  `uvm_component_utils(example_constant_packet)

  function new(string name = "example_constant_packet", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task scenario();
    data_t value;

    // 3 checks per packet: content, period, duration. 30 checks = 10 packets
    wait_checks("status_sub", 30, 5000);

    // Period and content must also hold while there is register traffic
    repeat (100) begin
      bus_write(ADDR_PERIOD, $urandom());
      bus_read(ADDR_PERIOD, value);
      wait_cycles($urandom_range(30, 1));
    end

    // Reset while packets flow: a cut-off packet does not count, the first packet is awaited again
    wait_cycles($urandom_range(300, 0));
    do_reset($urandom_range(40, 5));
    wait_checks("status_sub", 30, 5000);
  endtask
endclass
