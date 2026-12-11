/*
 * Copyright (c) 2026 zijiechow
 * SPDX-License-Identifier: Apache-2.0
 *
 * SLF-R ("reduced") sum unit. It reuses the odd carries of the SLF majority-gate
 * carry tree (slf_adder.ctree) and replaces the SLF majority-gate sum unit with
 * AND/OR/XOR equations that synthesis maps to library cells:
 *
 *   p_i     = a_i ^ b_i                   propagate (XOR; OR-propagate is wrong for the sum)
 *   g_i     = a_i & b_i                   generate
 *   c_i     = g_i | (p_i & c_(i-1))       even carries, i = 2, 4, ..., 30
 *   s_0     = p_0
 *   s_i     = p_i ^ c_(i-1)               i = 1 .. 31
 *   cout    = c_31
 *
 * Carry c_i is the carry out of bit i. ctree[0] = c_0, ctree[k] = c_(2k-1).
 */

`default_nettype none

module slfr_sum (
    input  wire [31:0] a,
    input  wire [31:0] b,
    input  wire [16:0] ctree,
    output wire [31:0] s,
    output wire        cout
);

  wire [31:0] p = a ^ b;
  wire [31:0] c;

  // Carries from the shared majority-gate tree
  assign c[0] = ctree[0];

  genvar k;
  generate
    for (k = 1; k <= 16; k = k + 1) begin : g_odd
      assign c[2*k-1] = ctree[k];
    end
    // Remaining even carries
    for (k = 1; k <= 15; k = k + 1) begin : g_even
      assign c[2*k] = (a[2*k] & b[2*k]) | (p[2*k] & c[2*k-1]);
    end
  endgenerate

  assign s    = p ^ {c[30:0], 1'b0};
  assign cout = c[31];

endmodule
