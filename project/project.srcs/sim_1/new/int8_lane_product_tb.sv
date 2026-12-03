`timescale 1ns / 1ps

module int8_lane_product_tb;
    logic [31:0] packed_a;
    logic [31:0] packed_b;
    logic signed [7:0] lane_a;
    logic signed [7:0] lane_b;
    logic signed [15:0] product;

    assign lane_a = packed_a[15:8];
    assign lane_b = packed_b[15:8];

    int8_lane_product dut (
        .lane_a(lane_a),
        .lane_b(lane_b),
        .product(product)
    );

    initial begin
        packed_a = 32'h0100FD06;
        packed_b = 32'h050704FE;
        #1;
        if (product !== -16'sd12)
            $fatal(1, "Mixed-sign product got %0d, expected -12", product);

        packed_a = 32'h00008000;
        packed_b = 32'h00008000;
        #1;
        if (product !== 16'sd16384)
            $fatal(1, "Boundary product got %0d, expected 16384", product);

        $display("INT8 lane product checks passed: -12 and 16384");
        $finish;
    end
endmodule
