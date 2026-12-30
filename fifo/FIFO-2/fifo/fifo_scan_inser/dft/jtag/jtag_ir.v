`timescale 1ns/1ps

module jtag_ir #(
    parameter IR_WIDTH = 4
)(
    input  wire tck,
    input  wire trst_n,
    input  wire tdi,
    input  wire capture_ir,
    input  wire shift_ir,
    input  wire update_ir,
    output wire ir_tdo,
    output reg [IR_WIDTH-1:0] instruction,
    input  wire test_logic_reset
);
    localparam [IR_WIDTH-1:0] IDCODE = {{(IR_WIDTH-1){1'b0}}, 1'b1};
    reg [IR_WIDTH-1:0] ir_shift;

    always @(posedge tck or negedge trst_n) begin
        if (!trst_n)
            ir_shift <= IDCODE;
        else if (capture_ir)
            ir_shift <= IDCODE;
        else if (shift_ir)
            ir_shift <= {tdi, ir_shift[IR_WIDTH-1:1]};
    end

    // Edit: publish on the falling update edge. A TMS reset also restores IDCODE.
    always @(negedge tck or negedge trst_n) begin
        if (!trst_n)
            instruction <= IDCODE;
        else if (test_logic_reset)
            instruction <= IDCODE;
        else if (update_ir)
            instruction <= ir_shift;
    end

    assign ir_tdo = ir_shift[0];
endmodule
