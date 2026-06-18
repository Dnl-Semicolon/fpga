import { bits } from "../lib/adder.js";

// Clickable 4-bit operand row. Click a bit to flip it (MSB left, LSB right).
function BitRow({ label, value, colorOn, onToggle }) {
  const cols = [3, 2, 1, 0];
  const bs = bits(value, 4);
  return (
    <div className="flex items-center gap-3">
      <span className="w-5 font-mono text-sm font-semibold text-slate-500">{label}</span>
      <div className="flex gap-1">
        {cols.map((i) => (
          <button
            key={i}
            onClick={() => onToggle(i)}
            className={[
              "h-9 w-9 rounded-md border font-mono text-sm font-bold transition active:scale-95",
              bs[i]
                ? colorOn
                : "border-slate-200 bg-slate-50 text-slate-400 hover:bg-slate-100",
            ].join(" ")}
          >
            {bs[i]}
          </button>
        ))}
      </div>
      <span className="ml-1 w-7 text-right font-mono text-lg font-semibold text-slate-700">
        {value}
      </span>
    </div>
  );
}

function Stepper({ onDec, onInc }) {
  const cls =
    "h-6 w-6 rounded border border-slate-200 bg-white text-slate-500 hover:bg-slate-100 active:scale-95 leading-none";
  return (
    <div className="flex gap-1">
      <button className={cls} onClick={onDec}>−</button>
      <button className={cls} onClick={onInc}>+</button>
    </div>
  );
}

// fpgaSum: the answer the HARDWARE returned for the current A,B (null = waiting).
export default function Calculator({ a, b, setA, setB, fpgaSum, connected }) {
  const toggle = (val, set) => (i) => set(val ^ (1 << i));
  const clamp = (v) => ((v % 16) + 16) % 16;

  return (
    <div className="rounded-xl border border-slate-200 bg-white/70 p-4 shadow-sm backdrop-blur">
      <h2 className="mb-1 text-sm font-semibold uppercase tracking-wider text-slate-500">
        Calculator
      </h2>
      <p className="mb-3 text-xs text-slate-400">click bits to set A and B — the FPGA computes</p>

      <div className="flex flex-col gap-3">
        <div className="flex items-center justify-between">
          <BitRow
            label="A"
            value={a}
            colorOn="border-emerald-400 bg-emerald-100 text-emerald-700"
            onToggle={toggle(a, setA)}
          />
          <Stepper onDec={() => setA(clamp(a - 1))} onInc={() => setA(clamp(a + 1))} />
        </div>
        <div className="flex items-center justify-between">
          <BitRow
            label="B"
            value={b}
            colorOn="border-sky-400 bg-sky-100 text-sky-700"
            onToggle={toggle(b, setB)}
          />
          <Stepper onDec={() => setB(clamp(b - 1))} onInc={() => setB(clamp(b + 1))} />
        </div>
      </div>

      <div className="mt-4 flex items-baseline justify-between border-t border-slate-200 pt-3">
        <span className="font-mono text-sm text-slate-500">
          {a} + {b} =
        </span>
        {fpgaSum != null ? (
          <span className="font-mono text-3xl font-bold text-emerald-600">{fpgaSum}</span>
        ) : (
          <span className="font-mono text-sm text-slate-400">
            {connected ? "asking FPGA…" : "bridge offline"}
          </span>
        )}
      </div>
      <p className="mt-2 text-right text-[11px] text-emerald-600/80">
        {fpgaSum != null ? "↑ computed on the GW1NZ-1, not in JS" : " "}
      </p>
    </div>
  );
}
