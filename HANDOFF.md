# FPGA Learning — Handoff / Context File

> Purpose: paste-able context so a **fresh conversation** starts warm. This captures who I am,
> my hardware, the toolchain, hard-won conventions, the working project, and the roadmap.
> Each future project lives in its own conversation but should be **aware of all the others**
> and able to reuse prior code. Point new chats at this file.

---

## Who I am

- Software dev (bachelor's, almost done), **first IT intern** at an electronic-engineering R&D company.
- I own the IT/software side of the project, but I'm also training on EE to broaden skills.
- Strong on software/CS: logic gates (not really, i've learnt discrete maths but logic gates are like this real ass thing, and when problem solving you gotta map it to these logic gates cuz things like FPGA lack anything we have abstracted at the highest level), HTTP, OSI, TCP/IP, scripting/Python/Javascript.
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
- `C:\Users\User\code\fpga\Projects\half_adder_led`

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

## Project 2 — UART (TX + RX) + 4-bit ripple-carry adder + live web dashboard ✅ DONE & WORKING

**Goal:** half adder → full adder → 4-bit ripple-carry adder; stream results to the PC over UART;
build a Vite/React/Tailwind dashboard; then close the loop with a request/response calculator the
PC drives and the FPGA actually computes. (Pulled in roadmap items 2 + 4 at once: the baud
generator IS a clock divider, and UART was the goal.)

**BIG hardware discovery — Tang Nano 1K specific (this cost real effort, don't relearn it):**
- The BL702 USB-serial is **NOT hardwired to the FPGA** (unlike the 9K, where it's fixed to pins
  17/18). The only BL702↔FPGA link is **JTAG** (for programming). Three BL702 GPIOs are broken out
  to header pins; you must **jumper** an FPGA pin to them to use serial.
- From the shipped firmware (`RV-Debugger-BL702/firmware/app/usb2uartjtag/io_cfg.h`):
  - `UART_TXD = GPIO_26` → header **`BL_IO26`** (BL702 transmits → this is the FPGA's RX source).
  - `UART_RXD = GPIO_27` → header **`BL_IO27`** (BL702 receives → this is the FPGA's TX target).
- Sipeed's pinout diagram prints the **BL702 GPIO numbers (23/26/27)** in the grey "IC pin number"
  slot for these three pins — those are NOT GW1NZ pads, and Gowin rejects them
  (`ERROR CT1113 Can't find pad location '26'`). Real pads come from the normal IOxxx labels only.

**Wiring (TWO jumpers, shared board ground — no extra GND wire):**
- FPGA **pin 19** (`uart_tx`) → header **`BL_IO27`**
- FPGA **pin 20** (`uart_rx`) → header **`BL_IO26`**
- Open the board's COM port at **115200 8N1**.

**Files (on disk, reusable):** `C:\Users\User\code\fpga\uart_adder\`
- `src/uart_tx.v` — 8N1 transmitter (4-state FSM + baud divider). **Reuse for RS485.**
- `src/uart_rx.v` — 8N1 receiver (2-FF synchronizer + mid-bit sampling). **Reuse for RS485.**
- `src/adders.v` — `half_adder` → `full_adder` (2 HAs + OR) → `adder4` (ripple carry). Structural.
- `src/top_uart_hello.v` — Phase 1: streams `'U'` (bring-up sanity check).
- `src/top_uart_adder.v` — Phase 2: auto-sweeps A,B, streams `"AA+BB=SS"`. Pair with `uart_adder.cst`.
- `src/top_uart_calc.v` — Phase 3: request/response. Type two hex digits → FPGA computes → reply.
  Pair with `uart_calc.cst`. (Does NOT auto-stream.)
- `src/uart_adder.cst` (clk 47, tx 19), `src/uart_calc.cst` (clk 47, tx 19, rx 20),
  `src/uart_adder.sdc` (27 MHz clock).
- `dashboard/` — Vite + React + Tailwind v4 app + `bridge.py` (pyserial ↔ websockets, bidirectional).
  Animates the ripple carry, shows a live stream log, and a hardware-backed calculator
  (browser → bridge → FPGA → back). Run: `pip install -r requirements.txt; python bridge.py --port COMx`
  then `npm install; npm run dev`.

**Protocol:** calc mode takes two ASCII hex digits (each a 4-bit operand, `0`–`F`); non-hex bytes are
ignored. Reply is decimal `"\r\nAA+BB=SS\r\n"` so PuTTY shows it AND the bridge regex
`(\d+)\+(\d+)=(\d+)` parses it. PuTTY proof: `FF → 15+15=30` (full carry-out), `A5 → 10+05=15`.

**Key concepts learned:** UART framing (start / 8 data LSB-first / stop, idle high); baud = clock
divider; the **receiver is harder than the transmitter** (async input needs a 2-FF synchronizer to
avoid metastability, and you sample mid-bit); **structural composition** (instantiating/wiring
submodules); ripple carry is **spatially parallel but the carry is a sequential dependency**
(propagation delay → motivates carry-lookahead); gate count: `adder4` = 20 two-input gates
(8 XOR, 8 AND, 4 OR), which synthesis folds into a few LUT4s + the GW1NZ carry hardware.

**Gotchas:** only one program can own the COM port (close PuTTY before running `bridge.py`);
`top_uart_calc` is request/response only; use exactly ONE `.cst` per build (don't double-define
clk/uart_tx); set the correct Top Module in Gowin when switching between the three tops.

**Status:** Working on hardware. PuTTY round-trip, live sweep stream, and dashboard calculator all
confirmed. (Initial miss: forgot the second RX jumper — worked instantly once added.)

---

## Roadmap — future projects (each its own conversation, all aware of each other)

Do these in order-ish; each builds on the last. **Reuse the pin map and conventions above.**

1. ✅ **DONE (Project 2).** ~~Full adder / multi-bit adder.~~ Built half→full→4-bit ripple adder.

2. ~~**Counter + clock/frequency divider.**~~ ✅ **Covered in Project 2** — built clock dividers as
   the UART baud generator, the sample tick, and the power-on reset. Could still do a dedicated
   visible blink/counter if wanted, but the concept is solid.

3. **Buttons + state (FSM).** ⏳ **Partly done** — built several FSMs (UART TX/RX, the message
   sender, the hex parser), but **NOT button debouncing** yet. Still worth a focused project:
   debounce a real button, latch a press, edge-detect.

4. **Drive the LCD and/or UART.** UART ✅ done (Project 2). **LCD still open** — parallel RGB panel
   from the cloned examples (real video timing: HSYNC/VSYNC/DE/pixel clock).

5. **RS485** ← **CHOSEN NEXT.** (explicitly want to learn this). It's a **physical-layer** standard (OSI Layer 1):
   differential 2-wire (A/B) bus, noise-resistant, long runs, multi-drop. It carries a protocol
   on top — typically **UART framing** (~data-link) and often **Modbus** (~application).
   Pipeline: FPGA UART → RS485 transceiver (e.g. MAX485) → twisted pair → transceiver →
   USB-RS485 dongle → Python. Build order: get UART solid first (project 4), then add the
   transceiver + framing. This is the likely "real" deliverable for sensor data → software.
   **New FPGA concept it adds:** half-duplex bus → drive a **DE (driver-enable)** pin = `tx_busy`
   (transmit only while sending, else release/tri-state the bus). Everything else reuses
   `uart_tx`/`uart_rx` from Project 2 unchanged.
   **CRITICAL 3.3V gotcha:** the GW1NZ IO is **3.3V (LVCMOS33)**. Use a **MAX3485** (3.3V part),
   NOT a plain MAX485 (5V) — a 5V-powered transceiver's RO output back into the FPGA can
   over-voltage/damage the 3.3V input. Get a 3.3V module.
   **Parts to grab before next session:** (1) a USB-RS485 dongle (shows up as a COM port),
   (2) a **MAX3485** breakout/module, (3) jumper wires for the A/B pair (twisted pair for a real
   run; 120Ω termination optional on a short bench test).

6. **Sound — PWM / square-wave audio.** Toggle a GPIO at audio frequencies via a clock divider
   (reuses Project 2's divider skill) to drive a **piezo buzzer / small speaker** (through a
   resistor or transistor). Progression: single tone (e.g. 440 Hz A) → melody from a note ROM →
   UART-controlled synth (PC sends notes, FPGA plays) → PWM duty for volume / crude PCM. Cheap,
   self-contained, fun. Hardware needed: a passive buzzer/speaker + maybe a resistor/transistor.

7. **Video — VGA bit-bang or RGB LCD.** Both teach real **video timing** (pixel clock, H/V sync,
   front/back porch, blanking).
   - **VGA**: generate sync + RGB on GPIOs through a tiny resistor DAC to a VGA monitor. Iconic
     FPGA project; draw color bars / a moving box / text. Needs a few resistors + a VGA breakout.
   - **RGB LCD**: drive the parallel panel from the cloned `example_lcd` projects via the FPC
     connector. Needs the specific Sipeed LCD. Note: HDMI/DVI is NOT realistic on the GW1NZ-1
     (too small, no TMDS SERDES) — VGA/parallel-RGB is the path.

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
