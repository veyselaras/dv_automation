// TEMPLATE. Save a copy as generated_base_test.svh, fill it in on top of the VIP, review it and lock it.
// The /write-wrapper command drafts it from existing tests. Generated tests cannot modify this file.
class generated_base_test extends dv_test_api;
  `uvm_component_utils(generated_base_test)

  function new(string name = "generated_base_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  // Wait until clock and reset are ready and the VIP is configured.
  protected virtual task prim_ready();
    // TODO: for example, wait for the end of the first reset
  endtask

  protected virtual task prim_reset(int cycles);
    // TODO
  endtask

  protected virtual task prim_wait(int cycles);
    // TODO: repeat (cycles) @(posedge ...clk);
  endtask

  protected virtual task prim_write(addr_t addr, data_t data, output bus_resp_e resp);
    // TODO: VIP write sequence. resp is converted from the response of the VIP, never a constant RESP_OK.
  endtask

  protected virtual task prim_read(addr_t addr, output data_t data, output bus_resp_e resp);
    // TODO: VIP read sequence. data is the value seen on the bus.
  endtask

  // Leave out the primitives that are not used (prim_error, prim_irq, prim_set, prim_get):
  // the version in the parent class gives a UVM_FATAL if it is called.
endclass
