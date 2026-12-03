`timescale 1ns / 1ps

module int8_reference_tb;
    logic signed [7:0] inputs [0:3];
    logic signed [7:0] weights [0:3];
    logic [31:0] packed_a;
    logic [31:0] packed_b;
    logic signed [31:0] dot_product;

    int8_dot4 dut (
        .packed_a(packed_a),
        .packed_b(packed_b),
        .dot_product(dot_product)
    );

    task automatic check_dot_product(input logic signed [31:0] expected);
        logic signed [31:0] input_value;
        logic signed [31:0] weight_value;
        logic signed [31:0] sum;

        sum = 32'sd0;
        for (int lane = 0; lane < 4; lane++) begin
            input_value = inputs[lane];
            weight_value = weights[lane];
            sum = sum + input_value * weight_value;
        end

        if (sum !== expected)
            $fatal(1, "INT8 reference got %0d, expected %0d", sum, expected);

        // Append lane 0 as the lowest byte, independently of the DUT's slices.
        packed_a = {inputs[3], inputs[2], inputs[1], inputs[0]};
        packed_b = {weights[3], weights[2], weights[1], weights[0]};
        #1;
        if (dot_product !== sum)
            $fatal(1, "INT8 dot product for %h and %h got %0d, expected %0d",
                   packed_a, packed_b, dot_product, sum);

        $display("INT8 dot product matched reference: %0d", dot_product);
    endtask

    initial begin
        inputs[0] = 8'sd6;
        inputs[1] = -8'sd3;
        inputs[2] = 8'sd0;
        inputs[3] = 8'sd1;
        weights[0] = -8'sd2;
        weights[1] = 8'sd4;
        weights[2] = 8'sd7;
        weights[3] = 8'sd5;
        check_dot_product(-32'sd19);

        for (int lane = 0; lane < 4; lane++) begin
            inputs[lane] = 8'sh80;
            weights[lane] = 8'sh80;
        end
        check_dot_product(32'sd65536);

        inputs[0] = 8'sd0;
        inputs[1] = 8'sd0;
        inputs[2] = 8'sd0;
        inputs[3] = 8'sd0;
        weights[0] = 8'sd1;
        weights[1] = 8'sd2;
        weights[2] = 8'sd3;
        weights[3] = 8'sd4;
        check_dot_product(32'sd0);

        for (int lane = 0; lane < 4; lane++) begin
            inputs[lane] = -8'sd2;
            check_dot_product(-2 * (lane + 1));
            inputs[lane] = 8'sd0;
        end

        $finish;
    end
endmodule
