# RV32I ASIC in SkyWater 130 nm

A 3-stage RISC-V processor with instruction and data caches, taken from SystemVerilog to a routed chip layout in SkyWater 130 nm.

Final project for EECS 151 (Introduction to Digital Design and Integrated Circuits) at UC Berkeley, Fall 2026. Built by Ryan Chen with a partner.

## Results

| | |
|---|---|
| Clock | 50 MHz (20 ns), setup slack +0.168 ns and hold slack +0.099 ns after routing |
| Power | 14.4 mW, geometric mean over 12 benchmarks (post-route, 1.60 V, 100 °C, slow corner) |
| Cell and SRAM area | 2.13 mm² on a 3.59 mm x 5.19 mm die |
| Layout checks | 0 DRC and 0 antenna violations in Innovus |
| Tests | 40 assembly tests and 12 benchmarks pass in RTL and post-route gate-level simulation |
| Cache cost | 23% more cycles than an ideal 1-cycle memory, geometric mean |

## What we built

**Core** (`src/Riscv151.sv`, `src/ALU.sv`, `src/ALUdec.sv`)
- Three stages: Fetch, Decode/Execute and Memory/Writeback.
- One forwarding path, from writeback to the ALU and branch inputs, covers every data hazard, including load-use.
- Branches and jumps resolve in Decode/Execute and drive the next fetch address directly, so taken branches cost no extra cycles.

**Caches** (`src/Cache.sv`)
- Separate 4 KB instruction and data caches, direct-mapped with 64-byte lines, write-back and write-allocate.
- Each cache uses four 256x32 data SRAMs and one 64x32 SRAM for the tag, valid and dirty bits.
- Tag and data are read together, so back-to-back read hits never stall.
- A 7-state FSM handles the reset clear, dirty writebacks and line refills over a 128-bit memory bus.

**Verification**
- Added directed tests to the ALU and cache testbenches, and assertions to the core.
- 100% functional coverage on the cache.

**Physical design**
- Took the chip through synthesis, place and route, DRC, LVS and gate-level simulation.
- Fixed the last antenna violation with an ECO step that reroutes the one net over the limit. Upsizing the gate instead had caused metal shorts.
- The critical path is the fetch loop: instruction cache SRAM, ALU, next PC, and back to the SRAM address pins.

## Diagrams

### Pipeline

![3-stage pipeline](pipeline_diagram.png)

### Cache

![Cache datapath and FSM](cache_diagram.png)

## Repository layout

| Path | Contents |
|---|---|
| `src/` | Core, caches, memory interface, chip top level and testbenches |
| `tests/` | Assembly tests and C benchmarks |
| `io/` | Pad ring, floorplan and power grid scripts |
| `project-vlsi` | Flow driver, including the antenna fix |
| `syn.yml`, `par.yml`, `sim-*.yml` | Synthesis, place and route, and simulation settings |
| `scripts/fom.py` | Measures frequency, cycles, area and power |

## Running it

The flow uses [Hammer](https://github.com/ucb-bar/hammer) to drive Synopsys VCS and Cadence Genus, Innovus, Pegasus and Voltus. It needs licenses for those tools and a SkyWater 130 nm PDK. Tool and PDK paths are set in the `.yml` files.

```bash
make sim-rtl test_asm=all       # assembly tests in RTL
make sim-rtl test_bmark=all     # benchmarks in RTL
make syn                        # synthesis
make par                        # place and route
make drc                        # design rule check
make lvs                        # layout vs. schematic
make sim-gl-par test_asm=all    # assembly tests on the routed netlist
python scripts/fom.py           # frequency, cycles, area and power
```
