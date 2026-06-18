module half_adder_led (
    input  wire       btnA_n,   // breadboard button -> pin 23 (active LOW: pressed = 0)
    input  wire       btnB_n,   // onboard KEY_B     -> pin 44 (active LOW: pressed = 0)
    output reg  [2:0] led       // RGB LED (ACTIVE LOW). led[2]=Green(11) led[1]=Blue(10) led[0]=Red(9)
);

    // Both buttons are active-low (pressed pulls the pin to 0), so invert:
    //   pressed  -> 1
    //   released -> 0
    wire a = ~btnA_n;
    wire b = ~btnB_n;

    // The half adder: pure combinational logic, just two gates.
    wire sum   = a ^ b;   // XOR -> sum bit
    wire carry = a & b;   // AND -> carry bit

    // Map result to LED color. LED is ACTIVE LOW (0 = on).
    // sum=1 & carry=1 is impossible for a half adder, so it's not handled.
    always @(*) begin
        if (carry)            // 1 + 1 -> sum=0, carry=1
            led = 3'b110;     // RED
        else if (sum)         // 1 + 0 or 0 + 1 -> sum=1, carry=0
            led = 3'b011;     // GREEN
        else                  // 0 + 0 -> sum=0, carry=0
            led = 3'b101;     // BLUE (idle "it loaded" state)
    end

endmodule
