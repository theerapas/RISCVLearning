`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 10/14/2026 08:11:49 PM
// Design Name: 
// Module Name: riscv_cpu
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


module riscv_cpu(
    input logic clk,
    input logic rst_n,
    input logic [31:0] instr_rdata,
    output logic [31:0] instr_addr
    );

    logic [31:0] next_pc;

    logic ifid_valid;
    logic [31:0] ifid_pc;
    logic [31:0] ifid_instr;

    localparam logic [2:0] ALU_ADD = 3'b000;

    logic id_is_addi;
    logic [4:0] id_rs1;
    logic [31:0] id_rs1_value;
    logic [31:0] id_immediate;

    logic idex_valid;
    logic [31:0] idex_pc;
    logic [4:0] idex_rs1;
    logic [31:0] idex_rs1_value;
    logic [4:0] idex_rd;
    logic [31:0] idex_immediate;
    logic [2:0] idex_alu_op;
    logic idex_use_imm;
    logic idex_reg_write;

    logic [31:0] ex_result;

    logic exmem_valid;
    logic [31:0] exmem_result;
    logic [4:0] exmem_rd;
    logic exmem_reg_write;

    assign next_pc = instr_addr + 32'd4;

    program_counter pc_state (
        .clk(clk),
        .rst_n(rst_n),
        .next_pc(next_pc),
        .pc(instr_addr)
    );

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            ifid_valid <= 1'b0;
        end else begin
            ifid_pc <= instr_addr;
            ifid_instr <= instr_rdata;
            ifid_valid <= 1'b1;
        end
    end

    assign id_is_addi = (ifid_instr[6:0] == 7'b0010011) && (ifid_instr[14:12] == 3'b000);
    assign id_rs1 = ifid_instr[19:15];

    immediate_generator imm_gen (
        .instruction(ifid_instr),
        .immediate(id_immediate)
    );

    register_file rf (
        .clk(clk),
        .write_enable(1'b0),
        .write_address(5'd0),
        .write_data(32'd0),
        .read_address1(id_rs1),
        .read_address2(5'd0),
        .read_data1(id_rs1_value),
        .read_data2()
    );

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            idex_valid <= 1'b0;
        end else begin
            idex_valid <= ifid_valid && id_is_addi;
            if (ifid_valid && id_is_addi) begin
                idex_pc <= ifid_pc;
                idex_rs1 <= id_rs1;
                idex_rs1_value <= id_rs1_value;
                idex_rd <= ifid_instr[11:7];
                idex_immediate <= id_immediate;
                idex_alu_op <= ALU_ADD;
                idex_use_imm <= 1'b1;
                idex_reg_write <= 1'b1;
            end
        end
    end

    alu execute_alu (
        .data_a(idex_rs1_value),
        .data_b(idex_immediate),
        .op_control(idex_alu_op),
        .data_out(ex_result)
    );

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            exmem_valid <= 1'b0;
        end else begin
            exmem_valid <= idex_valid;
            if (idex_valid) begin
                exmem_result <= ex_result;
                exmem_rd <= idex_rd;
                exmem_reg_write <= idex_reg_write;
            end
        end
    end

endmodule
