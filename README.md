![](../../workflows/gds/badge.svg) ![](../../workflows/docs/badge.svg) ![](../../workflows/test/badge.svg)

# 32-bit Majority-Logic SLF Adder

A [Tiny Tapeout](https://tinytapeout.com) design for the GF26g shuttle (GlobalFoundries GF180MCU, `gf180mcuD`). Top module: `tt_um_zijiechow_slf32`, one 1x1 tile.

The chip holds two 32-bit adders that share one majority-gate carry tree:

| Adder | Structure |
|---|---|
| **SLF** | Simplified Ladner-Fischer parallel-prefix adder built only from 3-input majority gates and inverters [1]: 81 MAJ carry tree + 79 MAJ / 32 INV sum unit = 160 MAJ, majority-gate depth 8 |
| **SLF-R** | Same majority-gate carry tree; even carries `c(i) = a(i)b(i) + p(i)c(i-1)` and sums `s(i) = p(i) XOR c(i-1)` in ordinary logic that synthesis maps freely |

Each majority gate (`maj3`) is a `gf180mcu_fd_sc_mcu7t5v0__aoi222_1` wired as a minority gate plus an `inv_1`: the 14-transistor static-CMOS majority gate used as the baseline in [2]. The gates are kept as separate blocks (`keep_hierarchy`), so synthesis preserves the majority-gate structure.

Operands are loaded byte by byte, `uio_in[5]` selects the adder, and the result is read back byte by byte. The pinout, protocol and test procedure are in the datasheet: [docs/info.md](docs/info.md).

## Sign-off (LibreLane 3.0.14, all 9 GF180 corners)

| Item | Result |
|---|---|
| Clock | 25 MHz (40 ns); setup met at all corners, worst slack +0.04 ns at `max_ss_125C_3v00`, +17.9 ns at typical |
| Hold | met, worst slack +0.46 ns |
| Area | 29,165 µm² standard cells, utilisation 0.56 of the 1x1 tile |
| Majority gates | 160 kept: 84 `aoi222_1` + 76 `aoi222_2` |
| Physical checks | routing DRC, Magic DRC, LVS and antenna clean; Tiny Tapeout precheck passed |
| Tests | RTL and gate-level cocotb tests pass on both adders |

Flow settings beyond the template (`src/config.json`):

- `CLOCK_PERIOD` 40 ns.
- `EXTRA_EXCLUDED_CELLS` = `gf180mcu_fd_sc_mcu7t5v0__dly*`: without it, design repair used `dlyb_1` delay cells as fanout buffers on the carry tree.
- `PL_RESIZER_SETUP_SLACK_MARGIN` 3 ns: leaves room for routed wire delay after the post-CTS timing repair.

## Repository layout

| Path | Content |
|---|---|
| `src/project.v` | Top module: operand registers, write decode, adder select, capture register, read mux |
| `src/slf_adder.v` | SLF adder, generated structural netlist of `maj3` and `inv_1` instances (do not edit by hand) |
| `src/maj3.v` | Majority gate from `aoi222_1` + `inv_1` |
| `src/slfr_sum.v` | SLF-R sum unit on the shared carry tree |
| `src/config.json` | LibreLane settings |
| `test/` | cocotb testbench, see [test/README.md](test/README.md) |
| `docs/info.md` | Datasheet |

## References

1. C. Efstathiou, K. Kouretas, P. Kitsos, G. Theodoridis, "Efficient Majority Logic Parallel-Prefix Adder Design", IEEE Access 13, 2025, doi:10.1109/ACCESS.2025.3639651.
2. B. A. de Abreu et al., "Compact CMOS-Compatible Majority Gate Using Body Biasing in FDSOI Technology", IEEE JETCAS 13(1), 2023, doi:10.1109/JETCAS.2023.3243150.

## License

Apache-2.0, see [LICENSE](LICENSE). Built on the [Tiny Tapeout GF180 Verilog template](https://github.com/TinyTapeout/ttgf-verilog-template).
