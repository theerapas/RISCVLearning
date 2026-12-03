`timescale 1ns / 1ps

module int8_timing_top #(
    parameter bit SERIAL = 1'b0
) (
    input  logic clk,
    input  logic rst_n,
    input  logic request_valid,
    input  logic [31:0] packed_a,
    input  logic [31:0] packed_b,
    input  logic response_ready,
    output logic observed_request_ready,
    output logic observed_response_valid,
    output logic signed [31:0] observed_dot_product
);
    logic dut_rst_n;
    logic dut_request_valid;
    logic [31:0] dut_packed_a;
    logic [31:0] dut_packed_b;
    logic dut_response_ready;
    logic dut_request_ready;
    logic dut_response_valid;
    logic signed [31:0] dut_dot_product;

    // Register both sides of the DUT for the implementation experiment.
    always_ff @(posedge clk) begin
        dut_rst_n <= rst_n;
        dut_request_valid <= request_valid;
        dut_packed_a <= packed_a;
        dut_packed_b <= packed_b;
        dut_response_ready <= response_ready;
        observed_request_ready <= dut_request_ready;
        observed_response_valid <= dut_response_valid;
        observed_dot_product <= dut_dot_product;
    end

    if (SERIAL) begin : gen_serial
        int8_dot4_serial dut (
            .clk(clk),
            .rst_n(dut_rst_n),
            .request_valid(dut_request_valid),
            .request_ready(dut_request_ready),
            .packed_a(dut_packed_a),
            .packed_b(dut_packed_b),
            .response_valid(dut_response_valid),
            .response_ready(dut_response_ready),
            .dot_product(dut_dot_product)
        );
    end else begin : gen_parallel
        int8_dot4_clocked dut (
            .clk(clk),
            .rst_n(dut_rst_n),
            .request_valid(dut_request_valid),
            .request_ready(dut_request_ready),
            .packed_a(dut_packed_a),
            .packed_b(dut_packed_b),
            .response_valid(dut_response_valid),
            .response_ready(dut_response_ready),
            .dot_product(dut_dot_product)
        );
    end
endmodule
