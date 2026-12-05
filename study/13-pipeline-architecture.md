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

## Agreed initial design choices

- **Organization:** single-issue, in-order, five stages as listed above.
- **Instruction source:** retain the external instruction-data interface and use a combinational testbench instruction source initially. This matches the current simulation setup. Synchronous FPGA block memory may require a later interface/timing change.
- **Bubbles:** carry a valid bit with each stage entry. A reset or flushed entry has valid=0; all architectural side effects, including register writes, are gated by validity. This avoids relying on a particular bit pattern to mean no operation.
- **Reset:** retain the current synchronous active-low reset on the rising edge, with PC reset to zero. Pipeline valid bits should reset to zero. Decide whether payload registers need reset; they should not affect behavior while their valid bit is zero.
- **Branching:** when added, start with BEQ, resolve it in EX, and squash younger instructions after a taken decision.
- **Memory:** leave data-memory latency undecided until the load/store milestone. A combinational simulation model and synchronous FPGA memory have different hazard/timing implications.
- **Reference CPU:** preserve the verified single-cycle implementation in the single_cycle Git branch. The main branch is for the pipeline implementation.

## Agreed initial pipeline-register fields

The first arithmetic-only version uses these conceptual fields. They can be carried in packed structs or as separate signals; that RTL representation is a later implementation choice.

| Pipeline register | Fields needed initially | Reason |
|---|---|---|
| IF/ID | valid, PC, instruction | ID needs the instruction to decode and PC for later control-flow support. |
| ID/EX | valid, PC, rs1 index, rs2 index, rd index, rs1 value, rs2 value, immediate, ALU control, immediate-select, register-write control | EX needs operand values and operation; source indices support forwarding; destination and write control travel toward WB. |
| EX/MEM | valid, ALU result, rd index, register-write control | MEM passes the arithmetic result toward WB; these fields also identify a result that may be forwarded. |
| MEM/WB | valid, result, rd index, register-write control | WB commits the result to the architectural register file. |

Memory controls, branch controls, store data, and load results are added in their later milestones rather than carried before they are needed.

## What a bubble means

A bubble is an empty instruction slot moving through one or more pipeline stages. It is not a real instruction. For example, just after reset the stage registers contain bubbles while the first fetched instruction begins to advance. Later, hazard handling can insert a bubble to delay a dependent instruction, and a taken branch can turn younger, incorrectly fetched entries into bubbles.

In this design, valid=0 marks a bubble. The payload bits in that stage register may be stale or unknown; every architectural side effect must be blocked while valid=0. In particular, a bubble cannot write a register or memory. A NOP such as ADDI x0,x0,0 is different: it is a real, valid instruction that flows through the stages, although the register-file rule makes its x0 write have no effect.

## First review checkpoint

The learner accepted the five-stage organization, initial instruction subset, combinational instruction source, valid-bit bubbles, reset behavior, and the pipeline-register fields above. The first RTL step is limited to the fetch front end and IF/ID register.

## First RTL step: fetch front end and IF/ID

Keep the existing CPU boundary for this step: clock, synchronous active-low reset, instruction data supplied by the testbench, and instruction address driven by the CPU's PC. Treat instruction data as the combinational response for the current address.

The PC is the fetch address. On a rising edge while reset is asserted, set the PC to zero and clear IF/ID valid. The IF/ID payload (PC and instruction) does not need reset because valid=0 marks it as a bubble. On a rising edge while reset is deasserted, capture the current PC and instruction data into IF/ID, set IF/ID valid, and advance the PC by four. Thus, after the first active edge following reset, the PC should be 4 while IF/ID contains the instruction fetched from address 0 and records PC=0.

No decode, register-file access, ALU operation, or writeback is part of this first RTL step. The focused checks are: reset produces PC=0 and IF/ID valid=0; the first post-reset edge captures the address-zero instruction and PC=0 into a valid IF/ID entry while advancing the fetch PC to 4; the following edge captures the instruction for address 4.

