// ============================================================================
// top_uart_calc  -  request/response calculator (the REAL adder does the work)
// ----------------------------------------------------------------------------
// You send two hex digits (each 0..F = a 4-bit operand). The FPGA latches them,
// runs them through the SAME adder4 hardware, and transmits the answer as
// "\r\nAA+BB=SS\r\n". Non-hex bytes (space, Enter) are ignored, so in PuTTY you
// can just type e.g.  F  1  and it replies  15+01=16.
//
// Wiring (two jumpers now):
//   pin 19 (uart_tx) --> BL_IO27   (FPGA -> BL702 RX -> PC)
//   pin 20 (uart_rx) <-- BL_IO26   (PC  -> BL702 TX -> FPGA)
// ============================================================================
module top_uart_calc (
    input  wire clk,        // 27 MHz, pin 47
    input  wire uart_rx,    // serial in,  pin 20 <- BL_IO26
    output wire uart_tx     // serial out, pin 19 -> BL_IO27
);
    // --- Power-on reset -------------------------------------------------
    reg [3:0] por = 4'd0;
    wire rst_n = por[3];
    always @(posedge clk) if (!rst_n) por <= por + 1'b1;

    // --- Receiver -------------------------------------------------------
    wire [7:0] rx_byte;
    wire       rx_valid;
    uart_rx #(.CLK_FREQ(27_000_000), .BAUD(115200)) u_rx (
        .clk(clk), .rst_n(rst_n), .rx(uart_rx),
        .data(rx_byte), .valid(rx_valid)
    );

    // Decode an ASCII hex digit -> 4-bit nibble (combinational).
    wire is_dig = (rx_byte >= "0") && (rx_byte <= "9");
    wire is_up  = (rx_byte >= "A") && (rx_byte <= "F");
    wire is_lo  = (rx_byte >= "a") && (rx_byte <= "f");
    wire is_hex = is_dig | is_up | is_lo;
    wire [3:0] nib = is_dig ? (rx_byte - "0")
                   : is_up  ? (rx_byte - "A" + 8'd10)
                   :          (rx_byte - "a" + 8'd10);

    // --- The real adder -------------------------------------------------
    reg  [3:0] A = 0, B = 0;
    wire [3:0] sum4;
    wire       cout;
    adder4 u_add (.a(A), .b(B), .cin(1'b0), .sum(sum4), .cout(cout));
    wire [5:0] result = {1'b0, cout, sum4};

    // --- ASCII helpers --------------------------------------------------
    function [7:0] tens(input [5:0] v); tens = "0" + (v / 10); endfunction
    function [7:0] ones(input [5:0] v); ones = "0" + (v % 10); endfunction

    // --- Transmitter ----------------------------------------------------
    reg        tx_start = 0;
    reg  [7:0] tx_data  = 0;
    wire       tx_busy;
    uart_tx #(.CLK_FREQ(27_000_000), .BAUD(115200)) u_tx (
        .clk(clk), .rst_n(rst_n),
        .start(tx_start), .data(tx_data),
        .tx(uart_tx), .busy(tx_busy)
    );

    // --- Sender FSM state (declared before the parser uses it) ----------
    localparam [2:0] S_IDLE = 0, S_LOAD = 1, S_START = 2, S_BUSY = 3, S_WAIT = 4;
    reg [2:0] state = S_IDLE;
    reg [7:0] msg [0:11];   // "\r\nAA+BB=SS\r\n" = 12 bytes
    reg [3:0] idx = 0;

    // --- Parser: collect two hex digits, then fire 'go' -----------------
    reg phase = 0;   // 0 = expecting A, 1 = expecting B
    reg go    = 0;   // 1-clk pulse: operands ready
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            A <= 0; B <= 0; phase <= 0; go <= 0;
        end else begin
            go <= 1'b0;
            // Only accept input while idle, so operands stay put during a reply.
            if (rx_valid && is_hex && state == S_IDLE) begin
                if (phase == 1'b0) begin A <= nib; phase <= 1'b1; end
                else               begin B <= nib; phase <= 1'b0; go <= 1'b1; end
            end
        end
    end

    // --- Sender FSM: stream the 12-byte reply ---------------------------
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= S_IDLE; idx <= 0; tx_start <= 0; tx_data <= 0;
        end else begin
            tx_start <= 1'b0;
            case (state)
                S_IDLE: if (go) state <= S_LOAD;

                S_LOAD: begin
                    msg[0]  <= 8'h0D; msg[1] <= 8'h0A;     // CR LF
                    msg[2]  <= tens({2'b0, A}); msg[3] <= ones({2'b0, A});
                    msg[4]  <= "+";
                    msg[5]  <= tens({2'b0, B}); msg[6] <= ones({2'b0, B});
                    msg[7]  <= "=";
                    msg[8]  <= tens(result);    msg[9] <= ones(result);
                    msg[10] <= 8'h0D; msg[11] <= 8'h0A;     // CR LF
                    idx   <= 0;
                    state <= S_START;
                end

                S_START: if (!tx_busy) begin
                    tx_data  <= msg[idx];
                    tx_start <= 1'b1;
                    state    <= S_BUSY;
                end

                S_BUSY: if (tx_busy) state <= S_WAIT;

                S_WAIT: if (!tx_busy) begin
                    if (idx == 4'd11) state <= S_IDLE;
                    else begin idx <= idx + 1'b1; state <= S_START; end
                end
            endcase
        end
    end
endmodule
