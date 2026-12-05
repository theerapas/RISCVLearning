`timescale 1ns / 1ps

module riscv_dot4_tb;
    logic clk = 1'b0;
    logic rst_n = 1'b0;
    logic [31:0] instr_rdata;
    logic [31:0] instr_addr;
    logic [31:0] instructions [0:63];
    int instruction_count = 0;
    int scalar_pc;
    int packed_pc;
    int scalar_start = -1;
    int packed_start = -1;
    int scalar_cycles = -1;
    int packed_cycles = -1;

    always #5 clk = ~clk;

    riscv_cpu dut (
        .clk(clk),
        .rst_n(rst_n),
        .instr_rdata(instr_rdata),
        .instr_addr(instr_addr)
    );

    always_comb begin
        instr_rdata = 32'h00000013; // nop
        if (instr_addr[31:2] < instruction_count)
            instr_rdata = instructions[instr_addr[7:2]];
    end

    function automatic logic [31:0] addi(
        input logic [4:0] rd, rs1,
        input logic [11:0] immediate
    );
        return {immediate, rs1, 3'b000, rd, 7'b0010011};
    endfunction

    function automatic logic [31:0] r_type(
        input logic [6:0] opcode, funct7,
        input logic [4:0] rd, rs1, rs2
    );
        return {funct7, rs2, rs1, 3'b000, rd, opcode};
    endfunction

    task automatic append_instruction(input logic [31:0] instruction);
        instructions[instruction_count] = instruction;
        instruction_count++;
    endtask

    task automatic prepare_packed_word(input logic [4:0] rd, input logic [31:0] word);
        append_instruction(addi(rd, 5'd0, {4'b0, word[31:24]}));
        for (int lane = 2; lane >= 0; lane--) begin
            // Multiply by x17 (256) to make room for the next byte.
            append_instruction(r_type(7'h33, 7'h01, rd, rd, 5'd17));
            append_instruction(addi(rd, rd, {4'b0, word[8 * lane +: 8]}));
        end
    endtask

    initial begin
        // Prepare [6, -3, 0, 1] and [-2, 4, 7, 5] in scalar and packed form.
        append_instruction(addi(5'd1, 5'd0, 12'd6));
        append_instruction(addi(5'd2, 5'd0, -12'sd3));
        append_instruction(addi(5'd3, 5'd0, 12'd0));
        append_instruction(addi(5'd4, 5'd0, 12'd1));
        append_instruction(addi(5'd5, 5'd0, -12'sd2));
        append_instruction(addi(5'd6, 5'd0, 12'd4));
        append_instruction(addi(5'd7, 5'd0, 12'd7));
        append_instruction(addi(5'd8, 5'd0, 12'd5));
        append_instruction(addi(5'd17, 5'd0, 12'd256));
        prepare_packed_word(5'd9, 32'h0100FD06);
        prepare_packed_word(5'd10, 32'h050704FE);

        scalar_pc = 4 * instruction_count;
        append_instruction(r_type(7'h33, 7'h01, 5'd11, 5'd1, 5'd5));  // mul x11, x1, x5
        append_instruction(r_type(7'h33, 7'h01, 5'd12, 5'd2, 5'd6));  // mul x12, x2, x6
        append_instruction(r_type(7'h33, 7'h00, 5'd11, 5'd11, 5'd12)); // add x11, x11, x12
        append_instruction(r_type(7'h33, 7'h01, 5'd12, 5'd3, 5'd7));  // mul x12, x3, x7
        append_instruction(r_type(7'h33, 7'h00, 5'd11, 5'd11, 5'd12)); // add x11, x11, x12
        append_instruction(r_type(7'h33, 7'h01, 5'd12, 5'd4, 5'd8));  // mul x12, x4, x8
        append_instruction(r_type(7'h33, 7'h00, 5'd14, 5'd11, 5'd12)); // add x14, x11, x12

        packed_pc = 4 * instruction_count;
        append_instruction(r_type(7'h0B, 7'h00, 5'd15, 5'd9, 5'd10)); // dot4 x15, x9, x10
        append_instruction(addi(5'd16, 5'd15, 12'd1));                // addi x16, x15, 1

        @(negedge clk);
        rst_n = 1'b1;
        for (int edge_index = 0; edge_index < instruction_count + 4; edge_index++) begin
            @(posedge clk);
            if (instr_addr == scalar_pc)
                scalar_start = edge_index;
            if (instr_addr == packed_pc)
                packed_start = edge_index;

            // Sample the values used by writeback before pipeline registers update.
            if (dut.wb_write_enable && dut.memwb_rd == 5'd14)
                scalar_cycles = edge_index - scalar_start;
            if (dut.wb_write_enable && dut.memwb_rd == 5'd15)
                packed_cycles = edge_index - packed_start;
        end
        #1;

        if (dut.rf.registers[14] !== -32'sd19 || dut.rf.registers[15] !== -32'sd19)
            $fatal(1, "Dot products must both be -19, got scalar %0d and packed %0d",
                   $signed(dut.rf.registers[14]), $signed(dut.rf.registers[15]));
        if (dut.rf.registers[16] !== -32'sd18)
            $fatal(1, "The ADDI immediately after DOT4 must produce -18");
        if (scalar_start < 0 || packed_start < 0 || scalar_cycles != 10 || packed_cycles != 4)
            $fatal(1, "Expected 10 scalar and 4 packed cycles, got %0d and %0d", scalar_cycles, packed_cycles);

        $display("CPU DOT4 benchmark passed: result -19, scalar %0d cycles, packed %0d cycles",
                 scalar_cycles, packed_cycles);
        $finish;
    end
endmodule
