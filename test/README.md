# Testbench for `tt_um_zijiechow_slf32`

The tests use [cocotb](https://docs.cocotb.org/en/stable/) and drive only the top-level pins, so the same `test.py` runs on the RTL and on the hardened gate-level netlist. Every addition is checked on both adders (SLF and SLF-R) against Python's `a + b`, and the status byte is checked too.

## Tests

| Test | Content |
|---|---|
| `test_reset_and_idle` | After reset, all 8 read addresses give 0 and `uio_oe` = 0 |
| `test_directed` | 16 corner cases: zero, all ones, overflow, alternating bit patterns, carry out |
| `test_carry_chains` | 128 cases: carries generated at and rippling from every bit position |
| `test_random` | Seeded random additions: uniform, long propagate runs, sparse and dense operands |
| `test_protocol` | Single-byte rewrite, captured `sel`, `we` and `cap` in the same cycle, unused read addresses |

Environment variables:

| Variable | Default | Effect |
|---|---|---|
| `SLF_RANDOM_VECTORS` | 500 (RTL), 100 (gate level) | Number of random additions |
| `SLF_SEED` | 2026 | Random seed; it is logged, so a failure can be repeated |

## Files

| File | Content |
|---|---|
| `test.py` | cocotb tests and the pin-protocol helpers |
| `tb.v` | Testbench top: instantiates `tt_um_zijiechow_slf32` and dumps `tb.fst` |
| `Makefile` | Source lists for RTL and gate-level simulation |
| `gf180_cells_sim.v` | Behavioural models of the two GF180 cells instantiated in `src/` (`aoi222_1`, `inv_1`), copied from the PDK functional models. **RTL simulation only**; the gate-level run uses the PDK cell models. |
| `requirements.txt` | Python packages (cocotb 2.1.0, pytest) |

## How to run

Requirements: Icarus Verilog and the packages in `requirements.txt`.

RTL simulation:

```sh
cd test
make -B
python -m cocotb_tools.check_results results.xml
```

`make` returns success even when a test fails, so check `results.xml` as the last line does.

Gate-level simulation, after hardening (`PDK_ROOT` and `PDK` set as for hardening):

```sh
cd test
cp ../runs/wokwi/final/pnl/tt_um_zijiechow_slf32.pnl.v gate_level_netlist.v
make -B GATES=yes
python -m cocotb_tools.check_results results.xml
```

In GitHub Actions, the `test` workflow runs the RTL simulation on every push, and the `gl_test` job of the `gds` workflow runs the gate-level simulation on the hardened netlist.

## Waveforms

The simulation writes `tb.fst`. The CI run uploads it in the `test-results` artifact.

```sh
gtkwave tb.fst tb.gtkw
surfer tb.fst
```
