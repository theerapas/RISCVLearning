# RISC-V INT8 Dot-Product Acceleration

This SystemVerilog project asks how much faster a four-lane INT8 dot product can compute the outputs of a small dense layer, and what FPGA resources and clock timing that speed costs. The demo computes four 32-bit sums from one 16-element input vector and a 4×16 weight matrix.

The first benchmark compares a one-lane datapath that reuses a multiplier with a four-lane datapath that evaluates four products in parallel. Both take the same packed input words and must produce identical results. The follow-on goal is to run a custom packed dot-product instruction on the RISC-V pipeline and compare it with scalar multiplication and addition on the same core.

## Project status

The `single_cycle` branch contains the arithmetic reference CPU. The five-stage pipeline on `main` is at instruction fetch and the IF/ID register. Both clocked dot-product variants pass their standalone XSim checks. The full-layer benchmark and CPU instruction are planned milestones.

## Two-week target

Finish with a reproducible four-output demo, a one-lane versus four-lane cycle comparison, and a short explanation of the tradeoffs. Add Vivado implementation results when timing and utilization reports are available. Attempt the CPU instruction demo once dependent arithmetic passes through the pipeline. The [two-week study plan](study/14-int8-dot-product.md) lists the daily checkpoints, benchmark rules, and finish criteria.

## Tools and repository

**SystemVerilog · AMD Vivado · XSim**

- [Design sources](project/project.srcs/sources_1/new/) - CPU RTL.
- [Simulation sources](project/project.srcs/sim_1/new/) - testbenches.
- [Study notes](study/) - concepts and design decisions.
- [Vivado project](project/project.xpr) - project configuration.
