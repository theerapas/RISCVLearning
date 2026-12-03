`timescale 1ns / 1ps

module int8_dot4_serial_tb;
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

    int8_dot4_serial dut (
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

    task automatic check_work(input logic signed [31:0] expected);
        repeat (3) begin
            @(posedge clk);
            #1;
            if ({request_ready, response_valid} !== 2'b00)
                $fatal(1, "Serial datapath changed handshake before the fourth work edge");
        end

        @(posedge clk);
        #1;
        if ({request_ready, response_valid} !== 2'b01 || dot_product !== expected)
            $fatal(1, "Fourth work edge got %0d, expected valid result %0d", dot_product, expected);
    endtask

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
            $fatal(1, "Serial datapath must be ready after reset");

        @(posedge clk);
        #1;
        if ({request_ready, response_valid} !== 2'b00)
            $fatal(1, "Accepting a request must start work without producing a response");

        @(negedge clk);
        packed_a = 32'h80808080;
        packed_b = 32'h80808080;
        check_work(-32'sd19);

        @(posedge clk);
        #1;
        if ({request_ready, response_valid} !== 2'b01 || dot_product !== -32'sd19)
            $fatal(1, "Stalled response must hold while the next request waits");

        @(negedge clk);
        response_ready = 1'b1;
        @(posedge clk);
        #1;
        if ({request_ready, response_valid} !== 2'b10)
            $fatal(1, "Consuming the first response must return the datapath to idle");

        @(posedge clk);
        #1;
        if ({request_ready, response_valid} !== 2'b00)
            $fatal(1, "Second request must start work");
        @(negedge clk);
        request_valid = 1'b0;
        check_work(32'sd65536);

        @(posedge clk);
        #1;
        if ({request_ready, response_valid} !== 2'b10)
            $fatal(1, "A ready sink must consume the second response on the next edge");

        $display("Serial INT8 dot product checks passed");
        $finish;
    end
endmodule
