// Primitives of the example project. In a real project they start a VIP sequence.
class generated_base_test extends dv_test_api;
  `uvm_component_utils(generated_base_test)

  function new(string name = "generated_base_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  protected virtual task prim_ready();
    prim_reset(5);
  endtask

  protected virtual task prim_reset(int cycles);
    env.vif.rst_n <= 1'b0;
    env.timer_sb.on_reset();
    repeat (cycles) @(posedge env.vif.clk);
    env.vif.rst_n <= 1'b1;
    @(posedge env.vif.clk);
  endtask

  protected virtual task prim_wait(int cycles);
    repeat (cycles) @(posedge env.vif.clk);
  endtask

  protected virtual task prim_write(addr_t addr, data_t data, output bus_resp_e resp);
    demo_vip_seq s;
    s = demo_vip_seq::type_id::create("s");
    s.is_write = 1'b1;
    s.address  = addr;
    s.payload  = data;
    s.start(env.sqr);
    resp = s.error ? RESP_ERR : RESP_OK;
  endtask

  protected virtual task prim_read(addr_t addr, output data_t data, output bus_resp_e resp);
    demo_vip_seq s;
    s = demo_vip_seq::type_id::create("s");
    s.is_write = 1'b0;
    s.address  = addr;
    s.start(env.sqr);
    data = s.payload;
    resp = s.error ? RESP_ERR : RESP_OK;
  endtask

  protected virtual task prim_error(bus_err_e kind, addr_t addr, data_t data, output bus_resp_e resp);
    case (kind)
      ERR_ADDR: prim_write(addr, data, resp);
      default:  prim_missing($sformatf("prim_error(%s)", kind.name()));
    endcase
  endtask

  protected virtual task prim_irq(int idx, output logic level);
    level = env.vif.irq;
  endtask
endclass
