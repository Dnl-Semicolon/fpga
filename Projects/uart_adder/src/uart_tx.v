// ============================================================================
// uart_tx  -  minimal 8N1 UART transmitter
// ----------------------------------------------------------------------------
// Sends one byte when 'start' pulses high for 1 clock. 8 data bits, no parity,
// 1 stop bit ("8N1"), LSB first - the universal UART convention.
//
// A UART byte on the wire looks like this (line idles HIGH):
//
//   idle  start  d0 d1 d2 d3 d4 d5 d6 d7  stop  idle
//   ----\_____/--\--\--\--\--\--\--\--\--/-----------
//        (0)   <------ 8 data bits ----->  (1)
//
// There is no clock on the wire. Both ends just agree on the BAUD rate (bits
// per second) and sample in the middle of each bit. We make each bit last
// exactly CLK_FREQ/BAUD clock cycles -> that is the "baud generator", which is
// really just a clock divider (the same trick as a blink divider).
// ============================================================================
module uart_tx #(
    parameter integer CLK_FREQ = 27_000_000,   // system clock in Hz
    parameter integer BAUD     = 115200        // bits per second
)(
    input  wire       clk,
    input  wire       rst_n,     // active-low reset
    input  wire       start,     // pulse high 1 clk to send 'data'
    input  wire [7:0] data,      // byte to transmit (latched on start)
    output reg        tx,        // serial output (idle high)
    output reg        busy       // high while a byte is in flight
);
    // Clock cycles per bit. e.g. 27_000_000 / 115200 = 234 -> 115384 baud,
    // 0.16% off the ideal. UART tolerates ~2-3%, so this is comfortable.
    localparam integer DIV = CLK_FREQ / BAUD;

    // Tiny 4-state machine: one state per phase of the frame.
    localparam [1:0] S_IDLE = 2'd0, S_START = 2'd1, S_DATA = 2'd2, S_STOP = 2'd3;

    reg [1:0]  state = S_IDLE;
    reg [15:0] cnt   = 0;   // counts clocks within one bit (0..DIV-1)
    reg [2:0]  bidx  = 0;   // which data bit we're on (0..7)
    reg [7:0]  shreg = 0;   // the byte being shifted out

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= S_IDLE; tx <= 1'b1; busy <= 1'b0;
            cnt <= 0; bidx <= 0; shreg <= 0;
        end else begin
            case (state)
                // Wait for a request. Line held high (idle).
                S_IDLE: begin
                    tx <= 1'b1; busy <= 1'b0; cnt <= 0; bidx <= 0;
                    if (start) begin
                        shreg <= data;      // latch the byte
                        busy  <= 1'b1;
                        state <= S_START;
                    end
                end
                // Start bit: pull line LOW for one bit period.
                S_START: begin
                    tx <= 1'b0;
                    if (cnt == DIV-1) begin cnt <= 0; state <= S_DATA; end
                    else cnt <= cnt + 1'b1;
                end
                // 8 data bits, LSB first, one bit period each.
                S_DATA: begin
                    tx <= shreg[bidx];
                    if (cnt == DIV-1) begin
                        cnt <= 0;
                        if (bidx == 3'd7) state <= S_STOP;
                        else bidx <= bidx + 1'b1;
                    end else cnt <= cnt + 1'b1;
                end
                // Stop bit: line HIGH for one bit period, then idle.
                S_STOP: begin
                    tx <= 1'b1;
                    if (cnt == DIV-1) begin
                        cnt <= 0; busy <= 1'b0; state <= S_IDLE;
                    end else cnt <= cnt + 1'b1;
                end
            endcase
        end
    end
endmodule
