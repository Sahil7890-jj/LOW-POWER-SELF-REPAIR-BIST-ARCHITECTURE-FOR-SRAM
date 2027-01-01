`timescale 1ns/1ps
`default_nettype none
// Four synchronous single-port banks, each 2**ROW_BITS bytes.
// req = en && !rst. Reads return after the accepting edge, with rvalid.
// The high two address bits select the bank. The response bank is registered.
module banked_memory #(
    parameter integer ROW_BITS = 6
) (
    input  wire clk, rst, en, we,
    input  wire [1:0] bank_select,
    input  wire [ROW_BITS-1:0] addr,
    input  wire [7:0] wdata,
    output wire [7:0] rdata,
    output reg  rvalid,
    output wire [3:0] bank_en, idle, sleep
);
    wire [7:0] q [0:3];
    reg [1:0] read_bank;
    assign bank_en = (en && !rst) ? (4'b0001 << bank_select) : 4'b0000;

    always @(posedge clk) begin
        if (rst) begin
            rvalid <= 1'b0;
            read_bank <= 2'd0;
        end else begin
            rvalid <= en && !we;
            if (en && !we) read_bank <= bank_select;
        end
    end
    assign rdata = rvalid ? q[read_bank] : 8'd0;

    genvar b;
    generate
        for (b=0;b<4;b=b+1) begin : banks
            memory_bank #(.ROW_BITS(ROW_BITS)) u_bank (
                .clk(clk), .rst(rst), .access(bank_en[b]), .we(we),
                .addr(addr), .wdata(wdata), .q(q[b]),
                .idle(idle[b]), .sleep(sleep[b])
            );
        end
    endgenerate
endmodule
`default_nettype wire