After this front-end behavior is implemented and reviewed, add ID and its stage register as the next grouped piece. The learner writes the RTL; each stage group is reviewed before moving to the next.

### Fetch test plan

Use `riscv_cpu_tb` on `main` to test the existing fetch RTL. The original single-cycle arithmetic test remains on `single_cycle`. Keep the combinational instruction fixture and check three consecutive fetch addresses, 0, 4, and 8. After each rising edge, IF/ID should be valid and contain the instruction and PC from before that edge. The fetch address should already point four bytes farther ahead. Assert reset again after fetching to check that the PC returns to zero, IF/ID becomes invalid, and the next active edge fetches address zero again. Check the payload only while valid. Drive reset on falling edges after initialization and sample after clocked updates settle.

XSim 2025.2 passed [the CPU fetch test](../project/project.srcs/sim_1/new/riscv_cpu_tb.sv) and the standalone `program_counter_tb`. After the first active edge, the fetch address is `4` while IF/ID carries `PC=0` and instruction `0x00C00093`. Both registers update on the same edge and use values from before that edge. The testbench samples one simulated nanosecond later to observe both updates. It also confirmed that a second reset clears IF/ID validity and restarts fetch at zero. This completes the fetch check and provides a regression before adding decode.

### Decode step — ADDI through ID/EX

Start with `ADDI`. Decode it from the IF/ID instruction using opcode `7'b0010011` and `funct3=3'b000`. The source register index `rs1` is in bits `[19:15]`, the destination index `rd` is in `[11:7]`, and the I-type immediate in `[31:20]` is sign-extended by the existing immediate generator. The existing register file supplies the `rs1` value with a combinational read. `ADDI` uses one register operand, so the second register-file port is tied to `x0` for this step. Add the `rs2` fields when R-type decode needs them.

On each rising edge, mark ID/EX valid only if the previous IF/ID entry is valid and decodes as `ADDI`. On a valid transfer, capture the PC, source index and value, destination index, immediate, ALU add control, immediate selection, and register-write intent. Reset clears validity and invalid payloads are ignored. Treat the other instructions as bubbles at this checkpoint. The register file's write port is disabled until the writeback stage exists.

After the first active edge, IF/ID has `addi x1, x0, 12` and ID/EX is a bubble. After the second edge, ID/EX holds `PC=0`, `rs1=x0`, `rs1_value=0`, `rd=x1`, and `immediate=12` while IF/ID holds the instruction from address 4. Check the second `ADDI` as well and confirm that the R-type `ADD` at address 8 creates a bubble in this version.

XSim 2025.2 passed the CPU fetch and ADDI decode checks, as well as the standalone immediate generator and register file tests. The CPU test observed `rd=x1` and immediate `12`, then `rd=x2` and immediate `10` on consecutive edges. It also confirmed that a bubble cannot become a valid ID/EX entry on the first active edge after reset. The next step will send the decoded operand and immediate through the ALU and capture the result in EX/MEM.

### Execute step — ADDI through EX/MEM

Connect the existing combinational ALU to the operands and operation stored in ID/EX. The current decoder supplies only `ADDI`, so the ALU receives the immediate directly as operand B. `idex_use_imm` is already available for the operand selection when a second register operand is added. During EX, the ALU computes the result from one instruction while ID can decode the next instruction.

On a rising edge, copy `idex_valid` into `exmem_valid`. When it is high, capture the ALU result, destination register, and register-write intent together. Clearing validity on reset and propagating bubbles makes those fields meaningful only on valid cycles. The register-file write port is still disabled at this checkpoint.

Check that EX/MEM starts with bubbles, then holds result `12` with `rd=x1` and result `10` with `rd=x2` on consecutive edges. The second decode can already be visible in ID/EX while the first result appears in EX/MEM. The unsupported R-type instruction at address 8 should produce a bubble one edge after it produced a bubble in ID/EX.

