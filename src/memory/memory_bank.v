`timescale 1ns/1ps
`default_nettype none
// Always-on inactivity timer. The memory contents are retained in sleep.
// Reset initializes control, never the storage array. Synchronous inputs only.
module memory_bank #(
    parameter integer ROW_BITS = 6
) (
    input  wire clk, rst, access, we,
    input  wire [ROW_BITS-1:0] addr,
    input  wire [7:0] wdata,
    output reg  [7:0] q,
    output wire idle, sleep
);
    reg [7:0] mem [0:(1<<ROW_BITS)-1];
    wire hit = access && !rst;
    power_ctrl timer(.clk(clk),.rst(rst),.access(access),.idle(idle),.sleep(sleep));
    // Isolate the bank from unrelated address and data transitions.
    wire [ROW_BITS-1:0] row = hit ? addr : {ROW_BITS{1'b0}};
    wire [7:0] din = (hit && we) ? wdata : 8'b0;
    wire bank_clk;
`ifdef LP_XILINX
    // A request bypasses the timeout in time for the very first rising edge.
    // Use the 7-series clock buffer, never a combinational gate on clk.
    wire run_clock = !rst && (access || !sleep);
    BUFGCE #(.SIM_DEVICE("7SERIES")) u_clock (.I(clk), .CE(run_clock), .O(bank_clk));
`else
    // Portable mode uses the parent clock and synchronous RAM enables only.
    assign bank_clk = clk;
`endif
    always @(posedge bank_clk) begin
        if (hit) begin
            if (we) mem[row] <= din;
            else    q <= mem[row];
        end
    end
endmodule
`default_nettype wire
