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
    localparam logic [2:0] ALU_MUL = 3'b101;
    localparam logic [2:0] EX_DOT4 = 3'b110;

    logic id_is_addi;
    logic id_is_add;
    logic id_is_mul;
    logic id_is_dot4;
    logic id_uses_rs2;
    logic id_valid;
    logic [4:0] id_rs1;
    logic [4:0] id_rs2;
    logic [31:0] rf_rs1_value;
    logic [31:0] rf_rs2_value;
    logic [31:0] id_rs1_value;
    logic [31:0] id_rs2_value;
    logic [31:0] id_immediate;

    logic idex_valid;
    logic [31:0] idex_pc;
    logic [4:0] idex_rs1;
    logic [4:0] idex_rs2;
    logic [31:0] idex_rs1_value;
    logic [31:0] idex_rs2_value;
    logic [4:0] idex_rd;
    logic [31:0] idex_immediate;
    logic [2:0] idex_alu_op;
    logic idex_use_imm;
    logic idex_reg_write;

    logic [31:0] ex_rs1_value;
    logic [31:0] ex_rs2_value;
    logic [31:0] ex_operand_b;
    logic [31:0] ex_alu_result;
    logic signed [31:0] ex_dot4_result;
    logic [31:0] ex_result;

    logic exmem_valid;
    logic [31:0] exmem_result;
    logic [4:0] exmem_rd;
    logic exmem_reg_write;
    logic exmem_can_forward;

    logic memwb_valid;
    logic [31:0] memwb_result;
    logic [4:0] memwb_rd;
    logic memwb_reg_write;
    logic wb_write_enable;
    logic memwb_can_forward;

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
    assign id_is_add = (ifid_instr[6:0] == 7'b0110011) && (ifid_instr[14:12] == 3'b000)
                       && (ifid_instr[31:25] == 7'b0000000);
    assign id_is_mul = (ifid_instr[6:0] == 7'b0110011) && (ifid_instr[14:12] == 3'b000)
                       && (ifid_instr[31:25] == 7'b0000001);
    assign id_is_dot4 = (ifid_instr[6:0] == 7'b0001011) && (ifid_instr[14:12] == 3'b000)
                        && (ifid_instr[31:25] == 7'b0000000);
    assign id_uses_rs2 = id_is_add || id_is_mul || id_is_dot4;
    assign id_valid = ifid_valid && (id_is_addi || id_uses_rs2);
    assign id_rs1 = ifid_instr[19:15];
    assign id_rs2 = id_uses_rs2 ? ifid_instr[24:20] : 5'd0;

    immediate_generator imm_gen (
        .instruction(ifid_instr),
        .immediate(id_immediate)
    );

    register_file rf (
        .clk(clk),
        .write_enable(wb_write_enable),
        .write_address(memwb_rd),
        .write_data(memwb_result),
        .read_address1(id_rs1),
        .read_address2(id_rs2),
        .read_data1(rf_rs1_value),
        .read_data2(rf_rs2_value)
    );

    // ID captures its operand on the same edge that WB updates the register file.
    assign id_rs1_value = (memwb_can_forward && memwb_rd == id_rs1) ? memwb_result : rf_rs1_value;
    assign id_rs2_value = (memwb_can_forward && memwb_rd == id_rs2) ? memwb_result : rf_rs2_value;

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            idex_valid <= 1'b0;
        end else begin
            idex_valid <= id_valid;
            if (id_valid) begin
                idex_pc <= ifid_pc;
                idex_rs1 <= id_rs1;
                idex_rs2 <= id_rs2;
                idex_rs1_value <= id_rs1_value;
                idex_rs2_value <= id_rs2_value;
                idex_rd <= ifid_instr[11:7];
                idex_immediate <= id_immediate;
                if (id_is_dot4)
                    idex_alu_op <= EX_DOT4;
                else if (id_is_mul)
                    idex_alu_op <= ALU_MUL;
                else
                    idex_alu_op <= ALU_ADD;
                idex_use_imm <= id_is_addi;
                idex_reg_write <= 1'b1;
            end
        end
    end

    assign exmem_can_forward = exmem_valid && exmem_reg_write && exmem_rd != 5'd0;
    assign memwb_can_forward = wb_write_enable && memwb_rd != 5'd0;

    always_comb begin
        ex_rs1_value = idex_rs1_value;
        ex_rs2_value = idex_rs2_value;
        // EX/MEM holds the newest older instruction when both destinations match.
        if (exmem_can_forward && exmem_rd == idex_rs1)
            ex_rs1_value = exmem_result;
        else if (memwb_can_forward && memwb_rd == idex_rs1)
            ex_rs1_value = memwb_result;

        if (exmem_can_forward && exmem_rd == idex_rs2)
            ex_rs2_value = exmem_result;
        else if (memwb_can_forward && memwb_rd == idex_rs2)
            ex_rs2_value = memwb_result;
    end

    assign ex_operand_b = idex_use_imm ? idex_immediate : ex_rs2_value;

    alu execute_alu (
        .data_a(ex_rs1_value),
        .data_b(ex_operand_b),
        .op_control(idex_alu_op),
        .data_out(ex_alu_result)
    );

    int8_dot4 execute_dot4 (
        .packed_a(ex_rs1_value),
        .packed_b(ex_operand_b),
        .dot_product(ex_dot4_result)
    );

    assign ex_result = (idex_alu_op == EX_DOT4) ? ex_dot4_result : ex_alu_result;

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

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            memwb_valid <= 1'b0;
        end else begin
            memwb_valid <= exmem_valid;
            if (exmem_valid) begin
                memwb_result <= exmem_result;
                memwb_rd <= exmem_rd;
                memwb_reg_write <= exmem_reg_write;
            end
        end
    end

    assign wb_write_enable = rst_n && memwb_valid && memwb_reg_write;

endmodule
