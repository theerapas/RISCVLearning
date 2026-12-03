`timescale 1ns / 1ps

module int8_dot4 (
    input  logic [31:0] packed_a,
    input  logic [31:0] packed_b,
    output logic signed [31:0] dot_product
);
    logic signed [31:0] wide_product [0:3];
    logic signed [31:0] sum_01;
    logic signed [31:0] sum_23;

    for (genvar lane = 0; lane < 4; lane++) begin : gen_lane
        logic signed [7:0] lane_a;
        logic signed [7:0] lane_b;
        logic signed [15:0] product;

        assign lane_a = packed_a[8 * lane +: 8];
        assign lane_b = packed_b[8 * lane +: 8];

        int8_lane_product multiplier (
            .lane_a(lane_a),
            .lane_b(lane_b),
            .product(product)
        );

        assign wide_product[lane] = product;
    end

    assign sum_01 = wide_product[0] + wide_product[1];
    assign sum_23 = wide_product[2] + wide_product[3];
    assign dot_product = sum_01 + sum_23;
endmodule
