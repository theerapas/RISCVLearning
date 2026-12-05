# RISC-V INT8 Dot-Product Acceleration

This SystemVerilog project asks how much faster a four-lane INT8 dot product can compute the outputs of a small dense layer, and what FPGA resources and clock timing that speed costs. The demo computes four 32-bit sums from one 16-element input vector and a 4×16 weight matrix.

The first benchmark compares a one-lane datapath that reuses a multiplier with a four-lane datapath that evaluates four products in parallel. Both take the same packed input words and must produce identical results. The follow-on goal is to run a custom packed dot-product instruction on the RISC-V pipeline and compare it with scalar multiplication and addition on the same core.

## Project status

The `single_cycle` branch contains the arithmetic reference CPU. The five-stage pipeline on `main` runs `ADDI`, `ADD`, scalar `MUL`, and the custom packed `DOT4` instruction with data forwarding in XSim. Both clocked dot-product variants pass the full-layer XSim benchmark and meet timing at 50 MHz in the FPGA timing fixture.

## Benchmark results

Both variants produced `[-128, -166, -272, -174]` from the same packed inputs in XSim 2025.2.

| Datapath | Cycles per request through response | Cycles across 16 requests |
| --- | ---: | ---: |
| One multiplier reused across four lanes | 5 | 95 |
| Four parallel multipliers | 1 | 31 |

Elapsed cycles run from the first request handshake to the last response handshake with an always-ready sink. The testbench supplies the packed words and accumulates the partial results into layer outputs. The [benchmark study note](study/14-int8-dot-product.md#session-4--benchmark-the-full-dense-layer) contains the fixture and XSim commands.

Both designs met the 20 ns target in Vivado 2025.2 after routing for `xc7k70tfbv676-1`. Resource counts include the common timing fixture. Kernel time is calculated from the measured cycle count at this clock period.

| Datapath | Slice LUTs | Slice registers | DSPs | Kernel time at 50 MHz |
| --- | ---: | ---: | ---: | ---: |
| One multiplier reused across four lanes | 120 | 202 | 0 | 1.90 µs |
| Four parallel multipliers | 280 | 120 | 0 | 0.62 µs |

The [FPGA study note](study/14-int8-dot-product.md#session-5--compare-fpga-implementation) gives the build commands, timing slack, and scope of the comparison.

## CPU instruction benchmark

On the same CPU pipeline, a four-element dot product produces `-19` in both forms. The scalar kernel uses four `MUL` and three `ADD` instructions and takes 10 elapsed cycles. The packed kernel uses one `DOT4` and takes 4 elapsed cycles. XSim counts from the first kernel fetch edge to the final writeback edge. The operands are prepared before these windows. The 50 MHz FPGA result above applies to the standalone timing fixture. [CPU benchmark setup](study/14-int8-dot-product.md#cpu-integration-and-later-work)

## Two-week target

Finish with a reproducible four-output demo, a one-lane versus four-lane cycle comparison, and a short explanation of the tradeoffs. Add Vivado implementation results when timing and utilization reports are available. Attempt the CPU instruction demo once dependent arithmetic passes through the pipeline. The [two-week study plan](study/14-int8-dot-product.md) lists the daily checkpoints, benchmark rules, and finish criteria.

## Tools and repository

**SystemVerilog · AMD Vivado · XSim**

- [Design sources](project/project.srcs/sources_1/new/) - CPU RTL.
- [Simulation sources](project/project.srcs/sim_1/new/) - testbenches.
- [Study notes](study/) - concepts and design decisions.
- [Vivado project](project/project.xpr) - project configuration.
