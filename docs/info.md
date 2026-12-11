<!---

This file is used to generate your project datasheet. Please fill in the information below and delete any unused
sections.

You can also include images in this folder and reference them in the markdown. Each image must be less than
512 kb in size, and the combined size of all images must be less than 1 MB.
-->

## How it works

The chip holds two 32-bit adders that share one majority-gate carry tree. You load the operands A and B byte by byte, capture the sum of the adder you pick, and read it back byte by byte.

**SLF adder (majority logic throughout).** This is the Simplified Ladner-Fischer (SLF) parallel-prefix adder of Efstathiou et al. [1], built only from 3-input majority gates MAJ(a,b,c) = ab + ac + bc and inverters:

- **Carry tree (81 MAJ):** a pair stage and a Sklansky/Ladner-Fischer prefix over 16 bit pairs. It computes the carries c0, c1, c3, ..., c31.
- **Sum unit (79 MAJ + 32 inverters):** computes the even carries as c(2k) = MAJ(a, b, c(2k-1)), and each sum bit with two MAJ gates and an inverter.
- **Totals:** 160 MAJ gates, 32 inverters, majority-gate depth 8 (log2 n + 3).

**Majority gates as library cells.** The GF180MCU library has no majority cell, so each MAJ is a `gf180mcu_fd_sc_mcu7t5v0__aoi222_1` wired as a minority gate, followed by an `inv_1`. This is the 14-transistor static-CMOS majority gate used as the baseline in Abreu et al. [2]. Each gate is kept as its own block (`maj3`, `keep_hierarchy`), so synthesis does not merge the majority structure away. The latest-arriving input of each gate drives the transistors next to the output.

**SLF-R adder (reduced).** It reuses the SLF carry tree, then computes the rest with ordinary logic that synthesis maps freely:

- p(i) = a(i) XOR b(i)
- c(i) = a(i)b(i) + p(i)c(i-1) for the even bits i = 2 ... 30
- s(i) = p(i) XOR c(i-1)

**Interface.** Operands A and B sit in registers, both adders are combinational from them, and `cap` stores the selected result. Both designs give the same carry-out, c31 from the shared tree.

| Pin | Function |
|---|---|
| `ui_in[7:0]` | data byte to write |
| `uio_in[2:0]` | address. Write: 0-3 = A byte 0-3, 4-7 = B byte 0-3. Read: 0-3 = S byte 0-3, 4 = status `{6'b0, sel, cout}`, 5-7 = 0 |
| `uio_in[3]` | `we`: write `ui_in` to the addressed operand byte on the rising clock edge |
| `uio_in[4]` | `cap`: capture {cout, S} of the selected adder on the rising clock edge |
| `uio_in[5]` | `sel`: 0 = SLF, 1 = SLF-R (sampled at capture) |
| `uo_out[7:0]` | read data (combinational from the result register and the address) |

All `uio` pins are inputs (`uio_oe = 0`). The result register also stores the `sel` used at capture, which is reported in status bit 1. If `we` and `cap` are high in the same cycle, the capture uses the operands from before the write.

[1] C. Efstathiou, K. Kouretas, P. Kitsos, G. Theodoridis, "Efficient Majority Logic Parallel-Prefix Adder Design", IEEE Access 13, 2025, doi:10.1109/ACCESS.2025.3639651.
[2] B. A. de Abreu et al., "Compact CMOS-Compatible Majority Gate Using Body Biasing in FDSOI Technology", IEEE JETCAS 13(1), 2023, doi:10.1109/JETCAS.2023.3243150.

## How to test

Clock: up to 25 MHz. The design is signed off at 40 ns across all GF180 process corners; reads need no clock.

1. Reset the design (`rst_n` low for a few clocks), then keep `we = cap = 0`.
2. Write A: for each byte n = 0..3, set `ui_in` = A byte n, `uio_in[2:0]` = n, `we` = 1 for one clock.
3. Write B the same way with addresses 4-7.
4. Capture: set `sel` (0 = SLF, 1 = SLF-R) and `cap` = 1 for one clock.
5. Read: set `uio_in[2:0]` = 0..3 and read S byte 0..3 on `uo_out`. Read address 4 for `{6'b0, sel, cout}`. No clock is needed for reads.

Example: A = 0xFFFFFFFF, B = 0x00000001 gives S = 0x00000000 and cout = 1 for both designs. This runs a carry through all 32 bits.

At-speed check: load A = 0xFFFFFFFF and B = 0, write B byte 0 = 0x01 last, and capture on the next clock edge. This launches the longest carry path in one cycle.

## External hardware

None. The DIP switches and the 7-segment display or LEDs of the demo board are enough, or use the Tiny Tapeout MicroPython SDK to drive the pins.
