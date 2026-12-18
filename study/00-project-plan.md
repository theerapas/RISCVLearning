# Project plan for RISC-V neural-network inference

## Goal

Run a small trained neural network on a RISC-V processor and signed INT8 arithmetic hardware designed in this project. Start with a single dense classifier. Use it to answer the project question: **When does adding more computing hardware stop making an AI application faster?**

## Current baseline

- The single-issue, in-order, five-stage core supports ADDI, ADD, MUL, and the custom DOT4 instruction. Forwarding lets a dependent instruction use an earlier result before it reaches the register file. The single-cycle reference is saved on the `single_cycle` branch.
- Directed tests exercise forwarding, reset, and x0 behavior. INT8 tests cover mixed signs, lane isolation, and the positive DOT4 extreme of 65,536. The CPU testbench checks an immediate DOT4 consumer and computes all four outputs of a 4×16 dense layer.
- The CPU currently fetches instructions from an external source and advances the PC by four bytes. Data memory and control-flow instructions are future work.
- The README records CPU and standalone benchmarks and routed timing for the standalone circuits on a Kintex-7 target. The CPU arithmetic benchmark starts with operands ready in registers. The standalone layer benchmark excludes packing and accumulation of partial sums.

See the [pipeline architecture](13-pipeline-architecture.md) and [INT8 study notes](14-int8-dot-product.md) for the design and measurements.

## Phase 1 — Verify the current CPU

Start with one short program that executes DOT4 followed by a dependent ADD. A sequential Python model predicts the destination register and 32-bit value of each architectural write. Compare that sequence to RTL writeback. The existing directed tests can still check the timing and internal forwarding paths.

Expand to thousands of reproducible instruction sequences using recorded random seeds. Include both operand positions, different producer-to-consumer distances, competing writes to the same register, x0, ADDI immediate boundaries, MUL low-word truncation, and signed DOT4 extremes. Record covered cases, bugs, and fixes so a failing sequence can become a small regression test.

## Phase 2 — Run a kernel from memory

Choose the data-memory interface and timing first. Add aligned LW and SW in small steps, then test how a dependent instruction waits when load data arrives too late for forwarding. Add a conditional branch to support a counted loop. Verify that a taken branch discards younger instructions, including a store that would otherwise change memory.

The checkpoint is a program that loads packed operands, executes DOT4, adds partial sums, and stores a result. Compare against a scalar implementation and include operand loads, any runtime packing, accumulation, and stores in the timing. Add jumps when a program needs them.

## Phase 3 — Run a trained model with DOT4

Train a small classifier in PyTorch. Export input vectors, INT8 weights, and the parameters needed by the chosen integer inference scheme. Decide how scaling, rounding, bias, and accumulation work before implementing them. Run scalar and DOT4 versions of the same model from memory. Compare hardware outputs to the Python integer reference and measure the quantized model's task accuracy against the floating-point model separately.

The checkpoint is a reproducible simulation that reads inputs and weights from memory and writes predictions. Try an integrated Basys 3 build if resources allow. Report the actual target, utilization, and achieved timing before claiming FPGA performance.

## Phase 4 — Test wider accelerator designs

Use the model benchmark to choose a small experiment in parallel dot products or matrix multiplication. Compare ways to supply data and reuse weights. Explore a 4×4 systolic array if it fits the workload and learning goals.

Time the same model from inputs available in memory to outputs written back. Keep the model and starting data layout fixed for the main comparison. Report cycles, clock period, elapsed time, and FPGA resources where available. Separate single-input latency from batched throughput. Measure operand delivery, computation, and result handling where possible so the results can show where adding compute stops saving time.

## Existing design decisions and open choices

- The current core has 32-bit registers and instructions. x0 reads as zero and ignores writes. Register-file writes occur on the rising edge, and x1 through x31 are not reset.
- PC reset is synchronous, active low, and sets the PC to zero on a rising edge. Pipeline valid bits are cleared on reset to prevent pending instructions from changing architectural state.
- The instruction source is currently external and combinational in simulation. FPGA instruction-memory timing is a separate decision.
- Earlier planning proposed BEQ resolved in execute. BNE is another candidate for a counted loop. Choose the first branch instruction and confirm its resolution stage before implementation.
- Data-memory timing, quantization details, accelerator interface, and FPGA integration remain open. Record each choice in the relevant study note before changing RTL.

At each checkpoint, explain the design and expected behavior, verify one small case, and record what the result establishes before moving on.
