import { useEffect, useState } from 'react'
import type { PointerEvent } from 'react'
import { CRITICAL_COLOR as CRITICAL } from '../lib/chartColors'

// A small dependency-free line chart for values over time (labs, weight, blood pressure).
// Time runs left to right as on any clinical chart, even inside the RTL page.

export type TrendPoint = { date: string; value: number | null; flag?: 'critical' | 'abnormal' }
export type TrendSeries = { name: string; color: string; points: TrendPoint[]; dashed?: boolean }


const PAD = { top: 14, right: 16, bottom: 26, left: 44 }

function toTime(date: string) {
  return new Date(`${date}T00:00:00`).getTime()
}

function shortDate(time: number) {
  const d = new Date(time)
  return `${d.getDate()}/${d.getMonth() + 1}`
}

function niceTicks(min: number, max: number, count = 4) {
  if (min === max) return [min]
  const raw = (max - min) / count
  const mag = 10 ** Math.floor(Math.log10(raw))
  const step = [1, 2, 2.5, 5, 10].map((m) => m * mag).find((s) => s >= raw) ?? raw
  const ticks: number[] = []
  for (let v = Math.ceil(min / step) * step; v <= max + step / 1000; v += step) ticks.push(Number(v.toFixed(6)))
  return ticks
}

function fmt(value: number) {
  return Math.abs(value) >= 100 ? value.toFixed(0) : Number(value.toFixed(2)).toString()
}

