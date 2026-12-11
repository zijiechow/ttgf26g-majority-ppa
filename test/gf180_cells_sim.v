/*
 * RTL-simulation-only models of the two GF180 standard cells that src/ instantiates.
 * Used only by the RTL branch of test/Makefile; the gate-level test uses the PDK models.
 *
 * The logic copies the GF180 PDK functional models (Apache-2.0, Copyright 2022
 * GlobalFoundries PDK Authors), from
 * github.com/fossi-foundation/globalfoundries-pdk-libs-gf180mcu_fd_sc_mcu7t5v0:
 *   cells/aoi222/gf180mcu_fd_sc_mcu7t5v0__aoi222_func.v
 *   cells/inv/gf180mcu_fd_sc_mcu7t5v0__inv_func.v
 * Power pins are left out, as in the PDK models without USE_POWER_PINS.
 */

`default_nettype none

// ZN = OR of the 8 rows (~x & ~y & ~z), x in {A1,A2}, y in {B1,B2}, z in {C1,C2}
//    = ~((A1 & A2) | (B1 & B2) | (C1 & C2))
module gf180mcu_fd_sc_mcu7t5v0__aoi222_1 (
    input  wire A1,
    input  wire A2,
    input  wire B1,
    input  wire B2,
    input  wire C1,
    input  wire C2,
    output wire ZN
);
  wire A1n = ~A1, A2n = ~A2, B1n = ~B1, B2n = ~B2, C1n = ~C1, C2n = ~C2;
  assign ZN = (A1n & B1n & C1n) | (A1n & B1n & C2n) | (A1n & B2n & C1n) | (A1n & B2n & C2n)
            | (A2n & B1n & C1n) | (A2n & B1n & C2n) | (A2n & B2n & C1n) | (A2n & B2n & C2n);
endmodule

module gf180mcu_fd_sc_mcu7t5v0__inv_1 (
    input  wire I,
    output wire ZN
);
  assign ZN = ~I;
endmodule
