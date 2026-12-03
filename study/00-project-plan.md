# Project plan: a small pipelined RISC-V CPU

## Project goal

Build a single-issue, in-order, five-stage pipelined RISC-V CPU in SystemVerilog and use it to study acceleration of signed INT8 dot products for a small dense inference layer. The completed single-cycle CPU provides a reference for the original arithmetic instructions and reusable components.

The first pipelined version will support the original arithmetic subset of ADDI, ADD, SUB, AND, OR, and XOR. The [two-week INT8 study plan](14-int8-dot-product.md) puts a verified standalone benchmark first, then schedules CPU integration after dependent arithmetic passes. Branches and loads/stores are follow-on milestones for a benchmark that includes data-memory traffic.

## Current reference design

The existing single-cycle design executes ADDI and five R-type operations and advances the PC by four. The learner reports that both the standalone ALU testbench and CPU-level testbench pass. Its program-counter, register-file, immediate-generator, ALU, instruction decode, and testbench choices provide a known behavior to compare against while building the pipeline.

The single-cycle CPU processes one instruction through its combinational datapath in one cycle. The pipelined CPU will split that work across stages, so the CPU integration will be refactored. The ALU and register file should remain conceptually reusable.

## Pipeline model

The planned pipeline has five stages:

| Stage | Responsibility |
|---|---|
| IF - Instruction Fetch | Select the current instruction address, receive the instruction, and calculate the sequential next address. |
| ID - Instruction Decode | Decode fields and control, read the register file, and prepare immediates. |
| EX - Execute | Perform ALU work and, later, branch comparison and target calculation. |
| MEM - Memory Access | Pass arithmetic results through initially; later, perform data-memory reads and writes. |
| WB - Write Back | Commit a completed result to the register file. |

Pipeline registers between stages preserve each instruction's PC, operand values, destination, and control information until the next stage uses them. Multiple instructions can occupy different stages at the same time. This increases throughput, while also introducing dependencies between in-flight instructions.

## Learning roadmap

1. **Set the pipeline contract:** confirm the five-stage, single-issue, in-order organization; define stage-register contents, reset behavior, bubble representation, and the initial instruction-source timing before RTL changes.
2. **Build the pipeline skeleton:** add stage registers and valid/bubble handling, then verify that instructions and their PCs advance through the stages.
3. **Pipeline the existing arithmetic subset:** carry decode and operands into execute, carry the result and write controls toward writeback, and commit results in order. Start with independent instructions.
4. **Handle data hazards:** add forwarding from later pipeline stages to execute inputs. Test dependent instructions and verify that the newest older result is selected.
5. **Try the INT8 CPU demo.** After the standalone datapath is verified and the pipeline can handle dependencies, compare scalar `MUL` and `ADD` with a custom packed dot product and `ADD` in a short straight-line kernel.
6. **Extend the benchmark to data memory.** When ready, add loads and stores, choose their timing, and handle load-use dependencies. Add BEQ with EX-stage resolution and squashing of younger instructions to support a looped workload.
7. **Report results at each scope.** Compare verified outputs and cycles, and pair each timing or utilization figure with the hardware configuration it measures.

The learner prefers a small number of meaningful milestones, so related stage wiring can be grouped after each stage contract is clear. Do not implement the complete pipeline in one pass.

## Existing decisions to preserve

- ISA base: 32-bit RISC-V integer registers and 32-bit instructions for the current subset.
- x0 always reads as zero and ignores writes.
- PC reset is synchronous, active low, on the rising edge, and sets the PC to zero.
- Register-file writes occur on the rising edge; x1 through x31 are not reset.
- The current instruction source is external: the testbench supplies instruction bits in response to the instruction address.
- Ordinary sequential execution advances by four bytes.

## Proposed initial pipeline choices

These choices are a starting proposal for the pipeline-contract step; confirm or revise them before implementing the pipeline:

- Single-issue, in-order execution with the five stages listed above.
- Keep the current arithmetic instruction subset for the first pipelined version.
- Initially use a combinational instruction source for simulation. Decide separately whether FPGA block RAM timing is a later target.
- Carry a valid bit with each stage's control/data. Reset valid bits to zero so uninitialized payload data cannot cause architectural writes. A bubble is an invalid stage entry.
- Do not implement data memory until its read/write timing is explicitly chosen.
- Resolve BEQ in EX as a later step, then squash younger instructions on a taken branch.

## Choices still to make

Before the first pipeline RTL, agree on the stage-register fields and their interfaces. Also decide whether the single-cycle reference remains as a separate module or is saved as a known-good version while the pipeline becomes the main CPU module. Before memory instructions, choose the data-memory timing model.

The related architecture explanation and stage-boundary notes are in 13-pipeline-architecture.md.