export function TrendChart({ series, band, refLines = [], unit, height = 200 }: {
  series: TrendSeries[]
  band?: { low: number | null; high: number | null }
  refLines?: Array<{ value: number; label: string }>
  unit?: string | null
  height?: number
}) {
  // Callback ref: the measured box changes when the chart switches between empty and filled.
  const [box, setBox] = useState<HTMLDivElement | null>(null)
  const [width, setWidth] = useState(560)
  const [hoverTime, setHoverTime] = useState<number | null>(null)
  const [asTable, setAsTable] = useState(false)

  useEffect(() => {
    if (!box) return
    const observer = new ResizeObserver(([entry]) => setWidth(Math.max(240, Math.round(entry.contentRect.width))))
    observer.observe(box)
    return () => observer.disconnect()
  }, [box])

  const drawn = series.map((s) => ({ ...s, pts: s.points.filter((p) => p.value !== null).map((p) => ({ ...p, t: toTime(p.date), v: p.value as number })) }))
  const allPts = drawn.flatMap((s) => s.pts)
  if (!allPts.length) return <div ref={setBox}><p className="rounded-xl bg-slate-50 p-4 text-center text-xs font-bold text-slate-500">لا توجد قيم في هذه الفترة.</p></div>

  const times = [...new Set(allPts.map((p) => p.t))].sort((a, b) => a - b)
  const values = [
    ...allPts.map((p) => p.v),
    ...refLines.map((r) => r.value),
    ...(band?.low != null ? [band.low] : []),
    ...(band?.high != null ? [band.high] : []),
  ]
  let yMin = Math.min(...values)
  let yMax = Math.max(...values)
  const spread = yMax - yMin || Math.abs(yMax) * 0.1 || 1
  yMin -= spread * 0.12
  yMax += spread * 0.12
  const ticks = niceTicks(yMin, yMax)
  yMin = Math.min(yMin, ticks[0])
  yMax = Math.max(yMax, ticks[ticks.length - 1])

  const tMin = times[0]
  const tMax = times[times.length - 1]
  const plotW = width - PAD.left - PAD.right
  const plotH = height - PAD.top - PAD.bottom
  const x = (t: number) => PAD.left + (tMax === tMin ? plotW / 2 : ((t - tMin) / (tMax - tMin)) * plotW)
  const y = (v: number) => PAD.top + (1 - (v - yMin) / (yMax - yMin)) * plotH
  const xTicks = times.length <= 6 ? times : [0, 0.25, 0.5, 0.75, 1].map((f) => times[Math.round(f * (times.length - 1))])

  const onMove = (event: PointerEvent<SVGRectElement>) => {
    const rect = event.currentTarget.getBoundingClientRect()
    const px = event.clientX - rect.left + PAD.left
    let best = times[0]
    for (const t of times) if (Math.abs(x(t) - px) < Math.abs(x(best) - px)) best = t
    setHoverTime(best)
  }
  const hoverRows = hoverTime === null ? [] : drawn
    .map((s) => ({ name: s.name, color: s.color, dashed: s.dashed, point: s.pts.find((p) => p.t === hoverTime) }))
    .filter((r) => r.point)
  const tipLeft = hoverTime === null ? 0 : Math.min(Math.max(x(hoverTime) - 80, 0), width - 170)

  const legend = series.length > 1 && (
    <div className="flex flex-wrap items-center gap-3 text-xs font-bold text-slate-600">
      {series.map((s) => (
        <span key={s.name} className="inline-flex items-center gap-1.5">
          <svg width="18" height="8" aria-hidden="true"><line x1="1" y1="4" x2="17" y2="4" stroke={s.color} strokeWidth="2" strokeDasharray={s.dashed ? '4 3' : undefined} strokeLinecap="round" /></svg>
          {s.name}
        </span>
      ))}
    </div>
  )

  return (
    <div ref={setBox} className="grid gap-2">
      <div className="flex items-center justify-between gap-2">
        {legend || <span />}
        <button type="button" onClick={() => setAsTable(!asTable)} className="text-xs font-bold text-sky-700 hover:underline">{asTable ? 'عرض كمنحنى' : 'عرض كجدول'}</button>
      </div>
      {asTable ? (
        <div className="max-h-56 overflow-auto rounded-xl border border-slate-100">
          <table className="w-full text-sm">
            <thead className="sticky top-0 bg-slate-50 text-xs text-slate-500"><tr><th className="p-2 text-right">التاريخ</th>{series.map((s) => <th key={s.name} className="p-2 text-right">{s.name}</th>)}</tr></thead>
            <tbody>
              {[...times].reverse().map((t) => (
                <tr key={t} className="border-t border-slate-100">
                  <td className="p-2 text-slate-500">{new Date(t).toLocaleDateString('en-GB')}</td>
                  {drawn.map((s) => { const p = s.pts.find((q) => q.t === t); return <td key={s.name} className={`p-2 font-bold ${p?.flag === 'critical' ? 'text-rose-700' : ''}`}>{p ? fmt(p.v) : '—'}{p?.flag === 'critical' ? ' ⚠ حرج' : ''}</td> })}
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      ) : (
        <div className="relative" dir="ltr">
          <svg width={width} height={height} role="img" aria-label={series.map((s) => s.name).join('، ')} className="block">
            {band && (band.low != null || band.high != null) && (() => {
              const top = y(Math.min(band.high ?? yMax, yMax))
              const bottom = y(Math.max(band.low ?? yMin, yMin))
              return bottom > top && <rect x={PAD.left} y={top} width={plotW} height={bottom - top} fill="#10b981" opacity="0.08" />
            })()}
            {ticks.map((v) => (
              <g key={v}>
                <line x1={PAD.left} x2={width - PAD.right} y1={y(v)} y2={y(v)} stroke="#e2e8f0" strokeWidth="1" />
                <text x={PAD.left - 6} y={y(v) + 4} textAnchor="end" fontSize="11" fill="#64748b">{fmt(v)}</text>
              </g>
            ))}
            {xTicks.map((t, i) => (
              <text key={`${t}-${i}`} x={x(t)} y={height - 8} textAnchor="middle" fontSize="11" fill="#64748b">{shortDate(t)}</text>
            ))}
            {refLines.map((r) => (
              <g key={r.label}>
                <line x1={PAD.left} x2={width - PAD.right} y1={y(r.value)} y2={y(r.value)} stroke="#475569" strokeWidth="1" strokeDasharray="5 4" />
                <text x={width - PAD.right} y={y(r.value) - 4} textAnchor="end" fontSize="11" fill="#475569">{r.label}</text>
              </g>
            ))}
            {drawn.map((s) => (
              <g key={s.name}>
                {s.pts.length > 1 && (
                  <polyline points={s.pts.map((p) => `${x(p.t)},${y(p.v)}`).join(' ')} fill="none" stroke={s.color} strokeWidth="2" strokeLinejoin="round" strokeLinecap="round" strokeDasharray={s.dashed ? '5 4' : undefined} />
                )}
                {s.pts.map((p) => (
                  <circle key={p.t} cx={x(p.t)} cy={y(p.v)} r={p.flag === 'critical' ? 5 : 4} fill={p.flag === 'critical' ? CRITICAL : s.color} stroke="#fff" strokeWidth="2" />
                ))}
              </g>
            ))}
            {hoverTime !== null && <line x1={x(hoverTime)} x2={x(hoverTime)} y1={PAD.top} y2={PAD.top + plotH} stroke="#94a3b8" strokeWidth="1" />}
            <rect x={PAD.left} y={PAD.top} width={plotW} height={plotH} fill="transparent" onPointerMove={onMove} onPointerLeave={() => setHoverTime(null)} />
          </svg>
          {hoverTime !== null && hoverRows.length > 0 && (
            <div className="pointer-events-none absolute top-0 z-10 w-[170px] rounded-xl border border-slate-200 bg-white/95 p-2 text-xs shadow-lg" style={{ left: tipLeft }} dir="rtl">
              <p className="mb-1 font-black text-slate-700">{new Date(hoverTime).toLocaleDateString('en-GB')}</p>
              {hoverRows.map((r) => (
                <p key={r.name} className="flex items-center justify-between gap-2 text-slate-700">
                  <span className="inline-flex items-center gap-1"><svg width="12" height="8" aria-hidden="true"><line x1="1" y1="4" x2="11" y2="4" stroke={r.color} strokeWidth="2" strokeDasharray={r.dashed ? '3 2' : undefined} /></svg>{r.name}</span>
                  <b dir="ltr">{fmt(r.point!.v)}{unit ? ` ${unit}` : ''}{r.point!.flag === 'critical' ? ' ⚠ حرج' : ''}</b>
                </p>
              ))}
            </div>
          )}
        </div>
      )}
    </div>
  )
}
