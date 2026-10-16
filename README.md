# RISC-V CPU in SystemVerilog

A learning-focused project to design a RISC-V CPU in **SystemVerilog** and understand how a processor works from instruction encoding to hardware execution.

The goal is to understand and explain each design choice, write RTL in small steps, and use simulation to check the resulting behavior.

## Architecture goal

The project target is a **single-issue, in-order, five-stage pipelined CPU**. The completed single-cycle CPU remains a reference design. The first pipelined version will support the existing ADDI, ADD, SUB, AND, OR, and XOR instruction subset; branches and memory instructions will be added in later milestones.

```mermaid
flowchart LR
    A[Single-cycle reference<br/>ADDI and R-type arithmetic] --> B[Five-stage pipeline<br/>IF, ID, EX, MEM, WB]
```

## Learning focus

- **Computer architecture:** instruction decoding, register files, arithmetic and logic, memory access, and control flow.
- **RTL design:** combinational and sequential logic, clocked state updates, and module interfaces.
- **Verification:** self-checking testbenches, waveform analysis, and debugging in simulation.
- **Pipelining:** instruction dependencies, hazards, and the tradeoffs involved in overlapping execution.

Design reasoning, examples, and verification decisions are recorded in the [study notebook](study/). The instruction subset and architecture details are chosen incrementally as the project develops.

## Tools and repository

**SystemVerilog · AMD Vivado · XSim**

- [Design sources](project/project.srcs/sources_1/new/) - CPU RTL.
- [Simulation sources](project/project.srcs/sim_1/new/) - testbenches.
- [Study notes](study/) - concepts and design decisions.
- [Vivado project](project/project.xpr) - project configuration.
