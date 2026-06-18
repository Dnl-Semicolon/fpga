// Faithful JS twin of the Verilog ripple-carry adder (adders.v).
// Same per-bit logic the FPGA uses:
//   sum_i  = a_i XOR b_i XOR cin_i
//   cout_i = (a_i AND b_i) OR (cin_i AND (a_i XOR b_i))   // "majority"
// We recompute it here so the dashboard can show the carry rippling, even
// though the FPGA only sends us the final A, B, S.

export function bits(value, width) {
  // index 0 = LSB
  return Array.from({ length: width }, (_, i) => (value >> i) & 1);
}

export function ripple(a, b) {
  const A = bits(a, 4);
  const B = bits(b, 4);
  const stages = [];
  let carry = 0;
  for (let i = 0; i < 4; i++) {
    const ai = A[i];
    const bi = B[i];
    const cin = carry;
    const sum = ai ^ bi ^ cin;
    const cout = (ai & bi) | (cin & (ai ^ bi));
    stages.push({ i, ai, bi, cin, sum, cout });
    carry = cout;
  }
  const sumBits = stages.map((s) => s.sum); // index 0 = LSB
  const value =
    (carry << 4) | (sumBits[3] << 3) | (sumBits[2] << 2) | (sumBits[1] << 1) | sumBits[0];
  return { stages, sumBits, cout: carry, value };
}
