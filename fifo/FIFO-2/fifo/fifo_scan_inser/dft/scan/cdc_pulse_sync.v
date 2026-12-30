`timescale 1ns/1ps

// Edit: add the missing event crossing. Space events by at least three destination clocks.
// Resetting either side cancels in-flight events and clears both copies of the toggle.
module cdc_pulse_sync (
    input  wire src_clk,
    input  wire src_rst_n,
    input  wire src_pulse,
    input  wire dst_clk,
    input  wire dst_rst_n,
    output wire dst_pulse
);
    wire reset_n = src_rst_n && dst_rst_n;
    reg toggle;
    wire synced;
    reg previous;

    always @(posedge src_clk or negedge reset_n) begin
        if (!reset_n)
            toggle <= 1'b0;
        else if (src_pulse)
            toggle <= !toggle;
    end

    cdc_2ff_sync u_sync (
        .dst_clk(dst_clk), .dst_rst_n(reset_n), .din(toggle), .dout(synced)
    );

    always @(posedge dst_clk or negedge reset_n) begin
        if (!reset_n)
            previous <= 1'b0;
        else
            previous <= synced;
    end

    assign dst_pulse = synced ^ previous;
endmodule