XSim 2025.2 passed the CPU fetch, decode, and execute checks and the standalone ALU test. The CPU test observed the two result and destination pairs on consecutive edges, then the propagated bubble. Fetch through EX/MEM now forms a tested checkpoint. The next step will pass the result through MEM/WB and gate the register file's write port using the valid and write controls from that stage.

### Writeback step — complete the ADDI path

The MEM stage passes arithmetic results through because this version has no data-memory operations. On a rising edge, MEM/WB captures the result, `rd`, and register-write control from a valid EX/MEM entry. The register file uses the current MEM/WB outputs before the next rising edge. Connect its write enable to `rst_n && memwb_valid && memwb_reg_write`, and reuse the register file's existing rule that writes to `x0` have no effect.

If an instruction is first fetched at edge 1, it reaches ID/EX at edge 2, EX/MEM at edge 3, and MEM/WB at edge 4. Its result writes to the register file at edge 5. Test that `x1=12` and `x2=10` commit on consecutive edges, and that the following bubble disables writes. Use `addi x0, x0, 7` to check that `x0` still reads as zero. Then assert reset while a write of `99` to `x1` is pending. The reset edge must cancel that write and leave the previous `x1=12` and `x2=10` intact, since the register file has no reset for its general-purpose values.

XSim 2025.2 passed the CPU writeback test and the standalone register-file test. The CPU test observed `x1=12` and `x2=10` on separate edges, no write enable from the following bubble, and a zero read after the attempted `x0` write. Reset canceled the pending `x1=99` write. This is a checkpoint for independent `ADDI` instructions. Dependent instructions need forwarding or another hazard-handling mechanism when a consumer reads before its producer writes back.

### Forwarding step — ADDI source dependencies

`ADDI` uses one register source. In EX, compare the consumer's `idex_rs1` to the destination of each older instruction. Forward from EX/MEM first, because it holds the more recent instruction, then from MEM/WB. Use the value captured in ID/EX when neither destination matches. A producer must be valid, have register-write intent, and target a register other than `x0`.

Handle the case where WB writes on the same edge that ID captures an operand. The register-file write updates after the edge, so the value already read by ID may be stale. When the current MEM/WB write matches the decoded `rs1`, send that value directly into ID/EX at the edge. The EX comparison still gives priority to any newer producer.

First run the dependency fixture against the existing RTL and expect a failure. Then rerun it with forwarding. Check a back-to-back update of `x3` from `5` to `12`, a consumer that sees both versions of `x3` and must use `12`, a dependency across one intervening instruction, and a dependency across two intervening instructions where WB and ID use the same edge. After an attempted `x0` write, confirm that consumers one and two instructions later still use zero. Keep the independent-instruction and reset checks in the same regression.

Before forwarding, XSim reported unknown bits for `x3` because the second instruction read `x3` before its first writeback. After forwarding, the independent and dependent programs both passed. The dependency program committed `x3=12`, `x4=13`, `x5=15`, `x7=12`, `x8=1`, and `x9=2`. This verifies forwarding for one register operand. The next R-type step will add `rs2` and apply forwarding independently to both source operands before integrating `MUL` or the packed instruction.

### Two-source arithmetic step — R-type ADD

Decode `ADD` with opcode `7'b0110011`, `funct3=3'b000`, and `funct7=7'b0000000`. Use bits `[24:20]` for `rs2`, connect the second register-file read port, and carry `rs2` and its value through ID/EX alongside `rs1`. For `ADDI`, keep the second read address at `x0` and use the immediate for ALU operand B. For `ADD`, select the forwarded `rs2` value for operand B. Both instructions use the existing ALU add control and write back through the same stages.

