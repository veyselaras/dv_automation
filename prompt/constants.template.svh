// TEMPLATE. The /reg-map command drafts the full file from the register document: code_drafts/constants.svh.
// Check it, save it as prompt/constants.svh and lock it. It is compiled (+incdir: prompt), and it is also the only
// source of register names for generated tests.
localparam addr_t ADDR_EXAMPLE_CTRL    = 32'h0;   // RW, reset=0x0
localparam data_t BIT_EXAMPLE_CTRL_EN  = 32'h1;   // [0]
localparam int    IRQ_EXAMPLE          = 0;       // interrupt index for check_irq
