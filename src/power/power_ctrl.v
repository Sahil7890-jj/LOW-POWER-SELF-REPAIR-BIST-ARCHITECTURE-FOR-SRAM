`timescale 1ns/1ps
module power_ctrl(input wire clk,rst,access,output wire idle,sleep);
    localparam [5:0] IDLE_AT = 6'd20, SLEEP_AT = 6'd50;
    reg [5:0] quiet_cycles;
    assign sleep = (quiet_cycles >= SLEEP_AT);
    assign idle  = !sleep && (quiet_cycles >= IDLE_AT);

    // Saturation eliminates wraparound and stops timer activity in sleep.
    always @(posedge clk) begin
        if (rst)         quiet_cycles <= SLEEP_AT;
        else if (access) quiet_cycles <= 6'd0;
        else if (!sleep) quiet_cycles <= quiet_cycles + 1'b1;
    end

endmodule
