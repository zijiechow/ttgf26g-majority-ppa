/*
 * Copyright (c) 2026 zijiechow
 * SPDX-License-Identifier: Apache-2.0
 *
 * 3-input majority gate from GF180 standard cells: AOI222 wired as a minority gate,
 * then an inverter. This is the 14-transistor conventional static-CMOS majority gate
 * (Abreu et al., IEEE JETCAS 13(1), 2023, Fig. 4(a)).
 *
 * Port c should carry the latest-arriving input: it drives the transistors next to
 * the output node in both the pull-down and the pull-up stacks of the AOI222.
 * keep_hierarchy keeps every gate as its own block through synthesis.
 */

`default_nettype none

(* keep_hierarchy *)
module maj3 (
    input  wire a,
    input  wire b,
    input  wire c,
    output wire y
);

  wire yn;  // minority: ~MAJ(a, b, c)

  gf180mcu_fd_sc_mcu7t5v0__aoi222_1 u_min (
      .A1(c), .A2(a),  // pair (c, a)
      .B1(c), .B2(b),  // pair (c, b)
      .C1(a), .C2(b),  // pair (a, b)
      .ZN(yn)
  );

  gf180mcu_fd_sc_mcu7t5v0__inv_1 u_inv (
      .I (yn),
      .ZN(y)
  );

endmodule
