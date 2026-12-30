`timescale 1ns/1ps

module jtag_dr #(
    parameter IR_WIDTH = 4,
    parameter IDCODE_VALUE = 32'h1234_ABCD,
    parameter PATTERN_COUNT_WIDTH = 16,
    parameter MISR_WIDTH = 16
)(
    input  wire tck,
    input  wire trst_n,
    input  wire tdi,
    input  wire capture_dr,
    input  wire shift_dr,
    input  wire update_dr,
    input  wire [IR_WIDTH-1:0] instruction,
    output wire scan_en_wr,
    output wire scan_en_rd,
    output wire scan_in_wr,
    output wire scan_in_rd,
    input  wire scan_out_wr,
    input  wire scan_out_rd,
    output reg  lbist_start,
    output reg  [PATTERN_COUNT_WIDTH-1:0] pattern_count,
    output reg  [15:0] lbist_seed,
    input  wire lbist_active,
    input  wire lbist_done,
    input  wire bist_pass,
    input  wire bist_fail,
    input  wire [MISR_WIDTH-1:0] misr_signature,
    output reg  dr_tdo
);
    // Edit: keep the default 34-bit command and 20-bit status layouts when widths are 16.
    localparam CTRL_BITS = PATTERN_COUNT_WIDTH + 18;
    localparam STATUS_BITS = MISR_WIDTH + 4;
    localparam [IR_WIDTH-1:0] IDCODE = 1, SCAN_WR = 2, SCAN_RD = 3,
                              LBIST_CTRL = 4, LBIST_STATUS = 5;
    reg bypass_reg;
    reg [31:0] idcode_shift;
    reg [CTRL_BITS-1:0] lbist_ctrl_shift;
    reg [STATUS_BITS-1:0] lbist_status_shift;

    always @(posedge tck or negedge trst_n) begin
        if (!trst_n) begin
            bypass_reg         <= 1'b0;
            idcode_shift       <= IDCODE_VALUE;
            lbist_ctrl_shift   <= 0;
            lbist_status_shift <= 0;
        end else if (capture_dr) begin
            case (instruction)
                IDCODE: idcode_shift <= IDCODE_VALUE;
                // Edit: report the actual reset seed. Start is a strobe and reads as zero.
                LBIST_CTRL: lbist_ctrl_shift <= {1'b0, lbist_seed, pattern_count, 1'b0};
                LBIST_STATUS: lbist_status_shift <=
                    {bist_fail, bist_pass, lbist_done, lbist_active, misr_signature};
                default: bypass_reg <= 1'b0;
            endcase
        end else if (shift_dr) begin
            case (instruction)
                IDCODE: idcode_shift <= {tdi, idcode_shift[31:1]};
                LBIST_CTRL: lbist_ctrl_shift <= {tdi, lbist_ctrl_shift[CTRL_BITS-1:1]};
                LBIST_STATUS: lbist_status_shift <= {tdi, lbist_status_shift[STATUS_BITS-1:1]};
                default: bypass_reg <= tdi;
            endcase
        end
    end

    // Edit: commit the complete command on the falling edge in Update-DR.
    always @(negedge tck or negedge trst_n) begin
        if (!trst_n) begin
            lbist_start   <= 1'b0;
            pattern_count <= 0;
            lbist_seed    <= 16'hACE1;
        end else begin
            lbist_start <= 1'b0;
            if (update_dr && instruction == LBIST_CTRL) begin
                lbist_start   <= lbist_ctrl_shift[0];
                pattern_count <= lbist_ctrl_shift[PATTERN_COUNT_WIDTH:1];
                lbist_seed    <= lbist_ctrl_shift[PATTERN_COUNT_WIDTH+1 +: 16];
            end
        end
    end

    assign scan_en_wr = shift_dr && (instruction == SCAN_WR);
    assign scan_en_rd = shift_dr && (instruction == SCAN_RD);
    assign scan_in_wr = tdi;
    assign scan_in_rd = tdi;

    always @(*) begin
        case (instruction)
            IDCODE: dr_tdo = idcode_shift[0];
            SCAN_WR: dr_tdo = scan_out_wr;
            SCAN_RD: dr_tdo = scan_out_rd;
            LBIST_CTRL: dr_tdo = lbist_ctrl_shift[0];
            LBIST_STATUS: dr_tdo = lbist_status_shift[0];
            default: dr_tdo = bypass_reg;
        endcase
    end
endmodule
