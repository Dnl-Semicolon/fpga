import { useEffect, useRef, useState } from "react";
import { useSocket } from "./hooks/useSocket.js";
import AdderVisualizer from "./components/AdderVisualizer.jsx";
import StreamLog from "./components/StreamLog.jsx";
import Calculator from "./components/Calculator.jsx";

const WS_URL = "ws://localhost:8765";

export default function App() {
  const { data, connected, send } = useSocket(WS_URL);
  const [history, setHistory] = useState([]);
  const [rate, setRate] = useState(0);
  const stamps = useRef([]);

  // "live" = follow the FPGA stream; "manual" = calculator drives the FPGA.
  const [mode, setMode] = useState("live");
  const [mA, setMA] = useState(3);
  const [mB, setMB] = useState(5);

  // `stale` goes true if no FPGA reply arrives for a while (e.g. jumper pulled),
  // even though the WebSocket to the bridge is still up.
  const [stale, setStale] = useState(true);
  const staleTimer = useRef();
  useEffect(() => {
    if (!data) return;
    setHistory((h) => [data, ...h].slice(0, 200));
    const now = performance.now();
    stamps.current = [...stamps.current, now].filter((t) => now - t < 1000);
    setRate(stamps.current.length);

    setStale(false);
    clearTimeout(staleTimer.current);
    staleTimer.current = setTimeout(() => setStale(true), 1200);
    return () => clearTimeout(staleTimer.current);
  }, [data]);

  // In manual mode, continuously ask the FPGA to compute the current A,B. The
  // repeated poll is also our liveness check: if replies stop, `stale` trips.
  useEffect(() => {
    if (mode !== "manual" || !connected) return;
    send({ cmd: "calc", a: mA, b: mB });
    const id = setInterval(() => send({ cmd: "calc", a: mA, b: mB }), 600);
    return () => clearInterval(id);
  }, [mode, mA, mB, connected, send]);

  const setManualA = (v) => { setMode("manual"); setMA(v); };
  const setManualB = (v) => { setMode("manual"); setMB(v); };

  const live = data ?? { a: 0, b: 0, s: 0 };
  const shownA = mode === "live" ? live.a : mA;
  const shownB = mode === "live" ? live.b : mB;

  // The hardware's answer for the A,B we're showing — ONLY when the bridge is
  // connected, the reply is fresh (FPGA actually responding), AND it matches.
  // Otherwise null: we show no result rather than computing one in JS.
  const hwSum =
    connected && !stale && data && data.a === shownA && data.b === shownB
      ? data.s
      : null;

  const seg = (active) =>
    [
      "rounded-md px-3 py-1 text-sm font-medium transition",
      active ? "bg-emerald-500 text-white shadow-sm" : "text-slate-500 hover:text-slate-700",
    ].join(" ");

  return (
    <div className="min-h-screen px-6 py-8">
      <header className="mx-auto mb-8 flex max-w-6xl items-center justify-between">
        <div>
          <h1 className="text-2xl font-bold tracking-tight text-slate-900">
            Tang Nano 1K · Live Adder
          </h1>
          <p className="text-sm text-slate-500">GW1NZ-1 FPGA → UART → WebSocket → React</p>
        </div>
        <div className="flex items-center gap-4 text-sm">
          <div className="flex rounded-lg border border-slate-200 bg-white/70 p-0.5">
            <button className={seg(mode === "live")} onClick={() => setMode("live")}>
              ● Live
            </button>
            <button className={seg(mode === "manual")} onClick={() => setMode("manual")}>
              Calculator
            </button>
          </div>
          <span className="font-mono text-slate-400">{rate} sps</span>
          <span className="flex items-center gap-2">
            <span
              className={[
                "h-2.5 w-2.5 rounded-full",
                connected ? "bg-emerald-500 shadow shadow-emerald-400/60" : "bg-red-500",
              ].join(" ")}
            />
            <span className={connected ? "text-emerald-600" : "text-red-500"}>
              {connected ? "connected" : "disconnected"}
            </span>
          </span>
        </div>
      </header>

      <main className="mx-auto grid max-w-6xl items-start gap-6 lg:grid-cols-[1fr_320px]">
        <AdderVisualizer a={shownA} b={shownB} sum={hwSum} />
        <div className="flex flex-col gap-6">
          <Calculator
            a={mA}
            b={mB}
            setA={setManualA}
            setB={setManualB}
            fpgaSum={mode === "manual" ? hwSum : null}
            connected={connected}
          />
          <StreamLog history={history} />
        </div>
      </main>

      {!connected && (
        <p className="mx-auto mt-6 max-w-6xl text-center text-sm text-slate-400">
          Bridge offline — start it:{" "}
          <code className="rounded bg-slate-200 px-1.5 py-0.5 text-slate-700">
            python bridge.py --port COM7
          </code>
        </p>
      )}
    </div>
  );
}
