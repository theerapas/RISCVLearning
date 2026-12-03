`timescale 1ns / 1ps

module int8_dot4_serial (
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
    typedef enum logic [1:0] {IDLE, WORK, RESPONSE} state_t;
    state_t state;
    logic [31:0] saved_a;
    logic [31:0] saved_b;
    logic [1:0] lane_index;
    logic signed [7:0] lane_a;
    logic signed [7:0] lane_b;
    logic signed [15:0] product;
    logic signed [31:0] wide_product;

    assign request_ready = rst_n && (state == IDLE);
    assign response_valid = (state == RESPONSE);
    assign lane_a = saved_a[8 * lane_index +: 8];
    assign lane_b = saved_b[8 * lane_index +: 8];
    assign wide_product = product;

    int8_lane_product multiplier (
        .lane_a(lane_a),
        .lane_b(lane_b),
        .product(product)
    );

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            state <= IDLE;
        end else begin
            case (state)
                IDLE: begin
                    if (request_valid && request_ready) begin
                        saved_a <= packed_a;
                        saved_b <= packed_b;
                        lane_index <= 2'd0;
                        dot_product <= 32'sd0;
                        state <= WORK;
                    end
                end
                WORK: begin
                    dot_product <= dot_product + wide_product;
                    if (lane_index == 2'd3)
                        state <= RESPONSE;
                    else
                        lane_index <= lane_index + 2'd1;
                end
                RESPONSE: begin
                    if (response_ready)
                        state <= IDLE;
                end
                default: state <= IDLE;
            endcase
        end
    end
endmodule
