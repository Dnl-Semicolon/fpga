// ============================================================================
// adders.v  -  structural composition: half -> full -> 4-bit ripple-carry
// ----------------------------------------------------------------------------
// All combinational (no clock). These are literal gates that are always live.
// The lesson here is STRUCTURE: we build big adders by INSTANTIATING and
// WIRING smaller ones, exactly like soldering chips together.
// ============================================================================

// --- 1-bit half adder (your Project 1) -------------------------------------
// Two inputs, no carry-in. sum = a XOR b, carry = a AND b.
module half_adder (
    input  wire a,
    input  wire b,
    output wire sum,
    output wire carry
);
    assign sum   = a ^ b;
    assign carry = a & b;
endmodule


// --- 1-bit full adder = two half adders + an OR ----------------------------
// Adds three bits: a, b, and a carry-in. Produces sum and carry-out.
//   ha1: add a + b           -> partial sum s1, carry c1
//   ha2: add s1 + cin        -> final sum,      carry c2
//   cout = c1 OR c2   (a carry from EITHER stage means we carried out)
module full_adder (
    input  wire a,
    input  wire b,
    input  wire cin,
    output wire sum,
    output wire cout
);
    wire s1, c1, c2;

    half_adder ha1 (.a(a),  .b(b),   .sum(s1),  .carry(c1));
    half_adder ha2 (.a(s1), .b(cin), .sum(sum), .carry(c2));

    assign cout = c1 | c2;
endmodule


// --- 4-bit ripple-carry adder = four full adders chained -------------------
// a[3:0] + b[3:0] + cin  ->  sum[3:0] and a final cout.
// The carry-out of each bit feeds the carry-in of the next (it "ripples"):
//   cin -> fa0 -> c[0] -> fa1 -> c[1] -> fa2 -> c[2] -> fa3 -> cout
module adder4 (
    input  wire [3:0] a,
    input  wire [3:0] b,
    input  wire       cin,
    output wire [3:0] sum,
    output wire       cout
);
    wire [2:0] c;   // internal carries between the four stages

    full_adder fa0 (.a(a[0]), .b(b[0]), .cin(cin),  .sum(sum[0]), .cout(c[0]));
    full_adder fa1 (.a(a[1]), .b(b[1]), .cin(c[0]), .sum(sum[1]), .cout(c[1]));
    full_adder fa2 (.a(a[2]), .b(b[2]), .cin(c[1]), .sum(sum[2]), .cout(c[2]));
    full_adder fa3 (.a(a[3]), .b(b[3]), .cin(c[2]), .sum(sum[3]), .cout(cout));
endmodule
