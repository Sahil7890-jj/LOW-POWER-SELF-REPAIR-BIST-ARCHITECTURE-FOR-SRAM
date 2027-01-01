`include "params.vh"
`timescale 1ns/1ps
`default_nettype none

// Boot-time destructive test and word repair. All control inputs are synchronous.
// A rising start when idle clears the previous map and has priority over user_en.
// Only a successful post-repair test makes the user interface ready.
module lp_bisr_top #(parameter integer ADDR_W = `LP_ADDR_BITS) (
    input  wire       clk, rst, start,
    input  wire       user_en, user_we,
    input  wire [ADDR_W-1:0] user_addr,
    input  wire [7:0] user_wdata,
    output wire       ready,
    output wire       user_rvalid,
    output reg        user_error,
    output wire [7:0] user_rdata,
    output wire       busy,
    output reg        done,
    output wire       fault_seen, repaired, unrepairable,
    output wire       overflow,
    output reg        verify_failed,
    output reg  [1:0] bad_spare,
    output wire [1:0] map_valid,
    output wire [ADDR_W-1:0] tag0, tag1,
    output wire [3:0] bank_en, idle, sleep
);
    localparam [ADDR_W-1:0] SPARE0 = {{(ADDR_W-1){1'b1}},1'b0};
    localparam [ADDR_W-1:0] SPARE1 = {ADDR_W{1'b1}};
    localparam [2:0] IDLE=0, START_SPARES=1, SPARES=2, START_SCAN=3,
                     SCAN=4, START_VERIFY=5, VERIFY=6;
    reg [2:0] phase;
    reg start_d;
    wire accept = !rst && !busy && start && !start_d;
    wire launch = phase == START_SPARES || phase == START_SCAN || phase == START_VERIFY;
    wire testing_spares = phase == START_SPARES;
    wire march_done, mismatch, test_en, test_we;
    wire [ADDR_W-1:0] test_addr;
    wire [7:0] test_wdata, ram_q;

    assign busy = (phase != IDLE);
    assign unrepairable = done && (overflow || verify_failed);
    assign fault_seen = (|bad_spare) || (|map_valid) || overflow || verify_failed;
    assign repaired = done && !unrepairable && (|map_valid);
    assign ready = !rst && !accept && done && !unrepairable;

    lp_march_engine #(.ADDR_W(ADDR_W)) u_test (
        .clk(clk), .rst(rst), .launch(launch),
        .first(testing_spares ? SPARE0 : {ADDR_W{1'b0}}),
        .last(testing_spares ? SPARE1 : (SPARE0-1'b1)),
        .rdata(ram_q), .done(march_done), .mismatch(mismatch),
        .en(test_en), .we(test_we), .addr(test_addr), .wdata(test_wdata)
    );

    // A spare fault blacklists a physical location. A scan fault allocates a
    // replacement. During verification a fault can only invalidate the run.
    wire report_valid = (phase == SCAN) && mismatch;
    wire [ADDR_W-1:0] lookup_addr = (phase == VERIFY) ? test_addr :
                             (ready && user_en) ? user_addr : {ADDR_W{1'b0}};
    wire [ADDR_W-1:0] mapped_addr;
    lp_repair_map #(.ADDR_W(ADDR_W)) u_map (
        .clk(clk), .rst(rst), .clear(accept), .bad_spare(bad_spare),
        .report_valid(report_valid), .report_addr(test_addr),
        .lookup_addr(lookup_addr), .physical_addr(mapped_addr),
        .valid(map_valid), .tag0(tag0), .tag1(tag1), .overflow(overflow)
    );

    // The external port can never address spare words directly.
    wire request = ready && user_en;
    wire legal = (user_addr < SPARE0);
    wire user_access = request && legal;
    wire ram_en = !rst && (busy ? test_en : user_access);
    wire ram_we = ram_en && (busy ? test_we : user_we);
    wire [ADDR_W-1:0] ram_addr = (busy && phase != VERIFY) ? test_addr : mapped_addr;
    wire [7:0] ram_d = !ram_we ? 8'b0 : busy ? test_wdata : user_wdata;
    // Decode the physical bank only AFTER selecting the replacement word.
    wire ram_valid;
    banked_memory #(.ROW_BITS(ADDR_W-2)) u_ram (
        .clk(clk), .rst(rst), .en(ram_en), .we(ram_we),
        .bank_select(ram_addr[ADDR_W-1:ADDR_W-2]),
        .addr(ram_addr[ADDR_W-3:0]), .wdata(ram_d), .rdata(ram_q),
        .rvalid(ram_valid), .bank_en(bank_en), .idle(idle), .sleep(sleep)
    );
    assign user_rvalid = ram_valid && !busy;
    assign user_rdata = user_rvalid ? ram_q : 8'b0;

    always @(posedge clk) begin
        if (rst) begin
            phase <= IDLE;
            start_d <= 1'b0;
            done <= 1'b0;
            bad_spare <= 2'b00;
            verify_failed <= 1'b0;
            user_error <= 1'b0;
        end else begin
            start_d <= start;
            user_error <= request && !legal;
            case (phase)
                IDLE: if (accept) begin
                    phase <= START_SPARES;
                    done <= 1'b0;
                    bad_spare <= 2'b00;
                    verify_failed <= 1'b0;
                end
                START_SPARES: phase <= SPARES;
                SPARES: begin
                    if (mismatch) bad_spare[test_addr[0]] <= 1'b1;
                    if (march_done) phase <= START_SCAN;
                end
                START_SCAN: phase <= SCAN;
                SCAN: if (march_done) begin
                    // march_done is registered, so even a mismatch on the
                    // very last read has updated the map before this branch.
                    if (overflow) begin
                        done <= 1'b1;
                        phase <= IDLE;
                    end else phase <= START_VERIFY;
                end
                START_VERIFY: phase <= VERIFY;
                VERIFY: begin
                    if (mismatch) verify_failed <= 1'b1;
                    if (march_done) begin
                        done <= 1'b1;
                        phase <= IDLE;
                    end
                end
                default: begin
                    phase <= IDLE;
                    done <= 1'b0;
                end
            endcase
        end
    end
endmodule
`default_nettype wire
