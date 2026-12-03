`timescale 1ns / 1ps

module int8_dot4_clocked (
    input  logic clk,
    input  logic rst_n,
    input  logic request_valid,
    output logic request_ready,
    input  logic [31:0] packed_a,
    input  logic [31:0] packed_b,
    output logic response_valid,
    input  logic response_ready,
    output logic signed [31:0] dot_product
);
    logic signed [31:0] combinational_result;

    int8_dot4 datapath (
        .packed_a(packed_a),
        .packed_b(packed_b),
        .dot_product(combinational_result)
    );

    assign request_ready = rst_n && !response_valid;

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            response_valid <= 1'b0;
        end else if (request_valid && request_ready) begin
            dot_product <= combinational_result;
            response_valid <= 1'b1;
        end else if (response_valid && response_ready) begin
            response_valid <= 1'b0;
        end
    end
endmodule
