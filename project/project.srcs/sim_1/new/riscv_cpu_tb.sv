`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 10/14/2026 10:46:13 PM
// Design Name: 
// Module Name: riscv_cpu_tb
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module riscv_cpu_tb();
    logic clk = 1'b0;
    logic rst_n;
    logic [31:0] instr_rdata;
    logic [31:0] instr_addr;
    logic forwarding_program = 1'b0;

    riscv_cpu dut (
        .clk(clk),
        .rst_n(rst_n),
        .instr_rdata(instr_rdata),
        .instr_addr(instr_addr)
    );

    always #5 clk = ~clk;

    always_comb begin
        if (forwarding_program) begin
            case (instr_addr)
                32'd0:  instr_rdata = 32'h00500193; // addi x3, x0, 5
                32'd4:  instr_rdata = 32'h00718193; // addi x3, x3, 7
                32'd8:  instr_rdata = 32'h00118213; // addi x4, x3, 1
                32'd16: instr_rdata = 32'h00220293; // addi x5, x4, 2
                32'd20: instr_rdata = 32'h00900313; // addi x6, x0, 9
                32'd32: instr_rdata = 32'h00330393; // addi x7, x6, 3
                32'd36: instr_rdata = 32'h00700013; // addi x0, x0, 7
                32'd40: instr_rdata = 32'h00100413; // addi x8, x0, 1
                32'd44: instr_rdata = 32'h00200493; // addi x9, x0, 2
                32'd56: instr_rdata = 32'h00900533; // add x10, x0, x9
                32'd60: instr_rdata = 32'h00400593; // addi x11, x0, 4
                32'd64: instr_rdata = 32'h00900593; // addi x11, x0, 9
                32'd68: instr_rdata = 32'h00B58633; // add x12, x11, x11
                32'd72: instr_rdata = 32'hFFD00693; // addi x13, x0, -3
                32'd76: instr_rdata = 32'h00700713; // addi x14, x0, 7
                32'd80: instr_rdata = 32'h02E687B3; // mul x15, x13, x14
                32'd84: instr_rdata = 32'h00E78833; // add x16, x15, x14
                32'd88: instr_rdata = 32'h02D688B3; // mul x17, x13, x13
                default: instr_rdata = 32'h00000013; // nop
            endcase
        end else begin
            case (instr_addr)
                32'd0:  instr_rdata = 32'h00C00093; // addi x1, x0, 12
                32'd4:  instr_rdata = 32'h00A00113; // addi x2, x0, 10
                32'd8:  instr_rdata = 32'h002081B3; // add x3, x1, x2
                32'd12: instr_rdata = 32'h40208233; // sub x4, x1, x2
                32'd16: instr_rdata = 32'h0020F2B3; // and x5, x1, x2
                32'd20: instr_rdata = 32'h0020E333; // or x6, x1, x2
                32'd24: instr_rdata = 32'h0020C3B3; // xor x7, x1, x2
                32'd28: instr_rdata = 32'h00700013; // addi x0, x0, 7
                32'd32: instr_rdata = 32'h06300093; // addi x1, x0, 99
                default: instr_rdata = 32'h00000013; // nop
            endcase
        end
    end

    task automatic check_fetch(
        input logic [31:0] expected_pc,
        input logic [31:0] expected_instr
    );
        @(posedge clk);
        #1;
        if (dut.ifid_valid !== 1'b1)
            $fatal(1, "IF/ID must be valid after fetching PC %0d", expected_pc);
        if (dut.ifid_pc !== expected_pc || dut.ifid_instr !== expected_instr)
            $fatal(1, "IF/ID got PC %0d and instruction %h, expected PC %0d and instruction %h",
                   dut.ifid_pc, dut.ifid_instr, expected_pc, expected_instr);
        if (instr_addr !== (expected_pc + 32'd4))
            $fatal(1, "Fetch address is %0d, expected %0d", instr_addr, expected_pc + 32'd4);
    endtask

    task automatic check_reset;
        @(posedge clk);
        #1;
        if (instr_addr !== 32'd0 || dut.ifid_valid !== 1'b0)
            $fatal(1, "Reset got PC %0d and IF/ID valid %b, expected both zero",
                   instr_addr, dut.ifid_valid);
        if (dut.idex_valid !== 1'b0)
            $fatal(1, "Reset must invalidate ID/EX");
        if (dut.exmem_valid !== 1'b0)
            $fatal(1, "Reset must invalidate EX/MEM");
        if (dut.memwb_valid !== 1'b0 || dut.wb_write_enable !== 1'b0)
            $fatal(1, "Reset must invalidate MEM/WB and block writes");
    endtask

    task automatic check_pending_write(
        input logic [4:0] expected_rd,
        input logic [31:0] expected_result
    );
        if (dut.memwb_valid !== 1'b1 || dut.wb_write_enable !== 1'b1)
            $fatal(1, "MEM/WB must have a pending write for x%0d", expected_rd);
        if (dut.memwb_rd !== expected_rd || dut.memwb_result !== expected_result)
            $fatal(1, "MEM/WB got x%0d = %0d, expected x%0d = %0d",
                   dut.memwb_rd, dut.memwb_result, expected_rd, expected_result);
    endtask

    task automatic check_execute(
        input logic [4:0] expected_rd,
        input logic [31:0] expected_result
    );
        if (dut.exmem_valid !== 1'b1 || dut.exmem_reg_write !== 1'b1)
            $fatal(1, "EX/MEM must carry a valid register write for x%0d", expected_rd);
        if (dut.exmem_rd !== expected_rd || dut.exmem_result !== expected_result)
            $fatal(1, "EX/MEM got x%0d = %0d, expected x%0d = %0d",
                   dut.exmem_rd, dut.exmem_result, expected_rd, expected_result);
    endtask

    task automatic check_addi_decode(
        input logic [31:0] expected_pc,
        input logic [4:0] expected_rd,
        input logic [31:0] expected_immediate
    );
        if (dut.idex_valid !== 1'b1 || dut.idex_pc !== expected_pc)
            $fatal(1, "Expected a valid ID/EX entry for PC %0d, got valid %b and PC %0d",
                   expected_pc, dut.idex_valid, dut.idex_pc);
        if (dut.idex_rs1 !== 5'd0 || dut.idex_rs1_value !== 32'd0)
            $fatal(1, "ADDI at PC %0d must read x0 as zero", expected_pc);
        if (dut.idex_rd !== expected_rd || dut.idex_immediate !== expected_immediate)
            $fatal(1, "ADDI at PC %0d decoded rd %0d and immediate %h, expected rd %0d and immediate %h",
                   expected_pc, dut.idex_rd, dut.idex_immediate, expected_rd, expected_immediate);
        if (dut.idex_alu_op !== 3'b000 || dut.idex_use_imm !== 1'b1 || dut.idex_reg_write !== 1'b1)
            $fatal(1, "ADDI at PC %0d must select add, use the immediate, and request writeback", expected_pc);
    endtask

    task automatic check_register(
        input logic [4:0] register_index,
        input logic [31:0] expected_value
    );
        if (dut.rf.registers[register_index] !== expected_value)
            $fatal(1, "CPU got x%0d = %h, expected %h",
                   register_index, dut.rf.registers[register_index], expected_value);
    endtask

    initial begin
        rst_n = 1'b0;
        check_reset();
        @(negedge clk);
        rst_n = 1'b1;
        check_fetch(32'd0, 32'h00C00093);
        if ({dut.idex_valid, dut.exmem_valid, dut.memwb_valid} !== 3'b000)
            $fatal(1, "The later pipeline stages must still be bubbles on the first fetch edge");
        check_fetch(32'd4, 32'h00A00113);
        check_addi_decode(32'd0, 5'd1, 32'd12);
        if (dut.exmem_valid !== 1'b0)
            $fatal(1, "EX/MEM must still be a bubble when the first ADDI enters ID/EX");
        check_fetch(32'd8, 32'h002081B3);
        check_addi_decode(32'd4, 5'd2, 32'd10);
        check_execute(5'd1, 32'd12);
        check_fetch(32'd12, 32'h40208233);
        if (dut.idex_valid !== 1'b1 || dut.idex_pc !== 32'd8 || dut.idex_use_imm !== 1'b0
            || {dut.idex_rs1, dut.idex_rs2, dut.idex_rd} !== {5'd1, 5'd2, 5'd3})
            $fatal(1, "ADD at PC 8 must decode x1 and x2 as sources and x3 as the destination");
        if (dut.ex_rs1_value !== 32'd12 || dut.ex_operand_b !== 32'd10)
            $fatal(1, "ADD must forward x1 from MEM/WB and x2 from EX/MEM");
        check_execute(5'd2, 32'd10);
        check_pending_write(5'd1, 32'd12);
        if (dut.rf.registers[1] === 32'd12)
            $fatal(1, "x1 must wait for the writeback edge after entering MEM/WB");
        check_fetch(32'd16, 32'h0020F2B3);
        if (dut.idex_valid !== 1'b0)
            $fatal(1, "Unsupported SUB at PC 12 must become a bubble in ID/EX");
        check_execute(5'd3, 32'd22);
        check_pending_write(5'd2, 32'd10);
        if (dut.rf.registers[1] !== 32'd12 || dut.rf.registers[2] === 32'd10)
            $fatal(1, "The first writeback edge must commit x1 before x2");
        check_fetch(32'd20, 32'h0020E333);
        if (dut.exmem_valid !== 1'b0)
            $fatal(1, "The SUB bubble must propagate into EX/MEM");
        if (dut.rf.registers[2] !== 32'd10)
            $fatal(1, "The next writeback edge must commit x2 = 10");
        check_pending_write(5'd3, 32'd22);
        check_fetch(32'd24, 32'h0020C3B3);
        check_register(5'd3, 32'd22);
        if (dut.memwb_valid !== 1'b0 || dut.wb_write_enable !== 1'b0)
            $fatal(1, "A bubble in MEM/WB must disable the register-file write port");

        repeat (4) @(posedge clk);
        #1;
        check_pending_write(5'd0, 32'd7);
        @(posedge clk);
        #1;
        if (dut.id_rs1_value !== 32'd0)
            $fatal(1, "x0 must still read as zero after an attempted write");
        check_pending_write(5'd1, 32'd99);

        @(negedge clk);
        rst_n = 1'b0;
        forwarding_program = 1'b1;
        check_reset();
        if (dut.rf.registers[1] !== 32'd12 || dut.rf.registers[2] !== 32'd10)
            $fatal(1, "Reset must cancel the pending x1 write and preserve committed values");
        @(negedge clk);
        rst_n = 1'b1;
        check_fetch(32'd0, 32'h00500193);

        if ({dut.idex_valid, dut.exmem_valid, dut.memwb_valid} !== 3'b000)
            $fatal(1, "The later stages must still be empty on the first fetch after restarting");

        $display("CPU ADDI and ADD pipeline checks passed");

        // PC 68 is fetched on edge 18 and writes back on edge 22.
        repeat (21) @(posedge clk);
        #1;
        check_register(5'd3, 32'd12);
        check_register(5'd4, 32'd13);
        check_register(5'd5, 32'd15);
        check_register(5'd7, 32'd12);
        check_register(5'd8, 32'd1);
        check_register(5'd9, 32'd2);
        check_register(5'd10, 32'd2);
        check_register(5'd12, 32'd18);
        $display("CPU two-source forwarding checks passed");

        // Five more instructions follow PC 68, ending with the second MUL.
        repeat (5) @(posedge clk);
        #1;
        check_register(5'd15, -32'sd21);
        check_register(5'd16, -32'sd14);
        check_register(5'd17, 32'd9);
        $display("CPU scalar MUL checks passed");
        $finish;
    end
endmodule
