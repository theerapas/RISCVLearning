`timescale 1ns / 1ps

module int8_lane_product (
    input  logic signed [7:0]  lane_a,
    input  logic signed [7:0]  lane_b,
    output logic signed [15:0] product
);
    assign product = lane_a * lane_b;
endmodule
