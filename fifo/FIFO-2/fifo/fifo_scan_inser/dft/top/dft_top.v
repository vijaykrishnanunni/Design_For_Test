`timescale 1ns/1ps

// Edit: renamed top.v to match the module name.

module dft_top #(
    parameter DATA_WIDTH = 16,
    parameter ADDR_WIDTH = 4,
    parameter PATTERN_COUNT_WIDTH = 16,
    parameter MISR_WIDTH = 16,
    parameter [MISR_WIDTH-1:0] MISR_POLY = 16'hB400,
    // Edit: replace the placeholder with the reference for 32 patterns and seed ACE1.
    parameter [MISR_WIDTH-1:0] GOLDEN_SIG = 16'h9DE8,
    parameter IR_WIDTH = 4,
    parameter IDCODE_VALUE = 32'h1234_ABCD
)(
    input  wire wr_clk,
    input  wire wr_rst_n,
    input  wire user_wr_en,
    input  wire [DATA_WIDTH-1:0] user_wr_data,
    output wire full,
    input  wire rd_clk,
    input  wire rd_rst_n,
    input  wire rd_en,
    output wire [DATA_WIDTH-1:0] rd_data,
    output wire empty,
    input  wire tck,
    input  wire trst_n,
    input  wire tms,
    input  wire tdi,
    output wire tdo
);
    localparam WR_CHAIN_LEN = 4 * (ADDR_WIDTH + 1);
    localparam CONFIG_BITS = PATTERN_COUNT_WIDTH + 16;
    localparam RESULT_BITS = MISR_WIDTH + 2;
    wire test_rst_n = trst_n && wr_rst_n && rd_rst_n;
    wire scan_en_wr, scan_in_wr, scan_out_wr;
    wire scan_en_rd, scan_in_rd, scan_out_rd;
    wire start_tck;
    wire [PATTERN_COUNT_WIDTH-1:0] count_tck;
    wire [15:0] seed_tck;
    reg pending_tck, done_tck;
    reg [RESULT_BITS-1:0] result_tck;
    reg [CONFIG_BITS-1:0] config_tck;
    wire [RESULT_BITS-1:0] synced_result;
    wire [CONFIG_BITS-1:0] synced_config;

    jtag_top #(
        .IR_WIDTH(IR_WIDTH), .IDCODE_VALUE(IDCODE_VALUE),
        .PATTERN_COUNT_WIDTH(PATTERN_COUNT_WIDTH), .MISR_WIDTH(MISR_WIDTH)
    ) u_jtag_top (
        .tck(tck), .trst_n(trst_n), .tms(tms), .tdi(tdi), .tdo(tdo),
        .scan_en_wr(scan_en_wr), .scan_in_wr(scan_in_wr), .scan_out_wr(scan_out_wr),
        .scan_en_rd(scan_en_rd), .scan_in_rd(scan_in_rd), .scan_out_rd(scan_out_rd),
        .lbist_start(start_tck), .pattern_count(count_tck), .lbist_seed(seed_tck),
        .lbist_active(pending_tck), .lbist_done(done_tck),
        .bist_fail(result_tck[MISR_WIDTH+1]), .bist_pass(result_tck[MISR_WIDTH]),
        .misr_signature(result_tck[MISR_WIDTH-1:0])
    );

    // Edit: hold one command until its response arrives. A busy start cannot overwrite it.
    wire launch = start_tck && !pending_tck;
    wire start_event, complete_event;
    reg start_wr, complete_tck;
    always @(posedge tck or negedge test_rst_n) begin
        if (!test_rst_n) begin
            pending_tck  <= 1'b0;
            done_tck     <= 1'b0;
            config_tck   <= 0;
            result_tck   <= 0;
            complete_tck <= 1'b0;
        end else begin
            complete_tck <= complete_event;
            if (launch) begin
                pending_tck <= 1'b1;
                done_tck    <= 1'b0;
                config_tck  <= {seed_tck, count_tck};
                result_tck  <= 0;
            end else if (complete_tck && pending_tck) begin
                pending_tck <= 1'b0;
                done_tck    <= 1'b1;
                result_tck  <= synced_result;
            end
        end
    end

    cdc_pulse_sync u_cdc_lbist_start (
        .src_clk(tck), .src_rst_n(test_rst_n), .src_pulse(launch),
        .dst_clk(wr_clk), .dst_rst_n(test_rst_n), .dst_pulse(start_event)
    );
    cdc_2ff_sync #(.WIDTH(CONFIG_BITS)) u_config (
        .dst_clk(wr_clk), .dst_rst_n(test_rst_n), .din(config_tck), .dout(synced_config)
    );

    wire active_wr, done_wr, pass_wr, fail_wr;
    wire [MISR_WIDTH-1:0] signature_wr;
    wire [DATA_WIDTH-1:0] prpg_data, fifo_data;
    wire prpg_en, fifo_en, lbist_shift, lbist_si;
    reg done_q;

    // Edit: allow an extra receiving clock for the stable command and result buses.
    always @(posedge wr_clk or negedge test_rst_n) begin
        if (!test_rst_n) begin
            start_wr <= 1'b0;
            done_q   <= 1'b0;
        end else begin
            start_wr <= start_event;
            done_q   <= done_wr;
        end
    end

    // Edit: enable write-chain load, functional capture and unload for a real DUT response.
    lbist_top #(
        .PATTERN_COUNT_WIDTH(PATTERN_COUNT_WIDTH), .DATA_WIDTH(DATA_WIDTH),
        .MISR_WIDTH(MISR_WIDTH), .MISR_POLY(MISR_POLY), .GOLDEN_SIG(GOLDEN_SIG),
        .SCAN_LENGTH(WR_CHAIN_LEN)
    ) u_lbist_top (
        .clk(wr_clk), .rst_n(test_rst_n), .lbist_start(start_wr),
        .pattern_count(synced_config[PATTERN_COUNT_WIDTH-1:0]),
        .lbist_seed(synced_config[CONFIG_BITS-1:PATTERN_COUNT_WIDTH]),
        .lbist_active(active_wr), .lbist_done(done_wr),
        .bist_pass(pass_wr), .bist_fail(fail_wr), .misr_signature(signature_wr),
        .fifo_wr_data(prpg_data), .fifo_wr_en(prpg_en), .misr_data_in(scan_out_wr),
        .scan_en_wr(lbist_shift), .scan_in_wr(lbist_si)
    );

    // Edit: cross the completion event separately. Publish the final signature only once.
    cdc_pulse_sync u_complete (
        .src_clk(wr_clk), .src_rst_n(test_rst_n), .src_pulse(done_wr && !done_q),
        .dst_clk(tck), .dst_rst_n(test_rst_n), .dst_pulse(complete_event)
    );
    cdc_2ff_sync #(.WIDTH(RESULT_BITS)) u_result (
        .dst_clk(tck), .dst_rst_n(test_rst_n),
        .din({fail_wr, pass_wr, signature_wr}), .dout(synced_result)
    );

    test_mode_mux #(.DATA_WIDTH(DATA_WIDTH)) u_test_mode_mux (
        .lbist_active(active_wr), .user_wr_en(user_wr_en), .user_wr_data(user_wr_data),
        .prpg_wr_en(prpg_en), .prpg_wr_data(prpg_data),
        .fifo_wr_en(fifo_en), .fifo_wr_data(fifo_data)
    );

    // Edit: LBIST owns the write chain while active. For JTAG scan, the tester pulses
    // only the selected domain clock once per bit with TDI and Shift-DR stable.
    asy_fifo_scan #(.DATA_WIDTH(DATA_WIDTH), .ADDR_WIDTH(ADDR_WIDTH)) u_asy_fifo_scan (
        .wr_clk(wr_clk), .wr_rst_n(wr_rst_n), .wr_en(fifo_en), .wr_data(fifo_data),
        .rd_clk(rd_clk), .rd_rst_n(rd_rst_n), .rd_en(rd_en), .rd_data(rd_data),
        .full(full), .empty(empty),
        .scan_en_wr(active_wr ? lbist_shift : scan_en_wr),
        .scan_in_wr(active_wr ? lbist_si : scan_in_wr), .scan_out_wr(scan_out_wr),
        .scan_en_rd(scan_en_rd), .scan_in_rd(scan_in_rd), .scan_out_rd(scan_out_rd)
    );
endmodule
