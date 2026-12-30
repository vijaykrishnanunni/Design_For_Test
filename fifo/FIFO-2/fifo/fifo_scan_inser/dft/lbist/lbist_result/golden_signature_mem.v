`timescale 1ns/1ps

module golden_signature_mem #(
    parameter WIDTH = 16,
    // Edit: reference for 32 write-chain patterns with seed ACE1 and ADDR_WIDTH 4.
    parameter [WIDTH-1:0] GOLDEN_SIG = 16'h9DE8
)(
    input  wire                  read_en,
    output reg  [WIDTH-1:0]      golden_sig
);

    always @(*) begin
        if (read_en)
            golden_sig = GOLDEN_SIG;
        else
            golden_sig = {WIDTH{1'b0}};
    end

endmodule
