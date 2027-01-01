`timescale 1ns/1ps
`default_nettype none

// Six March C- elements on an inclusive address range, using 00/FF bytes.
// Each read is followed by a compare-only cycle. Address and element are
// held for the SRAM's registered response. done pulses after the last compare.
module lp_march_engine #(parameter integer ADDR_W = 5) (
    input  wire       clk, rst, launch,
    input  wire [ADDR_W-1:0] first, last,
    input  wire [7:0] rdata,
    output reg        done,
    output wire       mismatch,
    output wire       en, we,
    output reg  [ADDR_W-1:0] addr,
    output wire [7:0] wdata
);
    localparam [1:0] IDLE=0, WRITE=1, READ=2, CHECK=3;
    localparam [2:0] INIT=0, UP01=1, UP10=2, DOWN01=3, DOWN10=4, FINAL0=5;
    reg [1:0] state;
    reg [2:0] element;
    reg [ADDR_W-1:0] lo, hi;

    wire down = (element == DOWN01 || element == DOWN10);
    wire end_of_range = down ? (addr == lo) : (addr == hi);
    wire expect_ones = (element == UP10 || element == DOWN10);
    wire [7:0] expected_data = {8{expect_ones}};
    assign mismatch = state == CHECK && (rdata != expected_data);
    assign en = (state == WRITE || state == READ);
    assign we = (state == WRITE);
    assign wdata = {8{element == UP01 || element == DOWN01}};

    always @(posedge clk) begin
        if (rst) begin
            state <= IDLE;
            element <= INIT;
            done <= 1'b0;
            addr <= 0;
            lo <= 0;
            hi <= 0;
        end else begin
            done <= 1'b0;
            case (state)
                IDLE: if (launch) begin
                    lo <= first;
                    hi <= last;
                    addr <= first;
                    element <= INIT;
                    state <= WRITE;
                end
                READ: state <= CHECK;
                CHECK: begin
                    if (element != FINAL0) begin
                        state <= WRITE;
                    end else if (end_of_range) begin
                        done <= 1'b1;
                        state <= IDLE;
                    end else begin
                        addr <= addr + 1'b1;
                        state <= READ;
                    end
                end
                WRITE: begin
                    if (end_of_range) begin
                        // The next element starts high for both downward passes.
                        addr <= (element == UP10 || element == DOWN01) ? hi : lo;
                        element <= element + 1'b1;
                        state <= READ;
                    end else begin
                        addr <= down ? (addr - 1'b1) : (addr + 1'b1);
                        state <= (element == INIT) ? WRITE : READ;
                    end
                end
                default: state <= IDLE;
            endcase
        end
    end
endmodule
`default_nettype wire
