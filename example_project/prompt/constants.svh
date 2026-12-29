// MADE-UP register map. In a real project this file comes from the register document (/reg-map), not from the RTL.
localparam addr_t ADDR_CTRL   = 32'h0;   // [0] EN, [1] IRQ_EN
localparam addr_t ADDR_PERIOD = 32'h4;   // [15:0] number of clock cycles
localparam addr_t ADDR_STATUS = 32'h8;   // [0] DONE, write 1 to clear
localparam addr_t ADDR_COUNT  = 32'hC;   // [15:0] read only
localparam data_t BIT_EN      = 32'h1;
localparam data_t BIT_IRQ_EN  = 32'h2;
localparam data_t BIT_DONE    = 32'h1;
localparam int    IRQ_TIMER   = 0;
