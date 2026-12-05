# RISC-V INT8 Dot-Product Acceleration

This SystemVerilog project asks how much faster a four-lane INT8 dot product can compute the outputs of a small dense layer, and what FPGA resources and clock timing that speed costs. The demo computes four 32-bit sums from one 16-element input vector and a 4×16 weight matrix.

The standalone benchmark compares a one-lane datapath that reuses a multiplier with a four-lane datapath that evaluates four products in parallel. A second benchmark runs a custom packed dot-product instruction on the RISC-V pipeline and compares it with scalar multiplication and addition on the same core.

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

![XSim waveform with seven scalar instruction fetches and result writeback at cycle 10, one packed instruction fetch and result writeback at cycle 4, and dependent writeback at cycle 5](study/figures/cpu-dot4-waveform.png)

The packed CPU program also computes the full 4×16 layer. Its four register results match the standalone reference. [Full-layer CPU check](study/14-int8-dot-product.md#follow-on--verify-the-full-packed-layer-on-the-cpu)

## Reproduce the demo

- Run the [standalone XSim benchmark](study/14-int8-dot-product.md#session-4--benchmark-the-full-dense-layer) to verify all four row outputs and the 95 versus 31 cycle comparison.
- Run the [FPGA measurement script](study/14-int8-dot-product.md#session-5--compare-fpga-implementation) to regenerate the post-route timing and utilization reports.
- Open [the Vivado project](project/project.xpr) and run Behavioral Simulation with `riscv_dot4_tb` as the simulation top. The project includes the [saved waveform configuration](project/riscv_dot4_tb_behav.wcfg). The [demo walkthrough](study/14-int8-dot-product.md#session-10--demo-and-waveform) explains the waveform markers and benchmark tradeoffs.

## Tools and repository

**SystemVerilog · AMD Vivado · XSim**

- [Design sources](project/project.srcs/sources_1/new/) - CPU RTL.
- [Simulation sources](project/project.srcs/sim_1/new/) - testbenches.
- [Study notes](study/) - concepts and design decisions.
- [Vivado project](project/project.xpr) - project configuration.
