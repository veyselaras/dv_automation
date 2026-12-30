<!--
Format of a technique: a way of doing things that comes back in the testbenches and tests of a team.
File: code_drafts/techniques/<name>.md. The command /learn writes it, tools/technique.sh approve stores it.

- name      small letters, digits and "-", the same as the file name. What it is, not for which interface: packet-end-flag, not uart-thing
- use when  the situation in which it is needed, in the words of a test case or a requirement, NOT the solution. The AI sees only this line and
            the words when it decides whether to open the technique
- words     other words for the same situation, with commas: interfaces, abbreviations, names
- Sections  "## How it works" and "## Traps" always, "## Code: <place>" for each part. Places: interface, subscriber, monitor, scoreboard, sequence, env,
            base test, tasks.svh, test
- Code      as short as possible, from files you have read, with "// source: file:line" above it. What is different for every interface stands in <...>.
            What was not in a file, but is needed, has "// NEW:" and the reason
- test      only calls of tasks. Everything that looks at a signal, waits for an edge or uses a handle goes into a task of the base test, with an upper
            limit for the wait. "tasks.svh" has the line for prompt/tasks.svh
- Language  English, ASCII. No values of one project: no addresses, no limits, no Req IDs
Example: everything below this comment.
-->
name: packet-end-flag
use when: the test has to go on exactly when the last data of a packet has arrived, and the VIP reports single transfers, not whole packets
words: uart, spi, serial, last byte, last data, end of packet, frame complete, message received, wait for packet, done flag

## How it works
1. The subscriber gets one transfer at a time and collects them. It knows from the definition of the packet which one is the last: fixed length, length field or end byte.
2. With the last data it checks the packet, empties the collection and sets the flag `<if>_end` in the interface. The flag is for the testbench only, the DUT does not see it.
3. The test clears the flag, gives the stimulus that makes the DUT send the packet, and waits until the flag is 1. It goes on in the same clock cycle in which the last data came.

## Code: interface
```systemverilog
// source: tb/uart_if.sv:12
logic <if>_end = 1'b0;      // testbench only: set by the subscriber with the last data of a packet, cleared by the test
```

## Code: subscriber
```systemverilog
// source: tb/uart_subscriber.svh:40
virtual function void write(<transfer> t);
  packet.push_back(t.data);
  if (is_last_data()) begin          // from the definition of the packet
    check_packet();
    packet.delete();
    vif.<if>_end = 1'b1;
  end
endfunction

virtual task run_phase(uvm_phase phase);
  forever begin
    @(negedge vif.rst_n);
    packet.delete();                 // half a packet before a reset must not shift the packets after it
    vif.<if>_end = 1'b0;
  end
endtask
```

## Code: base test
```systemverilog
// source: tb/base_test.svh:88
function void clear_<if>_end();
  vif.<if>_end = 1'b0;
endfunction

task wait_<if>_end(int max_cycles);
  fork begin
    fork
      wait (vif.<if>_end === 1'b1);              // the level, not the edge: the packet can be over before the task is called
      repeat (max_cycles) @(posedge vif.clk);
    join_any
    disable fork;
  end join
  if (vif.<if>_end !== 1'b1) `uvm_error(get_full_name(), $sformatf("no end of a packet within %0d cycles", max_cycles))
endtask
```

## Code: tasks.svh
```systemverilog
function void clear_<if>_end();              // call right before the stimulus that makes the DUT send the packet
task wait_<if>_end(int max_cycles);          // waits for the last data of the packet, an error if it does not come. Does not check the content
```

## Code: test
```systemverilog
clear_<if>_end();
bus_write(<ADDR_SEND>, cmd);                 // the stimulus that makes the DUT send the packet
wait_<if>_end(20000);
check_reg("<Req ID>", <ADDR_STATUS>, <BIT_SENT>);      // what the requirement says about the moment after the packet
```

## Traps
- The flag is not cleared: it is still 1 from the packet before, the wait is over at once and the test measures too early.
- It is cleared after the stimulus: a short packet can be over by then, and its flag is lost.
- The packet never comes: without an upper limit the test hangs until its timeout. The task gives an error.
- A reset or a lost transfer in the middle of a packet: the collection has to be emptied, otherwise every later "last data" is wrong.
- The flag says that a packet has ended, not that it was right. The subscriber checks the content.
