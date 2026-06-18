// ============================================================================
// top_uart_adder  -  Phase 2: stream live "A + B = S" lines over UART.
// ----------------------------------------------------------------------------
// An 8-bit counter sweeps the operands: A = high nibble, B = low nibble.
// Every "sample" tick we:
//   1. add A + B with the 4-bit ripple-carry adder,
//   2. format "AA+BB=SS\r\n" as ASCII,
//   3. shove those 10 bytes out the UART one at a time.
//
// Wiring is unchanged from Phase 1: pin 19 --jumper--> BL_IO27, COM @ 115200.
// ============================================================================
module top_uart_adder (
    input  wire clk,        // 27 MHz, pin 47
    output wire uart_tx     // serial out, pin 19 -> BL_IO27
);
    // --- Power-on reset -------------------------------------------------
    reg [3:0] por = 4'd0;
    wire rst_n = por[3];
    always @(posedge clk)
        if (!rst_n) por <= por + 1'b1;

    // --- Sample tick: ~4 new sums per second (readable in PuTTY) --------
    localparam integer SAMPLE_DIV = 27_000_000 / 4;
    reg [23:0] sdiv   = 0;
    reg        sample = 0;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin sdiv <= 0; sample <= 0; end
        else if (sdiv == SAMPLE_DIV - 1) begin sdiv <= 0; sample <= 1'b1; end
        else begin sdiv <= sdiv + 1'b1; sample <= 1'b0; end
    end

    // Remember a tick even if we're mid-message, so we never drop one.
    reg pending = 0;
    reg clear_pending;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)            pending <= 0;
        else if (sample)       pending <= 1'b1;   // set wins over clear
        else if (clear_pending) pending <= 0;
    end

    // --- Operand sweep --------------------------------------------------
    reg  [7:0] cnt = 0;          // {A, B}
    wire [3:0] A = cnt[7:4];
    wire [3:0] B = cnt[3:0];

    // --- The adder under test -------------------------------------------
    wire [3:0] sum4;
    wire       cout;
    adder4 u_add (.a(A), .b(B), .cin(1'b0), .sum(sum4), .cout(cout));
    wire [5:0] result = {1'b0, cout, sum4};      // 0..30

    // --- ASCII helpers (values <= 30, so 2 digits) ----------------------
    function [7:0] tens(input [5:0] v); tens = "0" + (v / 10); endfunction
    function [7:0] ones(input [5:0] v); ones = "0" + (v % 10); endfunction

    // --- UART transmitter -----------------------------------------------
    reg        tx_start = 0;
    reg  [7:0] tx_data  = 0;
    wire       tx_busy;
    uart_tx #(.CLK_FREQ(27_000_000), .BAUD(115200)) u_tx (
        .clk(clk), .rst_n(rst_n),
        .start(tx_start), .data(tx_data),
        .tx(uart_tx), .busy(tx_busy)
    );

    // --- Message buffer: "AA+BB=SS\r\n" = 10 bytes ----------------------
    reg [7:0] msg [0:9];
    reg [3:0] idx = 0;

    // --- Sender FSM -----------------------------------------------------
    localparam [2:0] S_IDLE = 0, S_LOAD = 1, S_START = 2, S_BUSY = 3, S_WAIT = 4;
    reg [2:0] state = S_IDLE;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= S_IDLE; idx <= 0; cnt <= 0;
            tx_start <= 0; tx_data <= 0; clear_pending <= 0;
        end else begin
            tx_start      <= 0;     // default: no pulse
            clear_pending <= 0;
            case (state)
                S_IDLE: if (pending) state <= S_LOAD;

                S_LOAD: begin
                    msg[0] <= tens({2'b0, A}); msg[1] <= ones({2'b0, A});
                    msg[2] <= "+";
                    msg[3] <= tens({2'b0, B}); msg[4] <= ones({2'b0, B});
                    msg[5] <= "=";
                    msg[6] <= tens(result);    msg[7] <= ones(result);
                    msg[8] <= 8'h0D;           // carriage return
                    msg[9] <= 8'h0A;           // line feed
                    idx           <= 0;
                    cnt           <= cnt + 1'b1;  // advance operands for next time
                    clear_pending <= 1'b1;
                    state         <= S_START;
                end

                // Kick off one byte (only when the UART is free).
                S_START: if (!tx_busy) begin
                    tx_data  <= msg[idx];
                    tx_start <= 1'b1;
                    state    <= S_BUSY;
                end

                // Wait until the UART has actually accepted it (busy rises).
                S_BUSY: if (tx_busy) state <= S_WAIT;

                // Wait until the byte finishes (busy falls), then next byte.
                S_WAIT: if (!tx_busy) begin
                    if (idx == 4'd9) state <= S_IDLE;
                    else begin idx <= idx + 1'b1; state <= S_START; end
                end
            endcase
        end
    end
endmodule
