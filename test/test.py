# SPDX-FileCopyrightText: © 2024 Tiny Tapeout
# SPDX-License-Identifier: Apache-2.0
"""cocotb tests for tt_um_zijiechow_slf32 (32-bit SLF and SLF-R adders).

The tests use only the top-level pins, so the same file runs on RTL (`make`) and on the
gate-level netlist (`make GATES=yes`, the gl_test job). Every addition is checked on both
designs against Python's a + b.

Environment variables:
  SLF_RANDOM_VECTORS  number of random additions (default 500 for RTL, 100 for gate level)
  SLF_SEED            random seed (default 2026; logged so a failure can be repeated)
"""

import os
import random

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import ClockCycles, FallingEdge, RisingEdge, Timer

MASK32 = 0xFFFF_FFFF
SEL_SLF = 0
SEL_SLFR = 1
DESIGN = {SEL_SLF: "SLF", SEL_SLFR: "SLF-R"}

GATE_LEVEL = os.environ.get("GATES", "") == "yes"
N_RANDOM = int(os.environ.get("SLF_RANDOM_VECTORS", "100" if GATE_LEVEL else "500"))
SEED = int(os.environ.get("SLF_SEED", "2026"))


# ----------------------------------------------------------------- pin protocol


def uio(addr=0, we=0, cap=0, sel=0):
    """uio_in value: [2:0] addr, [3] we, [4] cap, [5] sel."""
    return (addr & 7) | (we << 3) | (cap << 4) | (sel << 5)


async def start(dut):
    """Start a 100 kHz clock and reset the design."""
    cocotb.start_soon(Clock(dut.clk, 10, unit="us").start())
    dut.ena.value = 1
    dut.ui_in.value = 0
    dut.uio_in.value = 0
    dut.rst_n.value = 0
    await ClockCycles(dut.clk, 10)
    await FallingEdge(dut.clk)
    dut.rst_n.value = 1


async def write_byte(dut, addr, data, cap=0, sel=0):
    """Drive on the falling edge; the design acts on the next rising edge."""
    await FallingEdge(dut.clk)
    dut.ui_in.value = data & 0xFF
    dut.uio_in.value = uio(addr=addr, we=1, cap=cap, sel=sel)
    await RisingEdge(dut.clk)


async def load(dut, a, b):
    """Write A to addresses 0-3 and B to addresses 4-7, least significant byte first."""
    for i in range(4):
        await write_byte(dut, i, a >> (8 * i))
    for i in range(4):
        await write_byte(dut, 4 + i, b >> (8 * i))


async def capture(dut, sel):
    await FallingEdge(dut.clk)
    dut.ui_in.value = 0
    dut.uio_in.value = uio(cap=1, sel=sel)
    await RisingEdge(dut.clk)


async def read_addr(dut, addr, sel=0):
    """Read the combinational read mux (no clock edge needed)."""
    dut.uio_in.value = uio(addr=addr, sel=sel)
    await Timer(500, unit="ns")  # also lets a unit-delay gate-level netlist settle
    return dut.uo_out.value.to_unsigned()  # raises on X or Z


async def read_result(dut, sel_pin=0):
    """Read S (addresses 0-3) and status (address 4). Returns (s, cout, captured sel)."""
    await FallingEdge(dut.clk)
    b = [await read_addr(dut, addr, sel_pin) for addr in range(5)]
    assert b[4] >> 2 == 0, f"status byte bits [7:2] not zero: {b[4]:#04x}"
    s = b[0] | (b[1] << 8) | (b[2] << 16) | (b[3] << 24)
    return s, b[4] & 1, (b[4] >> 1) & 1


async def check_add(dut, a, b):
    """Load A and B once, then capture and check SLF and SLF-R against a + b."""
    await load(dut, a, b)
    expected = a + b
    for sel in (SEL_SLF, SEL_SLFR):
        await capture(dut, sel)
        s, cout, sel_q = await read_result(dut, sel_pin=sel)
        got = s | (cout << 32)
        assert sel_q == sel, f"status shows sel={sel_q} after capturing with sel={sel}"
        assert got == expected, (
            f"{DESIGN[sel]}: {a:#010x} + {b:#010x} = {got:#011x}, expected {expected:#011x}"
        )


# ----------------------------------------------------------------- tests


@cocotb.test()
async def test_reset_and_idle(dut):
    """After reset: every read address gives 0 and no uio pin is driven."""
    await start(dut)
    await FallingEdge(dut.clk)
    for addr in range(8):
        assert await read_addr(dut, addr) == 0, f"address {addr} not 0 after reset"
    assert dut.uio_oe.value.to_unsigned() == 0, "uio_oe must be 0 (all uio pins are inputs)"
    assert dut.uio_out.value.to_unsigned() == 0