Forward `rs1` and `rs2` independently with the existing priority. For each source, EX/MEM wins over MEM/WB when both destinations match. Apply the WB-to-ID bypass to either operand on a matching write edge. Verify that `add x3, x1, x2` gets `12` for `rs1` from MEM/WB and `10` for `rs2` from EX/MEM. Add a second-source WB-to-ID check and a check that both operands take the newest value when they read the same register. Use the following `SUB` instruction to verify that the unsupported encoding still advances as a bubble.

XSim 2025.2 passed the ADDI and ADD pipeline checks and both-source forwarding checks. The mixed-source ADD wrote `x3=22`. A consumer whose `rs2` was written at the same edge that ID captured the operand wrote `x10=2`. Two consecutive writes to `x11` were followed by `add x12, x11, x11`, which used `9` on both inputs and wrote `x12=18`. The next step can reuse this two-register path for scalar `MUL`.

### Session 9 first step — scalar MUL

Decode the standard R-type `MUL` with opcode `7'b0110011`, `funct3=3'b000`, and `funct7=7'b0000001`. Select ALU control `3'b101` and use the same two register operands, forwarding, and writeback as `ADD`. In RV32, `MUL` writes the low 32 bits of the product. The low bits are the same for signed and unsigned interpretations of the operand bit patterns, so a 32-bit ALU result is sufficient. The multiplier is combinational in EX for this experiment. That choice preserves pipeline cycle behavior and leaves CPU timing measurement to a future implementation run. [Official opcode table](https://raw.githubusercontent.com/riscv/riscv-opcodes/master/extensions/rv_m) · [RISC-V instruction manual](https://docs.riscv.org/reference/isa/v20240411/_attachments/riscv-unprivileged.pdf#page=84)

In the ALU test, verify `-3 × 7 = -21` and that `0x80000000 × 2` produces a low word of zero. In the CPU test, immediately follow the two operand-producing ADDIs with `MUL`. Check `-21`, an ADD that consumes the product on the next cycle and produces `-14`, and a second `MUL` that gives `9` from two negative operands. Keep the existing ADDI and ADD checks.

XSim 2025.2 passed the standalone ALU test and the CPU test. The CPU committed `x15=-21`, `x16=-14`, and `x17=9`. The earlier ADDI, ADD, and forwarding checks still passed. The scalar instructions are ready for a four-term dot-product program. The next step will add a custom packed instruction and compare it with that scalar program.

### Session 9 second step — packed DOT4 in the CPU

Use the project mnemonic `dot4 rd, rs1, rs2`. It uses the standard R-type field positions with `custom-0` opcode `7'b0001011`, `funct3=3'b000`, and `funct7=7'b0000000`. The two forwarded operands supply the four signed bytes in each packed word. The existing combinational `int8_dot4` datapath runs in EX, and a result selector sends its output through the normal EX/MEM and MEM/WB registers. The clocked standalone benchmark wrappers have their own transaction interface and remain separate. [RISC-V opcode map](https://docs.riscv.org/reference/isa/unpriv/rv-32-64g.html)

Run one testbench program on the CPU. Its setup instructions prepare the scalar operands and packed words. The scalar kernel runs four `MUL` and three `ADD` instructions to produce `-19` in `x14`. The packed kernel executes one `DOT4` to produce `-19` in `x15`. An immediately following `ADDI` must consume the packed result and write `-18` to `x16`. Count the difference between the first kernel fetch edge and the result writeback edge. With this pipeline, expect 10 elapsed cycles for the seven-instruction scalar kernel and 4 for the one-instruction packed kernel. Exclude setup and the consumer check from both timing windows.

Vivado 2025.2 passed both the CPU regression and [the DOT4 benchmark](../project/project.srcs/sim_1/new/riscv_dot4_tb.sv) through the project simulation file set. XSim measured 10 and 4 elapsed cycles and verified `x14=-19`, `x15=-19`, and `x16=-18`. `DOT4` uses the forwarding and writeback path already tested by `ADD` and `MUL`.

