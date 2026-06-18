# Tang Nano 1K — Live Adder Dashboard

Visualizes the FPGA's 4-bit ripple-carry adder in real time. The FPGA streams
`AA+BB=SS` lines over UART; a Python bridge rebroadcasts them as JSON over a
WebSocket; a Vite/React/Tailwind app animates the carry rippling through the
adder and shows the live serial stream.

```
FPGA (pin 19) --jumper--> BL_IO27 --USB--> COM port
                                              │
                              bridge.py (pyserial → websockets)
                                              │  ws://localhost:8765
                                       React dashboard (Vite)
```

## 1. Run the bridge

```bash
cd dashboard
python -m venv .venv && .venv\Scripts\activate    # optional
pip install -r requirements.txt
python bridge.py --port COM7                       # your port from Device Manager
```

Close PuTTY first — only one program can own the COM port at a time.

## 2. Run the dashboard

```bash
cd dashboard
npm install
npm run dev
```

Open the printed URL (default http://localhost:5173).

## Notes

- Baud is fixed at 115200 8N1 to match the FPGA.
- The carry-ripple animation is recomputed in JS (`src/lib/adder.js`) using the
  exact same per-bit logic as `adders.v`, so it's a faithful twin of the
  hardware — not a fake.
- Want shadcn/ui components? `npx shadcn@latest init` works on top of this
  Tailwind v4 setup.
