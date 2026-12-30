`timescale 1ns/1ps

module lbist_top #(
    parameter PATTERN_COUNT_WIDTH = 16,
    parameter DATA_WIDTH = 16,
    parameter MISR_WIDTH = 16,
    parameter [MISR_WIDTH-1:0] MISR_POLY = 16'hB400,
    parameter [MISR_WIDTH-1:0] GOLDEN_SIG = 16'h9DE8,
    parameter SCAN_LENGTH = 0
)(
    input  wire clk,
    input  wire rst_n,
    input  wire lbist_start,
    input  wire [PATTERN_COUNT_WIDTH-1:0] pattern_count,
    input  wire [15:0] lbist_seed,
    output wire lbist_active,
    output reg  lbist_done,
    output reg  bist_pass,
    output reg  bist_fail,
    output wire [MISR_WIDTH-1:0] misr_signature,
    output wire [DATA_WIDTH-1:0] fifo_wr_data,
    output wire fifo_wr_en,
    input  wire misr_data_in,
    output wire scan_en_wr,
    output wire scan_in_wr
);
    wire prpg_enable, misr_enable, compare_enable, controller_done;
    wire [15:0] prpg_word;
    wire prpg_bit;
    reg [15:0] saved_seed;
    reg active_q;
    wire init_run = lbist_active && !active_q;
    wire accept = lbist_start && !lbist_active && !controller_done;

    lbist_controller #(
        .PATTERN_COUNT_WIDTH(PATTERN_COUNT_WIDTH), .SCAN_LENGTH(SCAN_LENGTH)
    ) u_lbist_controller (
        .clk(clk), .rst_n(rst_n), .lbist_start(lbist_start), .pattern_count(pattern_count),
        .lbist_active(lbist_active), .prpg_enable(prpg_enable), .misr_enable(misr_enable),
        .compare_enable(compare_enable), .lbist_done(controller_done)
    );

    // Edit: sample the 16-bit seed on acceptance and load only during INIT, never COMPARE.
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            saved_seed <= 16'hACE1;
            active_q   <= 1'b0;
        end else begin
            if (accept)
                saved_seed <= lbist_seed;
            active_q <= lbist_active;
        end
    end

    lfsr16_prpg u_lfsr16_prpg (
        .clk(clk), .rst_n(rst_n), .enable(prpg_enable), .load_seed(init_run),
        .seed(saved_seed), .prpg_bit(prpg_bit), .prpg_word(prpg_word)
    );

    // Edit: in scan mode a pattern consists of a full serial load and one capture.
    // SCAN_LENGTH zero keeps the standalone one-response-bit-per-cycle interface.
    assign scan_en_wr = (SCAN_LENGTH != 0) && (prpg_enable || misr_enable);
    assign scan_in_wr = prpg_enable && prpg_bit;
    assign fifo_wr_en = (SCAN_LENGTH == 0) ? prpg_enable :
                        (lbist_active && !init_run && !scan_en_wr && !compare_enable);
    // Edit: map the fixed 16-bit PRPG explicitly to the requested FIFO width.
    generate
        if (DATA_WIDTH >= 16) begin : g_wide
            assign fifo_wr_data = {{(DATA_WIDTH-16){1'b0}}, prpg_word};
        end else begin : g_narrow
            assign fifo_wr_data = prpg_word[DATA_WIDTH-1:0];
        end
    endgenerate

    misr #(.WIDTH(MISR_WIDTH), .POLY(MISR_POLY)) u_misr (
        .clk(clk), .rst_n(rst_n), .clear(init_run), .enable(misr_enable),
        .data_in(misr_data_in), .signature(misr_signature)
    );

    wire [MISR_WIDTH-1:0] unused_golden;
    wire unused_match, unused_mismatch, pass_now, fail_now;
    lbist_result_block #(.WIDTH(MISR_WIDTH), .GOLDEN_SIG(GOLDEN_SIG)) u_lbist_result_block (
        .misr_sig(misr_signature), .result_en(compare_enable), .golden_sig(unused_golden),
        .match(unused_match), .mismatch(unused_mismatch),
        .bist_pass(pass_now), .bist_fail(fail_now)
    );

    // Edit: keep a coherent result until the next accepted command, even if TCK stops.
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            lbist_done <= 1'b0;
            bist_pass  <= 1'b0;
            bist_fail  <= 1'b0;
        end else if (accept) begin
            lbist_done <= 1'b0;
            bist_pass  <= 1'b0;
            bist_fail  <= 1'b0;
        end else if (compare_enable) begin
            lbist_done <= 1'b1;
            bist_pass  <= pass_now;
            bist_fail  <= fail_now;
        end
    end
endmodule
