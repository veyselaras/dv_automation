---
description: "Extracts address and bit constants from the register document. Usage: /reg-map doc/registers.csv"
agent: drafter
---
Create the file `code_drafts/constants.svh` from the register table in `$1`. Tests take addresses and bits only from this file.

Format:
```systemverilog
// Source: <file>, <version or date of the document, if it is in the file>
localparam addr_t ADDR_CONTROL   = 32'h0;   // RW, reset=0x0
localparam data_t BIT_CONTROL_EN = 32'h1;   // [0]
```

Rules:
- Take the address, bit range, access type and reset value from the table as they are. Do not look at the RTL.
- If the address is base + offset show both in the comment: `// 0x4000 + 0x08`
- Calculate the mask of a field from its bit range: [7:4] -> 32'h0000_00F0.
- If a cell of the table is empty or not readable write the line as a comment: `// NOT FOUND: <register> <field> <what is missing>`
- Names are in capital letters, ASCII, with the same words as in the table.
- If the table is long read it piece by piece and complete the file piece by piece.

When you are done count and report: number of registers in the table, number of ADDR_ lines in the file, registers that use the same address, bit fields that overlap. If the two numbers differ list what is missing.

Answer in Turkish.
