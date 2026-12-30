`timescale 1ns/1ps

module lbist_controller #(
    parameter PATTERN_COUNT_WIDTH = 16,
    parameter SCAN_LENGTH = 0
)(
    input  wire clk,
    input  wire rst_n,
    input  wire lbist_start,
    input  wire [PATTERN_COUNT_WIDTH-1:0] pattern_count,
    output reg  lbist_active,
    output reg  prpg_enable,
    output reg  misr_enable,
    output reg  compare_enable,
    output reg  lbist_done
);
    localparam IDLE = 3'd0, INIT = 3'd1, RUN = 3'd2, COMPARE = 3'd3,
               DONE = 3'd4, CAPTURE = 3'd5, UNLOAD = 3'd6;
    localparam SHIFT_WIDTH = (SCAN_LENGTH > 1) ? $clog2(SCAN_LENGTH) : 1;
    localparam integer LAST_INDEX = (SCAN_LENGTH > 0) ? SCAN_LENGTH-1 : 0;
    localparam [SHIFT_WIDTH-1:0] LAST_BIT = LAST_INDEX[SHIFT_WIDTH-1:0];
    reg [2:0] state;
    reg [PATTERN_COUNT_WIDTH-1:0] remaining;
    reg [SHIFT_WIDTH-1:0] bit_index;
    reg response_valid;

    // Edit: latch the request once. Consume the final pattern on the 1 to 0 transition.
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state          <= IDLE;
            remaining      <= 0;
            bit_index      <= 0;
            response_valid <= 1'b0;
        end else begin
            case (state)
                IDLE: if (lbist_start) begin
                    remaining      <= pattern_count;
                    bit_index      <= 0;
                    response_valid <= 1'b0;
                    state          <= INIT;
                end
                INIT: state <= (remaining == 0) ? COMPARE : RUN;
                RUN: begin
                    if (SCAN_LENGTH == 0) begin
                        remaining <= remaining - 1'b1;
                        if (remaining == 1)
                            state <= COMPARE;
                    end else if (bit_index == LAST_BIT) begin
                        bit_index <= 0;
                        state     <= CAPTURE;
                    end else
                        bit_index <= bit_index + 1'b1;
                end
                // Edit: one functional edge per scan pattern. Unload the final response too.
                CAPTURE: begin
                    remaining      <= remaining - 1'b1;
                    response_valid <= 1'b1;
                    state          <= (remaining == 1) ? UNLOAD : RUN;
                end
                UNLOAD: begin
                    if (bit_index == LAST_BIT)
                        state <= COMPARE;
                    else
                        bit_index <= bit_index + 1'b1;
                end
                COMPARE: state <= DONE;
                DONE: if (!lbist_start) state <= IDLE;
                default: state <= IDLE;
            endcase
        end
    end

    always @(*) begin
        lbist_active   = (state != IDLE) && (state != DONE);
        prpg_enable    = (state == RUN);
        // Edit: exclude the unknown initial chain contents from the signature.
        misr_enable    = ((state == RUN) && ((SCAN_LENGTH == 0) || response_valid))
                       || (state == UNLOAD);
        compare_enable = (state == COMPARE);
        lbist_done     = (state == DONE);
    end
endmodule
