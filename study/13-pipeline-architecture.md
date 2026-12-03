# Pipeline architecture: project goal and first contract

## Goal

The project has changed from extending a single-cycle CPU to building a single-issue, in-order, five-stage RISC-V pipeline. The existing single-cycle CPU is a completed reference for ADDI, ADD, SUB, AND, OR, and XOR; keep its verified behavior available for comparison while creating the pipeline.

This note establishes the architecture concepts and choices to review before the first pipeline RTL. It does not specify the full implementation.

## What pipelining changes

In the single-cycle CPU, one instruction's fetch, decode, execute, and writeback logic all settle in one cycle, and its state changes at the ending edge. In a pipeline, those activities are split across stages. A different instruction can occupy each stage during a cycle. Stage-boundary registers preserve each instruction's data and control so it continues correctly on later cycles.

Pipelining increases instruction throughput after the pipeline fills. It does not make an individual instruction finish in one stage. Because instructions overlap, a later instruction may need a result that an earlier instruction has not written back yet. That is a data hazard. Forwarding will supply recent results directly from later stages; branches and loads can also require flushes or stalls.

## Proposed five-stage organization

| Stage | Work for the initial arithmetic subset | Later extension |
|---|---|---|
| IF | Use PC to select instruction address; receive instruction; calculate PC+4. | Select a branch target when control flow is added. |
| ID | Decode opcode/function fields; read rs1/rs2; generate the immediate; create control values. | Decode branch and memory controls. |
| EX | Select ALU inputs and perform ADDI or an R-type operation. | Compare branch operands and calculate a branch target. |
| MEM | Pass the ALU result and destination through the stage. | Read or write data memory for loads/stores. |
| WB | Select the completed result and write rd when the instruction is valid and writes a register. | Select memory data for loads. |

A pipeline register sits between each adjacent pair of stages: IF/ID, ID/EX, EX/MEM, and MEM/WB. Each carries the values needed by the later stage. For example, ID/EX needs the instruction's source values, immediate, source/destination indices, ALU operation, operand selection, and writeback control. The exact field list is a design decision for the pipeline-contract step.

## Proposed first-version scope

Begin with the currently verified instruction subset: ADDI, ADD, SUB, AND, OR, XOR. Do not add branches or data memory to the first pipeline version. This keeps the first challenge focused on stage boundaries, control/data alignment, register writeback, and forwarding.

Use independent instructions to verify basic stage flow before testing dependencies. Then use dependent instructions to verify forwarding. Once dependent arithmetic passes, the [INT8 plan](14-int8-dot-product.md) calls for a straight-line CPU demo with a scalar multiply and a custom packed dot product. BEQ and data memory remain later milestones. Choose data-memory timing before adding loads and stores.

## Proposed design choices to review

- **Organization:** single-issue, in-order, five stages as listed above.
- **Instruction source:** retain the external instruction-data interface and use a combinational testbench instruction source initially. This matches the current simulation setup. Synchronous FPGA block memory may require a later interface/timing change.
- **Bubbles:** carry a valid bit with each stage entry. A reset or flushed entry has valid=0; all architectural side effects, including register writes, are gated by validity. This avoids relying on a particular bit pattern to mean no operation.
- **Reset:** retain the current synchronous active-low reset on the rising edge, with PC reset to zero. Pipeline valid bits should reset to zero. Decide whether payload registers need reset; they should not affect behavior while their valid bit is zero.
- **Branching:** when added, start with BEQ, resolve it in EX, and squash younger instructions after a taken decision.
- **Memory:** leave data-memory latency undecided until the load/store milestone. A combinational simulation model and synchronous FPGA memory have different hazard/timing implications.
- **Reference CPU:** decide whether to retain the existing core as a separate module or preserve it in version control before the pipeline becomes the primary CPU module.

## First review checkpoint

Before changing RTL, agree on the proposed choices and define the pipeline-register fields and reset/valid behavior. Then record the exact interfaces in this note. The learner writes the RTL; each stage group is reviewed before moving to the next.

