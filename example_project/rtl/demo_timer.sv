// MADE-UP design, only for trying the flow. Not taken from a real project.
module demo_timer (
  input  logic        clk,
  input  logic        rst_n,
  input  logic        sel,
  input  logic        wr,
  input  logic [31:0] addr,
  input  logic [31:0] wdata,
  output logic        ready,
  output logic [31:0] rdata,
  output logic        err,
  output logic        irq
);
  logic        en_q, ie_q, done_q;
  logic [15:0] period_q, count_q;
  logic        addr_ok;

  assign addr_ok = (addr inside {32'h0, 32'h4, 32'h8, 32'hC});

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      en_q     <= 1'b0;
      ie_q     <= 1'b0;
      done_q   <= 1'b0;
      period_q <= 16'h0;
      count_q  <= 16'h0;
      ready    <= 1'b0;
      rdata    <= 32'h0;
      err      <= 1'b0;
      irq      <= 1'b0;
    end else begin
      ready <= sel & ~ready;
      err   <= sel & ~ready & ~addr_ok;
      if (sel && !ready && !wr) begin
        case (addr)
          32'h0:   rdata <= {30'h0, ie_q, en_q};
          32'h4:   rdata <= {16'h0, period_q};
          32'h8:   rdata <= {31'h0, done_q};
          32'hC:   rdata <= {16'h0, count_q};
          default: rdata <= 32'h0;
        endcase
      end
      if (en_q) begin
        if (count_q == period_q - 16'h1) begin
          done_q <= 1'b1;
          en_q   <= 1'b0;
        end else begin
          count_q <= count_q + 16'h1;
        end
      end
      if (sel && !ready && wr) begin
        case (addr)
          32'h0: begin
            {ie_q, en_q} <= wdata[1:0];
            count_q      <= 16'h0;
          end
          32'h4:   period_q <= wdata[15:0];
          32'h8:   if (wdata[0]) done_q <= 1'b0;
          default: ;
        endcase
      end
      irq <= done_q & ie_q;
    end
  end
endmodule
