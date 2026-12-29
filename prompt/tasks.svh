// tasks.svh: ALL tasks that a generated test may use. Not compiled, it is the list of signatures for the model.
// The bodies are in tb/dv_common/dv_test_api.svh. If the two differ, this file is wrong.
// PROJECT: delete the lines whose primitive is not implemented, so that the model does not call them.

// ---------------- STIMULUS (does not check) ----------------
task do_reset(int cycles = 10);                                   // applies reset and releases it
task wait_cycles(int n);                                          // waits n clock cycles
task bus_write(addr_t addr, data_t data);                         // one write
task bus_read(addr_t addr, output data_t data);                   // one read
task send_error(bus_err_e kind, addr_t addr, data_t data = '0);   // illegal access: ERR_ADDR, ERR_SIZE, ERR_PROTOCOL
task wait_irq(int idx, int max_cycles, output bit seen);          // waits for the interrupt, DOES NOT CHECK
task wait_checks(string source, int count, int max_cycles);       // waits until this checker made 'count' new checks, DOES NOT CHECK
function void packets_on(string name);                            // call right after the test itself opened a packet interface (wrote its enable)
function void packets_off(string name);                           // call after the test itself closed a packet interface: later packets are errors
task set_input(string name, data_t value);                        // drives an input that is not on the bus
task get_output(string name, output data_t value);                // reads an output that is not on the bus
function bus_resp_e last_resp();                                  // response of the last bus access: RESP_OK, RESP_ERR

// ---------------- CHECK (the first argument is always the Req ID) ----------------
function void check_eq(string req_id, string what, data_t act, data_t exp);               // act === exp
task check_reg(string req_id, addr_t addr, data_t exp, data_t mask = '1);                 // reads and compares
function void check_resp(string req_id, bus_resp_e exp);                                  // response of the last bus access
task check_irq(string req_id, int idx, int min_cycles, int max_cycles);                   // the interrupt must come in this range
task check_no_irq(string req_id, int idx, int cycles);                                    // no interrupt for this many cycles
task check_output(string req_id, string name, data_t exp, data_t mask = '1);              // output that is not on the bus

// Types: addr_t, data_t (widths in dv_common_pkg). Register addresses and bits: constants.svh
