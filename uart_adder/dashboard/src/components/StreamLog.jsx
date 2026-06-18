export default function StreamLog({ history }) {
  return (
    <div className="flex h-full flex-col rounded-xl border border-slate-200 bg-white/70 p-4 shadow-sm backdrop-blur">
      <h2 className="mb-3 text-sm font-semibold uppercase tracking-wider text-slate-500">
        Serial stream
      </h2>
      <div className="flex-1 overflow-y-auto font-mono text-sm">
        {history.length === 0 && <div className="text-slate-400">waiting for data…</div>}
        {history.map((h, i) => (
          <div
            key={h.t + "-" + i}
            className={[
              "flex justify-between gap-2 py-0.5 tabular-nums",
              i === 0 ? "font-semibold text-emerald-600" : "text-slate-500",
            ].join(" ")}
          >
            <span>
              {pad(h.a)}+{pad(h.b)}={pad(h.s)}
            </span>
            {h.s !== h.a + h.b && <span className="text-red-500">mismatch!</span>}
          </div>
        ))}
      </div>
    </div>
  );
}

function pad(n) {
  return String(n).padStart(2, "0");
}
