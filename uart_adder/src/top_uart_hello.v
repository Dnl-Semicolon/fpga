// ============================================================================
// top_uart_hello  -  Phase 1: prove the UART path works end to end.
// ----------------------------------------------------------------------------
// Sends the byte 'U' (0x55) about 10 times a second out the FPGA's TX pin.
// 0x55 = 0b01010101 -> alternating bits, the classic UART bring-up byte
// (easy to recognize, and a nice square wave if you ever scope it).
//
// Wiring: FPGA pin 19 (uart_tx) ---jumper---> board header pin BL_IO27.
//         Then open the board's COM port at 115200 8N1 -> you'll see "UUUU...".
// ============================================================================
module top_uart_hello (
    input  wire clk,        // 27 MHz crystal, pin 47
    output wire uart_tx     // serial out, pin 19 -> jumper to BL_IO27
);
    // --- Power-on reset -------------------------------------------------
    // Hold reset low for the first 8 clocks after configuration, then release.
    // Gives every flip-flop a known starting state.
    reg [3:0] por = 4'd0;
    wire rst_n = por[3];
    always @(posedge clk)
        if (!rst_n) por <= por + 1'b1;

    // --- ~10 Hz pacing tick ---------------------------------------------
    // 27 MHz / 2_700_000 = 10 sends per second. 'send' is a 1-clock pulse.
    reg [23:0] div  = 0;
    reg        send = 0;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            div <= 0; send <= 0;
        end else if (div == 24'd2_700_000 - 1) begin
            div <= 0; send <= 1'b1;
        end else begin
            div <= div + 1'b1; send <= 1'b0;
        end
    end

    // --- The transmitter ------------------------------------------------
    uart_tx #(
        .CLK_FREQ(27_000_000),
        .BAUD    (115200)
    ) u_tx (
        .clk   (clk),
        .rst_n (rst_n),
        .start (send),
        .data  (8'h55),     // 'U'
        .tx    (uart_tx),
        .busy  ()           // unused for now
    );
endmodule
