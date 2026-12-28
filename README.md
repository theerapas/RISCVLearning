# RISC-V INT8 Dot-Product Acceleration

I built this project to practice writing SystemVerilog and learn how to build a CPU. It gave me a chance to put the computer architecture concepts I studied at university into practice outside class.

The project tests how much time we can save by multiplying four pairs of signed 8-bit numbers at once. The demo uses 16 input values and a 4×16 weight matrix to produce four 32-bit sums, one per row.

![XSim cycles for two separate tests. The CPU takes 10 cycles with MUL and ADD or 4 with DOT4. The standalone circuit takes 95 cycles with one multiplier or 31 with four.](docs/cycles.png)

The [CPU test](#cpu-instruction-benchmark) starts with both operands in registers. The [standalone test](#standalone-dot-product-benchmark) covers the whole layer, with four requests per row. Each chart has its own scale.

## Project status

The `single_cycle` branch contains the reference CPU. The five-stage CPU on `main` runs `ADDI`, `ADD`, `MUL`, and the custom `DOT4` instruction in XSim. It uses forwarding to pass a result directly to a later instruction that needs it.

![Five-stage pipeline with DOT4 in execute, forwarding from EX/MEM and MEM/WB to execute, and a writeback bypass to decode.](docs/pipeline.png)

For these instructions, the memory stage passes the result along. If the next instruction needs that result, the execute stage can take it directly from EX/MEM. The [waveform below](#cpu-instruction-benchmark) shows this with an `ADDI` immediately after `DOT4`.

## Standalone dot-product benchmark

Each request multiplies four pairs of numbers and adds the four products. Both circuit designs produced the same layer outputs in XSim 2025.2, `[-128, -166, -272, -174]`.

| Circuit | Cycles from request to response | Cycles for all 16 requests |
| --- | ---: | ---: |
| One multiplier reused across four lanes | 5 | 95 |
| Four parallel multipliers | 1 | 31 |

The testbench is always ready to take a result. It counts cycles from the first accepted request to the last accepted result. The testbench also packs the inputs and adds the partial results for each row outside that measurement. [Benchmark setup and XSim commands](study/14-int8-dot-product.md#session-4--benchmark-the-full-dense-layer)

Both standalone circuits met the 50 MHz target after routing in Vivado 2025.2 for `xc7k70tfbv676-1`. The resource counts include the same FPGA test circuit in both builds. The time in the table is the measured cycle count times the 20 ns clock period.

| Circuit | Slice LUTs | Slice registers | DSPs | Time for 16 requests at 50 MHz |
| --- | ---: | ---: | ---: | ---: |
| One multiplier reused across four lanes | 120 | 202 | 0 | 1.90 µs |
| Four parallel multipliers | 280 | 120 | 0 | 0.62 µs |

The four-multiplier circuit saves 64 cycles and uses 160 more LUTs. [FPGA build commands and timing details](study/14-int8-dot-product.md#session-5--compare-fpga-implementation)

## CPU instruction benchmark

`DOT4` reads four signed 8-bit values from each of two 32-bit registers. It multiplies the four pairs in parallel and adds the products. In XSim, four `MUL` and three `ADD` instructions take 10 cycles, and one `DOT4` takes 4 cycles. Both give `-19`. The test counts from the first instruction fetch to the final register write. [CPU benchmark setup](study/14-int8-dot-product.md#cpu-integration-and-later-work)

![XSim waveform showing the scalar result at cycle 10, the DOT4 result at cycle 4, and the result of the next ADDI at cycle 5](study/figures/cpu-dot4-waveform.png)

The CPU also runs a program that uses `DOT4` and `ADD` to compute the whole layer. This test checks that all four results match the standalone benchmark. [Full-layer CPU check](study/14-int8-dot-product.md#follow-on--verify-the-full-packed-layer-on-the-cpu)

## Reproduce the demo

- **CPU benchmark.** Open the Vivado project and run Behavioral Simulation with `riscv_dot4_tb` as the simulation top. Use **Run All**. The project includes a saved waveform setup. [Vivado project](project/project.xpr) · [Waveform setup](project/riscv_dot4_tb_behav.wcfg) · [Demo walkthrough](study/14-int8-dot-product.md#session-10--demo-and-waveform)
- **Full layer on the CPU.** Set `riscv_dot4_layer_tb` as the simulation top. Start Behavioral Simulation and choose **Run All**. Expect `[-128, -166, -272, -174]` in `x12` through `x15`. [Full-layer walkthrough](study/14-int8-dot-product.md#follow-on--verify-the-full-packed-layer-on-the-cpu)
- **Standalone circuit and FPGA results.** Run the XSim benchmark to check the outputs and cycle counts. Run the Vivado script to rebuild the timing and resource reports. [XSim commands](study/14-int8-dot-product.md#session-4--benchmark-the-full-dense-layer) · [Vivado commands](study/14-int8-dot-product.md#session-5--compare-fpga-implementation)

## Future Work

- Add load and store instructions and a conditional branch so the CPU can read data from memory and process it in a loop.
- Compare scalar and `DOT4` programs across the whole layer. Count the cycles for loading data, packing inputs, and adding partial results. [Project plan](study/00-project-plan.md)

## Tools and repository

**SystemVerilog · AMD Vivado · XSim**

- [Design sources](project/project.srcs/sources_1/new/) - CPU and dot product RTL.
- [Simulation sources](project/project.srcs/sim_1/new/) - testbenches.
- [Study notes](study/) - concepts and design decisions.
- [Vivado project](project/project.xpr) - project configuration.
