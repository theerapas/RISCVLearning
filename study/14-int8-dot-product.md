# INT8 dot products for a small dense layer

## Goal and finish line

Measure how much latency a four-lane dot product saves over one multiplier reused across four lanes, and what that parallelism costs in timing and FPGA resources. The two-week deliverable is a standalone SystemVerilog demo with identical checked outputs, reproducible XSim cycle counts, and a short write-up. Add Vivado timing and resource results if implementation completes. CPU integration is the next target within the timebox if the pipeline is ready.

Budget ten focused sessions of roughly two hours each across fourteen calendar days. Keep four days free for catch-up. This estimate assumes Vivado/XSim is available locally and the first session can run a small simulation. If time is tighter, prioritize Sessions 1–5 and 10. The learner confirms the proposed interfaces and timing at each checkpoint before writing RTL.

## Workload and arithmetic

One input has 16 signed 8-bit values. The weight matrix has four rows with 16 signed 8-bit weights each. Output `j` is `sum(x[i] * W[j][i], i=0..15)`, held in a signed 32-bit integer. This is the accumulation kernel of a quantized dense layer. Use zero-point zero for both operands and omit bias, activation, and output requantization from the demo. [Integer-only inference research](https://openaccess.thecvf.com/content_cvpr_2018/papers/Jacob_Quantization_and_Training_CVPR_2018_paper.pdf#page=4)

Start with a four-element dot product. For `[2, -3, 4, 1]` and `[-5, 6, 0, -2]`, the result is `-10 - 18 + 0 - 2 = -30`. Pack lane 0 into bits `[7:0]` and lane 3 into `[31:24]`. The two words in this example are `0x0104FD02` and `0xFE0006FB`. Each byte slice must be interpreted as signed. A signed 16-bit value can hold each product. Extend products to 32 bits before summing so four products of `(-128) × (-128)` produce `65536` exactly.

Each row uses four packed word pairs. Sum the four partial results to get one output, and repeat for all four rows. The complete layer has 16 packed transactions and 64 individual products.

### Session 1 checkpoint

Start by decoding one byte. In signed 8-bit two's complement, a byte with its top bit set represents its unsigned value minus 256. For example, `8'hFF` is unsigned 255 and signed −1. A hexadecimal literal records the bit pattern. Its interpretation determines the numerical value used in arithmetic.

Predict the unsigned and signed values of `8'hFD`, then predict its product with `8'h06` when both operands are signed. Check the prediction together before moving to four-byte packing and the reference calculation. When setting up XSim, use the existing standalone `alu_tb` as the smoke test. It has no dependency on pipeline writeback or on the dot-product design.

The first checkpoint produced `253` unsigned, `-3` signed, and `-18` after multiplication by `6`. The packing exercise put `[6, -3, 0, 1]` into `32'h0100FD06` with lane 0 in bits `[7:0]`.

### First reference check

Use `[6, -3, 0, 1]` and `[-2, 4, 7, 5]` as the first input pair. Predict the sum of the four products by hand. The proposed reference will read the two unpacked signed byte arrays, extend each operand to a signed 32-bit value, and add the four products to a signed 32-bit sum initialized to zero. Compare the result with the hand calculation. Keeping packing out of the reference lets this calculation serve as an independent check of the packed datapath later.

The hand calculation was `-12 - 12 + 0 + 5 = -19`. XSim 2025.2 passed both `alu_tb` and [the first reference testbench](../project/project.srcs/sim_1/new/int8_reference_tb.sv). The reference uses separate 32-bit signed assignments to make sign extension visible before multiplication. The original reference-only check finished at simulated time zero because it had no clock or timed events.

### Reference accumulation boundary

Use `8'sh80` for every signed byte in both arrays. One product `(-128) × (-128)` is `16384`, which fits in a signed 16-bit value. Four products sum to `65536`, one above the signed 17-bit maximum. Run the original mixed-sign case and this boundary case through the same reference calculation. The checks expect `-19` and `65536`, respectively.

XSim 2025.2 reported both expected results. The testbench uses one task for both checks and initializes the sum on each call. That lets each case start from zero even when the previous result was negative. These two checks complete Session 1's reference calculation. Session 2 starts with the packed datapath interface and signed byte extraction.

### Session 2 first step — extract one signed lane

The proposed arithmetic interface takes two packed 32-bit words and returns one signed 32-bit dot product. Start by extracting lane 1 from both words. With lane 0 at the low byte, lane 1 uses bits `[15:8]`. A SystemVerilog part-select is unsigned. Assign the selected bits to a same-width `logic signed [7:0]` signal so later arithmetic uses the signed byte value. For the focused check, use `32'h0100FD06` and `32'h050704FE`. The selected bytes are `FD` and `04`, with signed values of `-3` and `4`. Their product is `-12`. Review the extraction before building the other lanes or the adder tree.

The learner chose `assign lane_a = data_A[15:8];` for the first operand. A standalone XSim probe confirmed that the slice displays as `FD` in hex and `253` in unsigned decimal. After assignment to the signed byte and extension to 32 bits, it displays as `-3`. This probe checked extraction and sign extension for the first operand. The two-operand multiply belongs to the next check.

### Session 2 second step — multiply one signed lane

Build a combinational `int8_lane_product` module. It takes two signed 8-bit operands and produces a signed 16-bit product. Every signed byte product fits within 16 bits. The future `int8_dot4` module will select the bytes and connect one copy of this multiplier per lane. For this step the testbench selects lane 1 from two packed fixture words and drives the multiplier. Check `FD × 04 = -12` to verify signed interpretation and `80 × 80 = 16384` to verify the result keeps the full product width. The inputs and product settle without a clock.

XSim 2025.2 passed both cases in [the lane testbench](../project/project.srcs/sim_1/new/int8_lane_product_tb.sv). The continuous assignment updates the product when either signed byte changes. The testbench waits one simulated nanosecond after each input change to let combinational updates settle before checking the value. That delay belongs to the testbench. The next step is to widen the lane products before adding them together.

### Session 2 third step — add four lane products

Build a combinational `int8_dot4` module with two packed 32-bit inputs and one signed 32-bit output. A generate loop connects four instances of `int8_lane_product`. Lane `i` reads eight bits starting at bit `8*i`. Sign-extend each 16-bit product to 32 bits before adding pairs `(0 + 1)` and `(2 + 3)`, then add the two partial sums. Two maximum products sum to `32768`, which needs 17 signed bits. Widening before addition prevents overflow in those intermediate sums.

Extend the reference testbench to compare the packed module against the reference computed directly from signed arrays. Check the known mixed-sign and boundary vectors, then use one active input lane at a time with distinct weights. A lane mismatch would select the wrong weight. Include an all-zero input to verify the result when no lane contributes.

XSim 2025.2 passed all seven cases in [the reference comparison](../project/project.srcs/sim_1/new/int8_reference_tb.sv) and both checks in the one-lane testbench. The testbench packs bytes with concatenation, while the module unpacks them with an indexed part-select. The generate loop creates four hardware instances during elaboration. Each addition is combinational. These tests check arithmetic correctness. The clocked wrappers are needed for cycle measurements.

### Session 3 first step — register the four-lane result

Use `request_valid` and `request_ready` to accept two packed operands on a rising edge, and `response_valid` and `response_ready` to consume the result on a rising edge. The four-lane datapath evaluates the input words before the request edge. On acceptance, capture its result and raise `response_valid`. The earliest response handshake is the next rising edge. Hold the result and validity until the sink accepts the response. For this first interface, no new request is accepted while a response is pending, including the edge that consumes it.

Use synchronous active-low reset, matching the CPU convention. Clear response validity on reset and keep request readiness low while reset is asserted. The stored result has meaning only when `response_valid` is high. The first test checks reset, acceptance and result visibility, a stalled response while a new request is offered, and acceptance of that request after the first result is consumed. The one-lane baseline will reuse this handshake and advance through four products on successive clock edges.

The [clocked testbench](../project/project.srcs/sim_1/new/int8_dot4_clocked_tb.sv) passed in XSim 2025.2. While the sink stalled the `-19` response, the source offered an input pair whose result was `65536`. The registered output stayed at `-19` and `request_ready` stayed low. Once the first result was consumed, the next request was accepted on the following edge and produced `65536`. The always-ready case has one cycle from acceptance to response transfer. This is a cycle count for this interface, independent of FPGA timing closure.

### Session 3 second step — reuse one multiplier

Build `int8_dot4_serial` with the same ports and handshake as the clocked four-lane design. In `IDLE`, accept one request, capture both packed words, and clear the accumulator and two-bit lane index. In `WORK`, use the index to select a signed byte from each saved word, multiply the bytes with one instance of `int8_lane_product`, sign-extend the product to 32 bits, and add it to the accumulator. The fourth work edge adds lane 3 and changes the state to `RESPONSE`. In `RESPONSE`, hold the accumulator as the result until the sink accepts it. Reset returns to `IDLE`.

If the request is accepted on edge N, the four work edges are N+1 through N+4. A ready sink can consume the result on N+5. The focused test checks that no result is offered during the first three work edges, that captured operands survive live input changes, and that a pending result holds even when a second request is waiting. It also checks that the accumulator starts at zero for the second request.

The [serial testbench](../project/project.srcs/sim_1/new/int8_dot4_serial_tb.sv) passed in XSim 2025.2. It saw `-19` after four work edges despite changing the live inputs during the calculation, and `65536` from the following request. The always-ready case took five cycles from request acceptance to response transfer. The next step is to drive the same full layer through both designs and measure elapsed cycles using the same rules.

### Session 4 — benchmark the full dense layer

Drive both variants with one testbench task. For column `c` and row `r`, define the signed input as `2*c - 13` and the weight as `((r + 2)*(c + 3)) % 17 - 8`. These deterministic fixtures exercise mixed signs and let the benchmark be rerun without external data. Pack each row into four transactions. Compute expected partial sums and row totals from the original arrays and check both variants against them.

Keep the sink ready and offer the next request at the falling edge after the previous response transfers. Count cycles by subtracting the edge index at the first request handshake from the edge index at the last response handshake. Also check the latency of each transaction. With the current interfaces, the predicted totals are `15 × 2 + 1 = 31` cycles for four lanes and `15 × 6 + 5 = 95` cycles for one lane. The difference comes from the four work edges per serial request. The measurement covers the hardware request/response window. Packing, row accumulation, and data movement are handled outside the measured hardware datapath.

The [benchmark testbench](../project/project.srcs/sim_1/new/int8_layer_benchmark_tb.sv) passed in XSim 2025.2. Both variants produced `[-128, -166, -272, -174]`. All 16 partial results per variant matched the reference, and the measured counts matched the predicted 31 and 95 cycles. That is 64 fewer cycles, or about 67% fewer elapsed cycles for the four-lane variant. A hardware runtime comparison also needs post-route clock timing for the two builds.

To repeat the simulation, run these PowerShell commands from the repository root with the Vivado `bin` directory on `PATH`.

```powershell
$rtl = 'project/project.srcs/sources_1/new'
$tb = 'project/project.srcs/sim_1/new'
xvlog -sv "$rtl/int8_lane_product.sv" "$rtl/int8_dot4.sv" "$rtl/int8_dot4_clocked.sv" "$rtl/int8_dot4_serial.sv" "$tb/int8_layer_benchmark_tb.sv"
xelab int8_layer_benchmark_tb -s int8_layer_benchmark_tb
xsim int8_layer_benchmark_tb -runall
```

The final simulation line from the testbench should read `INT8 dense-layer benchmark passed`.

### Session 5 — compare FPGA implementation

Use one timing fixture and synthesize it twice for `xc7k70tfbv676-1`. A parameter selects the serial or four-lane DUT. The same input registers launch the packed operands and control signals in each build. The same output registers capture the response so Vivado keeps the result observable. This fixture exposes registered observation signals for the FPGA experiment. The cycle benchmark continues to drive the original DUT interfaces directly.

Apply a 20 ns clock period to both builds as a first common target. Use the same assumed I/O delays on the fixture ports and record post-route setup and hold slack and utilization. These delays define a comparison context, since there is no specific board interface in the experiment. Record which paths the clock constrains before interpreting the timing report. If both builds meet timing at 20 ns, multiply the XSim cycles by that period to compare kernel times at 50 MHz. [Vivado timing summary](https://docs.amd.com/r/2025.2-English/ug906-vivado-design-analysis/Report-Timing-Summary)

Vivado 2025.2 routed both variants with zero routing errors. Both met setup, hold, and pulse-width timing at the tested 20 ns period. The timing checks reported zero unconstrained internal endpoints and zero missing I/O delays.

| Datapath | Slice LUTs | Slice registers | DSPs | Worst setup slack | Worst hold slack | Kernel time at 50 MHz |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| One lane | 120 | 202 | 0 | +9.060 ns | +0.048 ns | 1.90 µs |
| Four lanes | 280 | 120 | 0 | +8.953 ns | +0.072 ns | 0.62 µs |

The counts are for the full timing fixture and DUT. The serial design retains the two packed operand words and controls a lane counter across multiple cycles. Vivado mapped the 8-bit multipliers to logic in both builds. At the common tested clock period, the four-lane design takes 64 fewer cycles and uses 160 more LUTs. These times combine the XSim cycle counts with the tested clock period. The worst setup paths in both builds ended at fixture output ports, so their slack characterizes this timing context. A maximum clock-frequency claim would require a tighter target and another implementation run.

To generate the implementation reports from the repository root, put the Vivado `bin` directory on `PATH` and run the following PowerShell commands. Each variant has its own working directory for logs and reports.

```powershell
$scriptPath = (Resolve-Path 'project/measure_int8.tcl').Path
foreach ($variant in @('parallel', 'serial')) {
    $run = New-Item -ItemType Directory -Force -Path "project/int8-implementation.sim/$variant"
    Push-Location -LiteralPath $run.FullName
    try {
        vivado -mode batch -notrace -source $scriptPath -tclargs $variant
        if ($LASTEXITCODE -ne 0) { throw "Vivado failed for $variant" }
    } finally {
        Pop-Location
    }
}
```

## Proposed standalone design

Use the same clocked interface for both versions. A request handshake accepts two packed 32-bit operands. A response handshake returns one signed 32-bit partial sum. Use one outstanding request at a time for the initial comparison. Specify reset, when the request is accepted, and how the response is held until consumed in the step note before implementing the wrapper.

| Variant | Work per request | Design question |
| --- | --- | --- |
| One lane | Capture both words, select one byte pair per work cycle, and accumulate across four work cycles. | How many cycles does reusing one multiplier cost? |
| Four lanes | Evaluate the four signed products in parallel and combine them with pairwise adds. Use one registered result step as the first design. | Is the reduction in cycles worth the extra logic and any longer critical path? |

Reuse the same SystemVerilog driver and scoreboard. Let the driver feed the same packed operands in the same order to each unit and accumulate the partial sums into the four row results. Keep the arithmetic function separate from the four-lane handshake wrapper so the CPU can reuse it with its own stage registers.

## Verification and measurement

1. Write a reference using simple signed multiplication and addition, then check the hand-computed example. For the full layer, compute the reference from the original signed arrays before packing so a packing mistake can fail the comparison.
2. Test zero operands, mixed signs, `-128` and `127`, and identical `-128` values in all four lanes. Test each lane individually with distinct values to expose byte-order mistakes. Add a deterministic set of mixed inputs once the directed checks pass.
3. Verify reset, a response held under backpressure, and consecutive transactions. Compare every partial result and all four final sums. Put a timeout on the driver so a missing handshake reports a failure.
4. Record single-request latency as the difference between request and response handshake cycle indices. Count elapsed cycles from the first request handshake to the last response handshake with the same always-ready sink and driver policy for both variants. Include all 16 transactions and any handshake gaps. Label this *standalone kernel cycles*. The testbench performs row accumulation and supplies prepacked data. Report the excluded packing, data-memory traffic, and row accumulation explicitly.
5. For FPGA measurements, use separate builds with the same project part (`xc7k70tfbv676-1`), comparable registered boundaries, clock constraint, and implementation settings. Keep the output observable so Vivado keeps the datapath. Record LUTs, flip-flops, DSPs, and timing slack after routing. If both variants meet timing at the same tested period, compare elapsed time at that period. If testing different periods, report the actual timing-closed period for each and multiply it by its measured cycle count. The XSim clock stimulus alone does not establish hardware clock speed. [Vivado timing signoff guide](https://docs.amd.com/r/en-US/ug906-vivado-design-analysis/Verifying-Timing-Signoff)

## Two-week schedule

| Session | Work | Checkpoint before moving on |
| --- | --- | --- |
| 1 | Run a small XSim smoke test. Review signed byte packing, hand-calculate the example, and agree on the request/response behavior. Make the unpacked reference. | The reference gives `-30` for the example and `65536` for the all-`-128` case. |
| 2 | Build the four-lane arithmetic function and test it on directed inputs. | Each lane, each sign combination, and the positive extreme pass. |
| 3 | Build the one-lane datapath and the common transaction interface. | Both variants match at the transaction boundary. Reset and a delayed response pass. |
| 4 | Feed the 4×16 workload through both variants and record the first cycle comparison. | Four outputs match the independent reference and the cycle-count window is reproducible. |
| 5 | Freeze a passing standalone demo. Try matching Vivado builds and start a draft results table. | The demo reruns from a documented procedure. Save reports or record the specific build blocker. |
| 6 | Review fetch and write a pipeline-aware smoke test. Carry decode and operands into ID/EX. | PC and instruction pairing are correct, and decode handles the first arithmetic example. |
| 7 | Pass results through EX/MEM and MEM/WB. Verify writes from independent instructions before testing hazards. | Expected register results commit in order. Invalid entries and x0 writes have no effect. |
| 8 | Add forwarding and check consecutive dependencies, priority when two older instructions target the same register, and operands read while WB updates the register file. | The arithmetic regression passes for both independent and dependent sequences. |
| 9 | If Session 8 passes, add and verify scalar `MUL` and one custom packed dot-product instruction in separate steps. Start with a four-element CPU check. Otherwise use this session for the standalone reports and demo. | Both instruction sequences produce the same result, or the standalone results are ready to publish. |
| 10 | Rerun the demo, publish measured results in the README, capture one annotated waveform, and rehearse the explanation. | A reader can reproduce the comparison and identify what the numbers include. |

The CPU testbench on `main` checks fetch, stage behavior, and architectural writeback. The `single_cycle` branch retains the reference core and its arithmetic test.

## CPU integration and later work

The first CPU benchmark runs a four-term dot product two ways on the same pipeline. The program prepares sign-extended scalar operands and two packed registers, then uses four `MUL` and three `ADD` instructions for the scalar kernel and one `DOT4` for the packed kernel. Both produce `-19`, and an immediate consumer of `DOT4` produces `-18`. The XSim windows run from the first kernel fetch edge through final writeback, with 10 elapsed cycles for scalar and 4 for packed. Setup and the consumer check are outside both windows. These results measure CPU cycles in behavioral simulation. A CPU implementation run is needed to measure clock timing.

To rerun in Vivado, open `project.xpr`, select `riscv_dot4_tb` as the simulation top, and run Behavioral Simulation. The Tcl console should print `CPU DOT4 benchmark passed: result -19, scalar 10 cycles, packed 4 cycles`. The [pipeline study note](13-pipeline-architecture.md#session-9-second-step--packed-dot4-in-the-cpu) describes the custom encoding and where it connects to EX.

The full packed 4×16 CPU check extends the four-element benchmark. Data memory, a branch loop, and a benchmark that includes loads and packing are possible extensions.

## Session 10 — demo and waveform

Rerun the standalone dense-layer benchmark and the CPU instruction benchmark. Capture the CPU clock, fetch address, write enable, destination, and result in XSim. Mark each kernel's first fetch and its result writeback by sampling the signals immediately before the rising edges. Place the two windows on the same scale so the reader can count the elapsed clock periods. Show the matching `-19` values and the following write of `-18` as a check of forwarding.

Both benchmarks passed on the final RTL in XSim 2025.2. The [annotated waveform](figures/cpu-dot4-waveform.png) was derived from the captured signal values. Each row starts at its own first fetch, so the horizontal axis measures elapsed periods within a kernel. The scalar result reaches `x14` at period 10. The packed result reaches `x15` at period 4, and the immediately dependent `ADDI` writes `x16=-18` one period later.

To inspect the same signals in Vivado, open Behavioral Simulation with `riscv_dot4_tb` as the top. The [saved waveform configuration](../project/riscv_dot4_tb_behav.wcfg) selects the clock, fetch address, cycle counters, and writeback signals. It displays the result in signed decimal and opens near the final writebacks. The first scalar instruction is at byte address `92` and `DOT4` is at byte address `120`. A writeback is visible on a rising edge when `wb_write_enable` is already high and `memwb_rd` selects the destination.

For a walkthrough, start with the four matching dense-layer outputs. The standalone parallel datapath used 31 cycles compared with 95 for one multiplier reused across four lanes. At their common post-route-tested 50 MHz target, the cycle counts imply 0.62 µs and 1.90 µs, with 160 more LUTs for the parallel build. Then show the CPU waveform and explain how a custom instruction reduced one four-element dot product from seven instructions to one. The CPU result measures 10 versus 4 elapsed cycles in XSim, with operand setup outside both windows.

## Follow-on — verify the full packed layer on the CPU

Reuse the existing CPU and the same deterministic fixture as the standalone benchmark. Prepare the four packed input words once and keep them in `x1` through `x4`. For each row, prepare one packed weight word at a time in `x10`. Write the first `DOT4` result into the row's accumulator in `x12` through `x15`. For the next three chunks, write the partial result to `x11` and add it to the accumulator with the immediately following `ADD`. This gives four `DOT4` and three `ADD` operations per row and exercises forwarding from the packed instruction into register-register addition.

Generate straight-line instructions from the testbench using the existing fixture helpers. Use a separate simulation top for this full-layer check so the original benchmark keeps its exact measurement window. The full-layer check verifies the CPU's architectural register outputs against the standalone reference values `[-128, -166, -272, -174]`. The scalar comparison for this workload would need an agreed input preparation or memory strategy.

XSim 2025.2 matched all four reference outputs in `x12` through `x15`. The original four-element benchmark still passed at 10 and 4 cycles. To rerun the full-layer check in Vivado, set `riscv_dot4_layer_tb` as the simulation top, run Behavioral Simulation, then choose **Run All** to reach the final result. The Tcl console should print `CPU packed INT8 dense-layer check passed`. The new check verifies correctness with an unrolled program that prepares its inputs through instructions. A full-layer performance comparison should account for how both kernels load or prepare operands.

## Learning workflow for each step

Use Thai for explanations and discussion in chat. Keep repository documentation and study notes in English. Repeat the following four phases for each small change.

1. **Understand.** Start with the goal and one concept. Work through a small example by hand, then explain or predict the behavior in your own words.
2. **Plan.** Agree on the interface, expected behavior, design choice, and first check. Record them in the English study note and review them together before writing RTL.
3. **Build.** Work on the agreed change and run the focused test. Ask AI for hints and review of signedness, signal widths, valid bits, or edge timing. If XSim fails, start with the first failing check and the relevant waveform signals.
4. **Look back.** Compare the result with your prediction. Record what happened, what changed, and why the test catches the issue. Explain one takeaway in your own words before moving to the next major concept.
