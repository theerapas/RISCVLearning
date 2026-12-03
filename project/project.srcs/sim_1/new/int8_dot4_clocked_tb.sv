`timescale 1ns / 1ps

module int8_dot4_clocked_tb;
    logic clk = 1'b0;
    logic rst_n = 1'b0;
    logic request_valid = 1'b0;
    logic request_ready;
    logic [31:0] packed_a = 32'd0;
    logic [31:0] packed_b = 32'd0;
    logic response_valid;
    logic response_ready = 1'b0;
    logic signed [31:0] dot_product;

    always #5 clk = ~clk;

    int8_dot4_clocked dut (
        .clk(clk),
        .rst_n(rst_n),
        .request_valid(request_valid),
        .request_ready(request_ready),
        .packed_a(packed_a),
        .packed_b(packed_b),
        .response_valid(response_valid),
        .response_ready(response_ready),
        .dot_product(dot_product)
    );

    initial begin
        @(posedge clk);
        #1;
        if ({request_ready, response_valid} !== 2'b00)
            $fatal(1, "Reset must block requests and clear response validity");

        @(negedge clk);
        rst_n = 1'b1;
        request_valid = 1'b1;
        packed_a = 32'h0100FD06;
        packed_b = 32'h050704FE;
        #1;
        if (request_ready !== 1'b1)
            $fatal(1, "Idle datapath must be ready after reset");

        @(posedge clk);
        #1;
        if ({request_ready, response_valid} !== 2'b01 || dot_product !== -32'sd19)
            $fatal(1, "First request must register a response of -19");

        @(negedge clk);
        packed_a = 32'h80808080;
        packed_b = 32'h80808080;
        @(posedge clk);
        #1;
        if ({request_ready, response_valid} !== 2'b01 || dot_product !== -32'sd19)
            $fatal(1, "Stalled response must hold its value and block the next request");

        @(negedge clk);
        response_ready = 1'b1;
        @(posedge clk);
        #1;
        if ({request_ready, response_valid} !== 2'b10)
            $fatal(1, "Consuming the response must reopen the request interface");

        @(posedge clk);
        #1;
        if ({request_ready, response_valid} !== 2'b01 || dot_product !== 32'sd65536)
            $fatal(1, "Second request must register a response of 65536");

        @(negedge clk);
        request_valid = 1'b0;
        @(posedge clk);
        #1;
        if ({request_ready, response_valid} !== 2'b10)
            $fatal(1, "Consuming the second response must return the datapath to idle");

        $display("Clocked INT8 dot product checks passed");
        $finish;
    end
endmodule
