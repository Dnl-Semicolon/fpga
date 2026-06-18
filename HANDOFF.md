# FPGA Learning — Handoff / Context File

> Purpose: paste-able context so a **fresh conversation** starts warm. This captures who I am,
> my hardware, the toolchain, hard-won conventions, the working project, and the roadmap.
> Each future project lives in its own conversation but should be **aware of all the others**
> and able to reuse prior code. Point new chats at this file.

---

## Who I am

- Software dev (bachelor's, almost done), **first IT intern** at an electronic-engineering R&D company.
- I own the IT/software side of the project, but I'm also training on EE to broaden skills.
- Strong on software/CS: logic gates, HTTP, OSI, TCP/IP, scripting/Python.
- **Beginner on hardware/EE.** Flip-flops, sequential logic, and HDL were new as of the first project.
- Learning style: **keep explaining the concepts** (concept primer → code → full click-by-click rundown).
  Don't just dump code. I want to actually learn the EE side.

## Hardware

- Board: **Sipeed Tang Nano 1K** (note: the 1K, not 9K/4K).
- FPGA: **Gowin GW1NZ-1**, part number **`GW1NZ-LV1QN48C6/I5`**.
- Connects to a **work Windows laptop** via USB-A → USB-C (onboard BL702 acts as the programmer).
- **One onboard RGB LED** (single LED, 3 colors). **Common-anode = ACTIVE LOW** (drive pin `0` = color ON).
- Buttons: two onboard (`KEY_A` pin 13, `KEY_B` pin 44). **KEY_A (left, pin 13) is BROKEN.**
  KEY_B (pin 44) works.
- I have a **mini breadboard + tactile buttons + Dupont jumpers** for external inputs.
- 27 MHz crystal oscillator on **pin 47** (`XTAL_27M`).

### Verified pin map (from the board silk + the Sipeed example, trust these)

| Function        | Net / label | Pin | Notes |
|-----------------|-------------|-----|-------|
| Clock 27 MHz    | XTAL_27M    | 47  | system clock |
| LED Green       | LED_G       | 11  | active LOW |
| LED Blue        | LED_B       | 10  | active LOW |
| LED Red         | LED_R       | 9   | active LOW |
| Button KEY_A    | (broken)    | 13  | DO NOT USE — dead |
| Button KEY_B    | KEY_B       | 44  | works; doubles as JTAG_SEL → may need dual-purpose-pin enable |
| Spare GPIO B3   | IOR8B       | 23  | used for external breadboard button A |

LED color encoding for `output reg [2:0] led` where `led = {Green(11), Blue(10), Red(9)}`,
active low (the bit driven to 0 is the lit color):
- **Red** = `3'b110`
- **Green** = `3'b011`
- **Blue** = `3'b101`

## Toolchain

- **Gowin EDA**, version **1.9.11.03 Education (64-bit)** / Gowin FPGA Designer.
- Language: **Verilog** ("C-like" HDL).
- Two files per project:
  - `*.v` — the hardware description (the logic).
  - `*.cst` — physical constraints = the **pin map** (which port name → which physical pin + IO standard/pull).
- Standard flow in the **Process** panel: **Synthesize → Place & Route → Programmer**.
- Programmer modes: **SRAM Program** (fast, volatile, great for testing) or
  **embFlash Erase, Program** (permanent, survives unplug).

### Reference examples (cloned locally)
- `C:\Users\User\Desktop\TangNano-1K-examples` (Sipeed official: RGB LED blink + LCD).
- The `example_led` project is the source of truth for the device part number and LED pin map.

## Conventions / gotchas already learned (don't re-explain unless I ask)

1. **Verilog describes hardware, not steps.** Combinational assigns (`wire x = a ^ b;`) are literal gates,
   always live. Sequential logic (memory) lives in `always @(posedge clk)` blocks built from flip-flops.
2. **A flip-flop = 1 bit of memory that updates on a clock edge** (`<=` latches at the tick).
3. **Clock/frequency divider**: count N ticks of the 27 MHz clock, then toggle/act —
   turns an invisible 27 MHz into something human-visible or a chosen baud rate.
   ("frequency divider" and "clock divider" mean the same thing.)
4. **LED is ACTIVE LOW** — drive `0` to turn a color on.
5. **Buttons are ACTIVE LOW** — wire button from pin → **GND** (not 5V/3V3), enable the chip's
   internal pull-up (`PULL_MODE=UP`); pressed reads `0`, so invert in code (`wire a = ~btn_n;`).
   (Early mistake: assumed the button needed 5V — it needs GND.)
6. **Tactile button on breadboard**: must **straddle the center trench**; wire the two **diagonal**
   legs (an open pair that closes on press). Same-side legs are permanently shorted.
7. **Pin 44 (KEY_B) is dual-purpose (JTAG_SEL).** If you hit error **`PR2017`**:
   `Project → Configuration → Dual-Purpose Pin` → enable as regular IO → re-run.
8. Debug tactic that worked: **bypass the button** by jumpering the IO pin straight to GND —
   isolates "FPGA/bitstream problem" from "breadboard wiring problem" instantly.

---

## Project 1 — Half adder on the RGB LED ✅ DONE & WORKING

**Goal:** 1-bit half adder. Two input bits A, B. `sum = A XOR B`, `carry = A AND B`.
Show result on the single RGB LED:
- **Blue** = `0+0` (sum 0, carry 0) — also confirms the bitstream loaded.
- **Green** = `1+0` or `0+1` (sum 1, carry 0).
- **Red** = `1+1` (sum 0, carry 1).
- (sum=1 & carry=1 is impossible for a half adder.)

**Inputs (final, working version):**
- Bit A = **external breadboard button on pin 23** (KEY_A pin 13 is dead).
- Bit B = **onboard KEY_B on pin 44**.
- (An earlier version used a slow clock-divider as a "virtual" bit B when I only had one button —
  abandoned once I wired the breadboard button. That clock-divider trick is still a useful pattern.)

**Files (on disk, reusable):**
- `C:\Users\User\code\fpga\half_adder_led\src\half_adder_led.v`
- `C:\Users\User\code\fpga\half_adder_led\src\half_adder_led.cst`

**Verilog (combinational, no clock needed):**
```verilog
module half_adder_led (
    input  wire       btnA_n,   // breadboard button -> pin 23 (active LOW)
    input  wire       btnB_n,   // onboard KEY_B     -> pin 44 (active LOW)
    output reg  [2:0] led       // RGB, active LOW. led[2]=G(11) led[1]=B(10) led[0]=R(9)
);
    wire a = ~btnA_n;
    wire b = ~btnB_n;
    wire sum   = a ^ b;   // XOR
    wire carry = a & b;   // AND
    always @(*) begin
        if (carry)        led = 3'b110;   // RED
        else if (sum)     led = 3'b011;   // GREEN
        else              led = 3'b101;   // BLUE (idle / "it loaded")
    end
endmodule
```

**Constraints:**
```
IO_LOC "btnA_n" 23;
IO_PORT "btnA_n" IO_TYPE=LVCMOS33 PULL_MODE=UP;
IO_LOC "btnB_n" 44;
IO_PORT "btnB_n" IO_TYPE=LVCMOS33 PULL_MODE=UP;
IO_LOC "led[2]" 11;
IO_PORT "led[2]" IO_TYPE=LVCMOS33 PULL_MODE=UP DRIVE=8;
IO_LOC "led[1]" 10;
IO_PORT "led[1]" IO_TYPE=LVCMOS33 PULL_MODE=UP DRIVE=8;
IO_LOC "led[0]" 9;
IO_PORT "led[0]" IO_TYPE=LVCMOS33 PULL_MODE=UP DRIVE=8;
```

**Status:** Working. Confirmed blue idle, green on single press, red on both. Breadboard button
debugged (was a GND/wiring/orientation issue, not code).

---

## Roadmap — future projects (each its own conversation, all aware of each other)

Do these in order-ish; each builds on the last. **Reuse the pin map and conventions above.**

1. **Full adder / multi-bit adder.** Add a carry-in to the half adder, then chain bits into a
   2–4 bit ripple-carry adder. Introduces structural composition (instantiating modules).
   Output: needs more than one LED → likely move to UART print or LCD, or encode on the one RGB LED.

2. **Counter + clock/frequency divider.** Properly use the 27 MHz clock + flip-flops to do something
   at a visible rate (blink, count). This is the real intro to **sequential logic** and the
   foundation for baud-rate generation later. (Same idea as the "frequency divider" task-list item.)

3. **Buttons + state (FSM).** Debouncing a real button, latching a press, building a finite state
   machine. The core sequential-logic skill; everything serial depends on clean FSMs.

4. **Drive the LCD and/or UART.** Bigger peripherals. UART = send data to the PC over USB serial
   (read in Python with `pyserial`). LCD = the screen from the cloned examples. UART is the
   stepping stone to RS485.

5. **RS485** (explicitly want to learn this). It's a **physical-layer** standard (OSI Layer 1):
   differential 2-wire (A/B) bus, noise-resistant, long runs, multi-drop. It carries a protocol
   on top — typically **UART framing** (~data-link) and often **Modbus** (~application).
   Pipeline: FPGA UART → RS485 transceiver (e.g. MAX485) → twisted pair → transceiver →
   USB-RS485 dongle → Python. Build order: get UART solid first (project 4), then add the
   transceiver + framing. This is the likely "real" deliverable for sensor data → software.

### How I want future conversations structured
- One project per conversation, but **start each by reading this file** so it knows the others.
- **Reuse prior code** where sensible (e.g. the clock divider feeds UART/RS485 baud generation).
- When a project finishes, **append a new `## Project N` section** to this file (goal, files,
  final code, status, gotchas) so the chain of context stays current.
- Teaching style: **keep explaining concepts**, concept-first then code then full Gowin rundown.

---

## Quick-start prompt for a new conversation (copy/paste)

> I'm continuing my Tang Nano 1K (Gowin GW1NZ-1) FPGA learning. Read
> `C:\Users\User\code\fpga\HANDOFF.md` for full context — my background, hardware, pin map,
> conventions, and what I've built. Today I want to work on: **<PROJECT>**.
> Keep explaining the concepts as you go.
