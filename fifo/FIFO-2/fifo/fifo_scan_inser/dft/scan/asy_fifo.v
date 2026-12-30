`timescale 1ns/1ps

module asy_fifo #(
    parameter DATA_WIDTH = 16,
    parameter ADDR_WIDTH = 4
)(
    input  wire                  wr_clk,
    input  wire                  wr_rst_n,
    input  wire                  wr_en,
    input  wire [DATA_WIDTH-1:0] wr_data,

    input  wire                  rd_clk,
    input  wire                  rd_rst_n,
    input  wire                  rd_en,
    output reg  [DATA_WIDTH-1:0] rd_data,

    output wire                  full,
    output wire                  empty
);

    localparam DEPTH = (1 << ADDR_WIDTH);
    // Edit: invert the two high Gray bits even for a two-entry FIFO (ADDR_WIDTH = 1).
    localparam [ADDR_WIDTH:0] FULL_MASK = {2'b11, {(ADDR_WIDTH-1){1'b0}}};

    // Edit: keep the array as a memory during Yosys front-end elaboration.
    (* nomem2reg *) reg [DATA_WIDTH-1:0] mem [0:DEPTH-1];

    // Binary and Gray pointers
    reg [ADDR_WIDTH:0] wr_bin,  wr_gray;
    reg [ADDR_WIDTH:0] rd_bin,  rd_gray;

    // 2-FF synchronisers
    (* ASYNC_REG = "TRUE" *) reg [ADDR_WIDTH:0] wr_gray_sync1, wr_gray_sync2; // wr_gray -> rd domain
    (* ASYNC_REG = "TRUE" *) reg [ADDR_WIDTH:0] rd_gray_sync1, rd_gray_sync2; // rd_gray -> wr domain

    // Registered flags (FIX: no combinational loop)
    reg full_r;
    reg empty_r;

    assign full  = full_r;
    assign empty = empty_r;

    // Gray conversion
    function [ADDR_WIDTH:0] bin2gray;
        input [ADDR_WIDTH:0] b;
        begin bin2gray = (b >> 1) ^ b; end
    endfunction

    // Next pointers use registered flags -> no loop
    wire [ADDR_WIDTH:0] wr_bin_next  = (wr_en && !full_r) ? wr_bin + 1'b1 : wr_bin;
    wire [ADDR_WIDTH:0] wr_gray_next = bin2gray(wr_bin_next);

    wire [ADDR_WIDTH:0] rd_bin_next  = (rd_en && !empty_r) ? rd_bin + 1'b1 : rd_bin;
    wire [ADDR_WIDTH:0] rd_gray_next = bin2gray(rd_bin_next);

    // WRITE DOMAIN

    // Write pointers
    always @(posedge wr_clk or negedge wr_rst_n) begin
        if (!wr_rst_n) begin
            wr_bin  <= {(ADDR_WIDTH+1){1'b0}};
            wr_gray <= {(ADDR_WIDTH+1){1'b0}};
        end else begin
            wr_bin  <= wr_bin_next;
            wr_gray <= wr_gray_next;
        end
    end

    // Edit: suppress RAM writes while the write pointer is in reset.
    always @(posedge wr_clk or negedge wr_rst_n) begin
        if (wr_rst_n) begin
            if (wr_en && !full_r)
                mem[wr_bin[ADDR_WIDTH-1:0]] <= wr_data;
        end
    end

    // Sync rd_gray -> write domain
    always @(posedge wr_clk or negedge wr_rst_n) begin
        if (!wr_rst_n) begin
            rd_gray_sync1 <= {(ADDR_WIDTH+1){1'b0}};
            rd_gray_sync2 <= {(ADDR_WIDTH+1){1'b0}};
        end else begin
            rd_gray_sync1 <= rd_gray;
            rd_gray_sync2 <= rd_gray_sync1;
        end
    end

    // Full flag register (FIX: registered, uses only registered signals)
    always @(posedge wr_clk or negedge wr_rst_n) begin
        if (!wr_rst_n)
            full_r <= 1'b0;
        else
            full_r <= (wr_gray_next ==
                       (rd_gray_sync2 ^ FULL_MASK));
    end

    // READ DOMAIN

    // Read pointers + rd_data
    always @(posedge rd_clk or negedge rd_rst_n) begin
        if (!rd_rst_n) begin
            rd_bin  <= {(ADDR_WIDTH+1){1'b0}};
            rd_gray <= {(ADDR_WIDTH+1){1'b0}};
            rd_data <= {DATA_WIDTH{1'b0}};
        end else begin
            rd_bin  <= rd_bin_next;
            rd_gray <= rd_gray_next;
            if (rd_en && !empty_r)
                rd_data <= mem[rd_bin[ADDR_WIDTH-1:0]];
        end
    end

    // Sync wr_gray -> read domain
    always @(posedge rd_clk or negedge rd_rst_n) begin
        if (!rd_rst_n) begin
            wr_gray_sync1 <= {(ADDR_WIDTH+1){1'b0}};
            wr_gray_sync2 <= {(ADDR_WIDTH+1){1'b0}};
        end else begin
            wr_gray_sync1 <= wr_gray;
            wr_gray_sync2 <= wr_gray_sync1;
        end
    end

    // Empty flag register (FIX: registered, uses only registered signals)
    always @(posedge rd_clk or negedge rd_rst_n) begin
        if (!rd_rst_n)
            empty_r <= 1'b1;
        else
            empty_r <= (rd_gray_next == wr_gray_sync2);
    end

endmodule
