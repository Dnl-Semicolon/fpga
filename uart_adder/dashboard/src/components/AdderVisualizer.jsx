import { useEffect, useMemo, useState } from "react";
import { ripple, bits } from "../lib/adder.js";

// One bit cell. `unknown` renders a placeholder (no value) — used when the FPGA
// hasn't given us an answer, so we never display a sum we computed ourselves.
function Bit({ v, active, dim, unknown }) {
  return (
    <div
      className={[
        "flex h-11 w-11 items-center justify-center rounded-md border font-mono text-lg font-bold transition-all duration-200",
        unknown
          ? "border-dashed border-slate-300 bg-slate-50 text-slate-300"
          : v
            ? "border-emerald-400 bg-emerald-100 text-emerald-700 shadow-sm shadow-emerald-200"
            : "border-slate-200 bg-slate-50 text-slate-400",
        active ? "ring-2 ring-amber-400 scale-110 shadow-lg shadow-amber-300/50" : "",
        dim ? "opacity-30" : "opacity-100",
      ].join(" ")}
    >
      {unknown ? "·" : v}
    </div>
  );
}

function Label({ children }) {
  return <div className="w-10 text-right pr-2 text-xs font-mono text-slate-400">{children}</div>;
}

// `sum` is the AUTHORITATIVE answer from the FPGA (null = no live reply).
// The carry chain is a reconstruction, only shown once we actually have a result.
export default function AdderVisualizer({ a, b, sum }) {
  const recon = useMemo(() => ripple(a, b), [a, b]); // carry-chain reconstruction
  const hasResult = sum != null;
  const sBits = hasResult ? bits(sum, 5) : null; // [b0..b4], b4 = carry-out

  // Animate the carry rippling LSB -> MSB whenever a fresh result arrives.
  const [active, setActive] = useState(-1);
  useEffect(() => {
    if (sum == null) {
      setActive(-1);
      return;
    }
    setActive(0);
    let i = 0;
    const id = setInterval(() => {
      i += 1;
      if (i > 3) {
        clearInterval(id);
        setActive(4);
      } else {
        setActive(i);
      }
    }, 320);
    return () => clearInterval(id);
  }, [a, b, sum]);

  const cols = [3, 2, 1, 0]; // MSB -> LSB
  const revealed = (i) => hasResult && (active >= 4 || active >= i);

  return (
    <div className="rounded-xl border border-slate-200 bg-white/70 p-6 shadow-sm backdrop-blur">
      <div className="mb-5 flex items-baseline justify-between">
        <h2 className="text-sm font-semibold uppercase tracking-wider text-slate-500">
          4-bit ripple-carry adder
        </h2>
        <div className="font-mono text-sm text-slate-400">carry-out propagation →</div>
      </div>

      <div className="flex flex-col gap-2">
        {/* carry chain row */}
        <div className="flex items-center">
          <Label>carry</Label>
          <CarryCell
            v={recon.cout}
            show={hasResult}
            lit={hasResult && active >= 4 && recon.cout === 1}
            label="cout"
          />
          {cols.map((i) => (
            <CarryCell
              key={i}
              v={recon.stages[i].cin}
              show={hasResult}
              lit={revealed(i) && recon.stages[i].cin === 1}
              label={i === 0 ? "cin=0" : `c${i - 1}`}
            />
          ))}
        </div>

        {/* operands (these are user/stream inputs, always known) */}
        <Row label={`A=${a}`} cells={cols.map((i) => recon.stages[i].ai)} />
        <Row label={`B=${b}`} cells={cols.map((i) => recon.stages[i].bi)} plus />

        <div className="my-1 ml-10 border-t border-slate-200" />

        {/* sum row — values come from the FPGA's answer, or '·' if none yet */}
        <div className="flex items-center">
          <Label>sum</Label>
          <Bit v={sBits?.[4]} unknown={!hasResult} active={false} dim={!hasResult} />
          {cols.map((i) => (
            <div key={i} className="ml-1">
              <Bit
                v={sBits?.[i]}
                unknown={!revealed(i)}
                active={active === i}
                dim={!revealed(i)}
              />
            </div>
          ))}
        </div>
      </div>

      <div className="mt-6 flex items-center justify-center gap-3 font-mono text-2xl">
        <span className="font-bold text-emerald-600">{a}</span>
        <span className="text-slate-400">+</span>
        <span className="font-bold text-emerald-600">{b}</span>
        <span className="text-slate-400">=</span>
        {hasResult ? (
          <>
            <span className="rounded-md bg-emerald-100 px-3 py-1 font-bold text-emerald-700">
              {sum}
            </span>
            <span className="ml-2 text-sm text-slate-400">
              ({sBits[4]}
              {sBits[3]}
              {sBits[2]}
              {sBits[1]}
              {sBits[0]}b)
            </span>
          </>
        ) : (
          <span className="rounded-md border border-dashed border-slate-300 px-3 py-1 text-base font-medium text-slate-400">
            waiting for FPGA…
          </span>
        )}
      </div>

      <p className="mt-3 text-center text-[11px] text-emerald-600/80">
        {hasResult ? "answer computed on the GW1NZ-1 · carry chain reconstructed for display" : " "}
      </p>
    </div>
  );
}

function Row({ label, cells, plus }) {
  return (
    <div className="flex items-center">
      <Label>{label}</Label>
      <div className="w-11 text-center text-lg text-slate-400">{plus ? "+" : ""}</div>
      {cells.map((v, idx) => (
        <div key={idx} className="ml-1">
          <Bit v={v} active={false} dim={false} />
        </div>
      ))}
    </div>
  );
}

function CarryCell({ v, lit, label, show }) {
  return (
    <div className="ml-1 flex w-11 flex-col items-center">
      <div
        className={[
          "h-6 w-6 rounded-full border text-center text-xs leading-6 transition-all duration-200",
          !show
            ? "border-dashed border-slate-200 bg-transparent text-slate-300"
            : lit
              ? "border-amber-400 bg-amber-200 text-amber-700 shadow-sm shadow-amber-300"
              : "border-slate-200 bg-white text-slate-300",
        ].join(" ")}
      >
        {show ? v : "·"}
      </div>
      <div className="mt-0.5 text-[9px] font-mono text-slate-400">{label}</div>
    </div>
  );
}
