// MADE-UP design: sends the constant packet A5 01 3C E2 every PERIOD cycles (4 cycles per byte).
module demo_status_tx #(
  parameter int PERIOD = 200
) (
  input  logic       clk,
  input  logic       rst_n,
  output logic       st_valid,
  output logic [7:0] st_data,
  output logic       st_last
);
  logic [15:0] count_q;
  logic [3:0]  beat;

  assign beat = count_q[5:2];

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      count_q  <= 16'h0;
      st_valid <= 1'b0;
      st_data  <= 8'h0;
      st_last  <= 1'b0;
    end else begin
      count_q  <= (count_q == 16'(PERIOD - 1)) ? 16'h0 : count_q + 16'h1;
      st_valid <= (count_q < 16'd16) && (count_q[1:0] == 2'd0);
      st_last  <= (count_q == 16'd12);
      case (beat)
        4'd0:    st_data <= 8'hA5;
        4'd1:    st_data <= 8'h01;
        4'd2:    st_data <= 8'h3C;
        default: st_data <= 8'hE2;
      endcase
    end
  end
endmodule
