/*
 * Copyright (c) 2026 zijiechow
 * SPDX-License-Identifier: Apache-2.0
 *
 * Two 32-bit adders sharing one majority-gate carry tree:
 *   SLF   - Simplified Ladner-Fischer majority-logic adder (Efstathiou et al., 2025),
 *           160 majority gates + 32 inverters (slf_adder.v, maj3.v)
 *   SLF-R - same odd-carry tree, then AND/OR/XOR even carries and sums (slfr_sum.v)
 *
 * Interface (byte-parallel load):
 *   ui_in[7:0]   data byte
 *   uio_in[2:0]  address: write 0-3 = A byte 0-3, 4-7 = B byte 0-3
 *                         read  0-3 = S byte 0-3, 4 = {6'b0, sel, cout}, 5-7 = 0
 *   uio_in[3]    we   - write ui_in to the addressed operand byte at the rising clock edge
 *   uio_in[4]    cap  - capture {cout, S} of the selected design at the rising clock edge
 *   uio_in[5]    sel  - design select at capture: 0 = SLF, 1 = SLF-R
 *   uio_in[7:6]  unused
 *   uo_out[7:0]  read data (combinational from the result register and the address)
 *   uio_*        all inputs (uio_oe = 0)
 *
 * we and cap in the same cycle: the capture uses the operands from before the write.
 */

`default_nettype none

module tt_um_zijiechow_slf32 (
    input  wire [7:0] ui_in,    // Dedicated inputs
    output wire [7:0] uo_out,   // Dedicated outputs
    input  wire [7:0] uio_in,   // IOs: Input path
    output wire [7:0] uio_out,  // IOs: Output path
    output wire [7:0] uio_oe,   // IOs: Enable path (active high: 0=input, 1=output)
    input  wire       ena,      // always 1 when the design is powered, so you can ignore it
    input  wire       clk,      // clock
    input  wire       rst_n     // reset_n - low to reset
);

  wire [2:0] addr = uio_in[2:0];
  wire       we   = uio_in[3];
  wire       cap  = uio_in[4];
  wire       sel  = uio_in[5];

  // Operand and result registers
  reg [31:0] a_q;
  reg [31:0] b_q;
  reg [31:0] s_q;
  reg        cout_q;
  reg        sel_q;

  // Adders
  wire [31:0] s_slf;
  wire [31:0] s_slfr;
  wire        cout_slf;
  wire        cout_slfr;
  wire [16:0] ctree;

  slf_adder u_slf (
      .a    (a_q),
      .b    (b_q),
      .s    (s_slf),
      .cout (cout_slf),
      .ctree(ctree)
  );

  slfr_sum u_slfr (
      .a    (a_q),
      .b    (b_q),
      .ctree(ctree),
      .s    (s_slfr),
      .cout (cout_slfr)
  );

  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      a_q    <= 32'd0;
      b_q    <= 32'd0;
      s_q    <= 32'd0;
      cout_q <= 1'b0;
      sel_q  <= 1'b0;
    end else begin
      if (we) begin
        case (addr)
          3'd0: a_q[7:0]   <= ui_in;
          3'd1: a_q[15:8]  <= ui_in;
          3'd2: a_q[23:16] <= ui_in;
          3'd3: a_q[31:24] <= ui_in;
          3'd4: b_q[7:0]   <= ui_in;
          3'd5: b_q[15:8]  <= ui_in;
          3'd6: b_q[23:16] <= ui_in;
          default: b_q[31:24] <= ui_in;
        endcase
      end
      if (cap) begin
        s_q    <= sel ? s_slfr : s_slf;
        cout_q <= sel ? cout_slfr : cout_slf;
        sel_q  <= sel;
      end
    end
  end

  // Read mux
  reg [7:0] rd;
  always @(*) begin
    case (addr)
      3'd0:    rd = s_q[7:0];
      3'd1:    rd = s_q[15:8];
      3'd2:    rd = s_q[23:16];
      3'd3:    rd = s_q[31:24];
      3'd4:    rd = {6'b0, sel_q, cout_q};
      default: rd = 8'h00;
    endcase
  end

  assign uo_out  = rd;
  assign uio_out = 8'h00;
  assign uio_oe  = 8'h00;

  // List all unused inputs to prevent warnings
  wire _unused = &{ena, uio_in[7:6], 1'b0};

endmodule
