interface demo_if (input logic clk);
  logic        rst_n;
  logic        sel;
  logic        wr;
  logic [31:0] addr;
  logic [31:0] wdata;
  logic        ready;
  logic [31:0] rdata;
  logic        err;
  logic        irq;
  logic        st_valid;
  logic [7:0]  st_data;
  logic        st_last;
endinterface
