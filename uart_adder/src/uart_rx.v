// ============================================================================
// uart_rx  -  minimal 8N1 UART receiver
// ----------------------------------------------------------------------------
// Recovers bytes from a serial line that has NO clock of its own. We find the
// start bit, then sample each bit in the MIDDLE of its period (most tolerant
// of noise / slight baud mismatch). Emits 'data' + a 1-clock 'valid' strobe.
//
//   idle  start  d0 .. d7  stop
//   ‾‾‾‾\__low__/--------/‾‾‾‾‾
//         ^ detect       ^ sample each bit at its midpoint
// ============================================================================
module uart_rx #(
    parameter integer CLK_FREQ = 27_000_000,
    parameter integer BAUD     = 115200
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire       rx,        // async serial in (idle high)
    output reg  [7:0] data,      // last received byte
    output reg        valid      // 1-clk pulse when 'data' is fresh
);
    localparam integer DIV = CLK_FREQ / BAUD;   // clocks per bit (234 @115200)

    // --- 2-flop synchronizer: tame the asynchronous input -----------------
    reg rx_s1 = 1'b1, rx_s2 = 1'b1;
    always @(posedge clk) begin
        rx_s1 <= rx;
        rx_s2 <= rx_s1;
    end

    localparam [1:0] S_IDLE = 0, S_START = 1, S_DATA = 2, S_STOP = 3;
    reg [1:0]  state = S_IDLE;
    reg [15:0] cnt   = 0;
    reg [2:0]  bidx  = 0;
    reg [7:0]  sh    = 0;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= S_IDLE; cnt <= 0; bidx <= 0; sh <= 0;
            data <= 0; valid <= 0;
        end else begin
            valid <= 1'b0;                  // default: no strobe
            case (state)
                S_IDLE: begin
                    cnt <= 0; bidx <= 0;
                    if (rx_s2 == 1'b0)       // line dropped -> start bit
                        state <= S_START;
                end
                // Wait to the MIDDLE of the start bit, verify it's still low.
                S_START: begin
                    if (cnt == DIV/2) begin
                        cnt <= 0;
                        if (rx_s2 == 1'b0) state <= S_DATA;  // real start
                        else               state <= S_IDLE;  // glitch, abort
                    end else cnt <= cnt + 1'b1;
                end
                // One full bit period between samples -> always mid-bit.
                S_DATA: begin
                    if (cnt == DIV-1) begin
                        cnt <= 0;
                        sh  <= {rx_s2, sh[7:1]};   // LSB first
                        if (bidx == 3'd7) state <= S_STOP;
                        else bidx <= bidx + 1'b1;
                    end else cnt <= cnt + 1'b1;
                end
                // Stop bit: one more period, then publish the byte.
                S_STOP: begin
                    if (cnt == DIV-1) begin
                        cnt   <= 0;
                        data  <= sh;
                        valid <= 1'b1;
                        state <= S_IDLE;
                    end else cnt <= cnt + 1'b1;
                end
            endcase
        end
    end
endmodule