@cocotb.test()
async def test_directed(dut):
    """Corner cases: zero, all ones, overflow, alternating bit patterns, carry out."""
    await start(dut)
    vectors = [
        (0, 0),
        (0, 1),
        (1, 1),
        (MASK32, 0),
        (MASK32, 1),
        (MASK32, MASK32),
        (0x8000_0000, 0x8000_0000),
        (0x7FFF_FFFF, 1),
        (0x5555_5555, 0xAAAA_AAAA),
        (0xAAAA_AAAA, 0x5555_5555),
        (0xAAAA_AAAA, 0xAAAA_AAAA),
        (0x5555_5555, 0x5555_5555),
        (0x5555_5555, 0xAAAA_AAAB),
        (0x0F0F_0F0F, 0xF0F0_F0F1),
        (0x1234_5678, 0x9ABC_DEF0),
        (0xDEAD_BEEF, 0x2152_4111),
    ]
    for a, b in vectors:
        await check_add(dut, a, b)
    dut._log.info(f"{len(vectors)} directed additions passed on SLF and SLF-R")


@cocotb.test()
async def test_carry_chains(dut):
    """Carries that start at bit i: generate at i, ripple from i to 31, ripple from 0 to i."""
    await start(dut)
    count = 0
    for i in range(32):
        bit = 1 << i
        for a, b in ((bit, bit), (MASK32, bit), (bit - 1, 1), (MASK32 ^ bit, bit)):
            await check_add(dut, a, b)
            count += 1
    dut._log.info(f"{count} carry-chain additions passed on SLF and SLF-R")


@cocotb.test()
async def test_random(dut):
    """Seeded random additions: uniform, long propagate runs, sparse and dense operands."""
    await start(dut)
    rng = random.Random(SEED)
    dut._log.info(f"seed {SEED}, {N_RANDOM} vectors ({'gate level' if GATE_LEVEL else 'RTL'})")
    for k in range(N_RANDOM):
        a = rng.getrandbits(32)
        kind = k % 4
        if kind == 0:
            b = rng.getrandbits(32)
        elif kind == 1:  # b ~= ~a: mostly propagate bits, long carry chains
            b = (~a ^ (1 << rng.randrange(32))) & MASK32
        elif kind == 2:  # sparse operands
            a &= rng.getrandbits(32) & rng.getrandbits(32)
            b = rng.getrandbits(32) & rng.getrandbits(32)
        else:  # dense operands
            a |= rng.getrandbits(32) | rng.getrandbits(32)
            b = rng.getrandbits(32) | rng.getrandbits(32)
        await check_add(dut, a, b)
    dut._log.info(f"{N_RANDOM} random additions passed on SLF and SLF-R")


@cocotb.test()
async def test_protocol(dut):
    """Single-byte rewrite, captured sel, we+cap in one cycle, unused read addresses."""
    await start(dut)
    a, b = 0x0123_4567, 0x89AB_CDEF
    await check_add(dut, a, b)

    # Rewrite one byte of A and one of B; the other bytes must stay.
    await write_byte(dut, 2, 0xFF)
    await write_byte(dut, 7, 0x00)
    a2 = (a & ~0x00FF_0000) | 0x00FF_0000
    b2 = b & 0x00FF_FFFF
    await capture(dut, SEL_SLF)
    s, cout, _ = await read_result(dut)
    assert s | (cout << 32) == a2 + b2, "single-byte rewrite changed other bytes"

    # The status byte shows the sel used at capture, not the current sel pin.
    await capture(dut, SEL_SLFR)
    _, _, sel_q = await read_result(dut, sel_pin=SEL_SLF)
    assert sel_q == SEL_SLFR, "status sel follows the pin instead of the captured value"

    # we and cap in the same cycle: the capture uses the operands from before the write.
    await write_byte(dut, 0, 0x00, cap=1, sel=SEL_SLF)
    s, cout, _ = await read_result(dut)
    assert s | (cout << 32) == a2 + b2, "capture in the write cycle used the new operand"
    await capture(dut, SEL_SLF)
    s, cout, _ = await read_result(dut)
    assert s | (cout << 32) == (a2 & ~0xFF) + b2, "operand write in the capture cycle was lost"

    # Addresses 5-7 read 0, also with a non-zero result captured.
    await FallingEdge(dut.clk)
    for addr in (5, 6, 7):
        assert await read_addr(dut, addr) == 0, f"read address {addr} not 0"
