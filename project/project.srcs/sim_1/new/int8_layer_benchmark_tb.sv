`timescale 1ns / 1ps

module int8_layer_benchmark_tb;
    logic clk = 1'b0;
    logic rst_n = 1'b0;
    logic [1:0] request_valid = 2'b00;
    logic [1:0] request_ready;
    logic [1:0] response_valid;
    logic [31:0] packed_a [0:1];
    logic [31:0] packed_b [0:1];
    logic signed [31:0] dot_product [0:1];

    logic signed [7:0] inputs [0:15];
    logic signed [7:0] weights [0:3][0:15];
    int cycle_index = 0;

    always #5 clk = ~clk;
    always @(posedge clk) cycle_index <= cycle_index + 1;

    int8_dot4_clocked parallel_dut (
        .clk(clk),
        .rst_n(rst_n),
        .request_valid(request_valid[0]),
        .request_ready(request_ready[0]),
        .packed_a(packed_a[0]),
        .packed_b(packed_b[0]),
        .response_valid(response_valid[0]),
        .response_ready(1'b1),
        .dot_product(dot_product[0])
    );

    int8_dot4_serial serial_dut (
        .clk(clk),
        .rst_n(rst_n),
        .request_valid(request_valid[1]),
        .request_ready(request_ready[1]),
        .packed_a(packed_a[1]),
        .packed_b(packed_b[1]),
        .response_valid(response_valid[1]),
        .response_ready(1'b1),
        .dot_product(dot_product[1])
    );

    function automatic int signed reference_sum(input int row, first_column, length);
        int signed sum;
        int signed input_value;
        int signed weight_value;

        sum = 0;
        for (int c = first_column; c < first_column + length; c++) begin
            input_value = inputs[c];
            weight_value = weights[row][c];
            sum += input_value * weight_value;
        end
        return sum;
    endfunction

    task automatic run_layer(
        input int variant,
        input string design_name,
        input int expected_latency,
        input int expected_cycles
    );
        int first_request_cycle;
        int request_cycle;
        int last_response_cycle;
        int first_column;
        int signed expected_partial;
        int signed row_sum;
        int elapsed_cycles;

        for (int row = 0; row < 4; row++) begin
            row_sum = 0;
            for (int chunk = 0; chunk < 4; chunk++) begin
                first_column = 4 * chunk;
                expected_partial = reference_sum(row, first_column, 4);

                @(negedge clk);
                for (int lane = 0; lane < 4; lane++) begin
                    packed_a[variant][8 * lane +: 8] = inputs[first_column + lane];
                    packed_b[variant][8 * lane +: 8] = weights[row][first_column + lane];
                end
                request_valid[variant] = 1'b1;

                do @(posedge clk); while (request_ready[variant] !== 1'b1);
                request_cycle = cycle_index;
                if (row == 0 && chunk == 0)
                    first_request_cycle = request_cycle;

                @(negedge clk);
                request_valid[variant] = 1'b0;

                do @(posedge clk); while (response_valid[variant] !== 1'b1);
                last_response_cycle = cycle_index;
                if (last_response_cycle - request_cycle != expected_latency)
                    $fatal(1, "%s row %0d chunk %0d latency got %0d, expected %0d",
                           design_name, row, chunk, last_response_cycle - request_cycle, expected_latency);
                if (dot_product[variant] !== expected_partial)
                    $fatal(1, "%s row %0d chunk %0d got %0d, expected %0d",
                           design_name, row, chunk, dot_product[variant], expected_partial);

                row_sum += dot_product[variant];
            end

            if (row_sum !== reference_sum(row, 0, 16))
                $fatal(1, "%s row %0d total mismatch: %0d", design_name, row, row_sum);
            $display("%s row %0d: %0d", design_name, row, row_sum);
        end

        elapsed_cycles = last_response_cycle - first_request_cycle;
        if (elapsed_cycles != expected_cycles)
            $fatal(1, "%s layer took %0d cycles, expected %0d", design_name, elapsed_cycles, expected_cycles);
        $display("%s: 16 requests, %0d cycles per response, %0d elapsed cycles",
                 design_name, expected_latency, elapsed_cycles);
    endtask

    initial begin
        for (int column = 0; column < 16; column++) begin
            inputs[column] = 2 * column - 13;
            for (int row = 0; row < 4; row++)
                weights[row][column] = ((row + 2) * (column + 3)) % 17 - 8;
        end

        @(negedge clk);
        rst_n = 1'b1;
        run_layer(0, "Four lanes", 1, 31);
        run_layer(1, "One lane", 5, 95);
        $display("INT8 dense-layer benchmark passed");
        $finish;
    end

    initial begin
        #3000;
        $fatal(1, "INT8 dense-layer benchmark timed out");
    end
endmodule
