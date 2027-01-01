`timescale 1ns/1ps
`default_nettype none

// Two associative entries. The last two physical words are reserved.
// Discovery is always performed on raw physical words, even after a hit.
module lp_repair_map #(parameter integer ADDR_W = 5) (
    input  wire       clk, rst, clear,
    input  wire [1:0] bad_spare,
    input  wire       report_valid,
    input  wire [ADDR_W-1:0] report_addr,
    input  wire [ADDR_W-1:0] lookup_addr,
    output wire [ADDR_W-1:0] physical_addr,
    output reg  [1:0] valid,
    output reg  [ADDR_W-1:0] tag0, tag1,
    output reg        overflow
);
    localparam [ADDR_W-1:0] SPARE0 = {{(ADDR_W-1){1'b1}},1'b0};
    localparam [ADDR_W-1:0] SPARE1 = {ADDR_W{1'b1}};
    wire known = (valid[0] && tag0 == report_addr) ||
                 (valid[1] && tag1 == report_addr);

    always @(posedge clk) begin
        if (rst || clear) begin
            valid    <= 2'b00;
            tag0     <= {ADDR_W{1'b0}};
            tag1     <= {ADDR_W{1'b0}};
            overflow <= 1'b0;
        end else if (report_valid && report_addr < SPARE0 && !known) begin
            // An exclusive priority chain can allocate at most one spare.
            if (!valid[0] && !bad_spare[0]) begin
                valid[0] <= 1'b1;
                tag0     <= report_addr;
            end else if (!valid[1] && !bad_spare[1]) begin
                valid[1] <= 1'b1;
                tag1     <= report_addr;
            end else begin
                overflow <= 1'b1;
            end
        end
    end

    assign physical_addr = (valid[0] && tag0 == lookup_addr) ? SPARE0 :
                           (valid[1] && tag1 == lookup_addr) ? SPARE1 :
                           lookup_addr;
endmodule
`default_nettype wire
