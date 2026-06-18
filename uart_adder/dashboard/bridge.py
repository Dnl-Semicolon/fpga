#!/usr/bin/env python3
"""
bridge.py - Tang Nano 1K UART <-> WebSocket bridge (bidirectional).

Reads  "AA+BB=SS" reply lines from the FPGA and broadcasts them as JSON.
Writes two hex digits to the FPGA when a client sends {"cmd":"calc","a":..,"b":..}.

Works for BOTH firmwares:
  * top_uart_adder  (auto-sweep)   -> you just see the stream
  * top_uart_calc   (request/reply)-> dashboard/PuTTY can drive it

Usage:
    pip install -r requirements.txt
    python bridge.py --port COM7
"""
import argparse
import asyncio
import json
import re
import threading
import time

import serial
import websockets

LINE_RE = re.compile(rb"(\d+)\+(\d+)=(\d+)")


class Hub:
    def __init__(self):
        self.clients = set()
        self.loop = None
        self.last = None
        self.ser = None  # set by the reader thread when the port is open

    async def handler(self, ws):
        self.clients.add(ws)
        if self.last is not None:
            await ws.send(json.dumps(self.last))
        try:
            async for raw in ws:  # messages FROM the dashboard
                try:
                    msg = json.loads(raw)
                except ValueError:
                    continue
                if msg.get("cmd") == "calc" and self.ser is not None:
                    a = int(msg.get("a", 0)) & 0xF
                    b = int(msg.get("b", 0)) & 0xF
                    payload = ("%X%X" % (a, b)).encode()  # e.g. b"F1"
                    try:
                        self.ser.write(payload)
                    except serial.SerialException as e:
                        print(f"[bridge] write error: {e}")
        finally:
            self.clients.discard(ws)

    def broadcast(self, msg):
        self.last = msg
        data = json.dumps(msg)
        for ws in list(self.clients):
            asyncio.run_coroutine_threadsafe(ws.send(data), self.loop)


def serial_reader(hub, port, baud):
    while True:
        try:
            with serial.Serial(port, baud, timeout=1) as ser:
                hub.ser = ser
                print(f"[bridge] opened {port} @ {baud} baud")
                while True:
                    line = ser.readline()
                    m = LINE_RE.search(line)
                    if not m:
                        continue
                    a, b, s = (int(x) for x in m.groups())
                    hub.broadcast({"a": a, "b": b, "s": s, "t": time.time()})
        except serial.SerialException as e:
            hub.ser = None
            print(f"[bridge] serial error: {e} - retrying in 2s")
            time.sleep(2)


async def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--port", required=True, help="e.g. COM7 or /dev/ttyACM0")
    ap.add_argument("--baud", type=int, default=115200)
    ap.add_argument("--ws-port", type=int, default=8765)
    args = ap.parse_args()

    hub = Hub()
    hub.loop = asyncio.get_running_loop()
    threading.Thread(
        target=serial_reader, args=(hub, args.port, args.baud), daemon=True
    ).start()

    async with websockets.serve(hub.handler, "localhost", args.ws_port):
        print(f"[bridge] serving ws://localhost:{args.ws_port}")
        await asyncio.Future()


if __name__ == "__main__":
    try:
        asyncio.run(main())
    except KeyboardInterrupt:
        print("\n[bridge] bye")
