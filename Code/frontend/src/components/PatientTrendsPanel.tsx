import { useEffect, useState } from 'react'
import type { ReactNode } from 'react'
import { api } from '../lib/api'
import { SERIES_COLORS } from '../lib/chartColors'
import { TrendChart } from './TrendChart'
import type { TrendPoint } from './TrendChart'

// "المنحنيات": how a patient's labs, weight, blood pressure and dialysis adequacy moved over the months.

type LabTrend = {
  testCode: string
  testNameAr: string
  unit: string | null
  normalLow: number | null
  normalHigh: number | null
  criticalLow: number | null
  criticalHigh: number | null
  points: Array<{ date: string; value: number; isCritical: boolean; isAbnormal: boolean }>
}
type SessionTrend = { date: string; sessionNo: string | null; preWeight: number | null; postWeight: number | null; preSys: number | null; preDia: number | null; postSys: number | null; postDia: number | null; uf: number | null }
type PatientTrends = { months: number; from: string; dryWeight: number | null; labs: LabTrend[]; sessions: SessionTrend[]; adequacy: Array<{ date: string; urr: number | null; ktV: number | null }> }

const PERIODS: Array<[number, string]> = [[3, '3 أشهر'], [6, '6 أشهر'], [12, 'سنة'], [24, 'سنتان']]
const KEY_TESTS = new Set(['HB', 'PHOSPHORUS', 'CALCIUM', 'POTASSIUM', 'ALBUMIN', 'PTH', 'FERRITIN', 'TSAT'])

function labStatus(test: LabTrend, value: number): { label: string; tone: string } {
  if ((test.criticalLow != null && value <= test.criticalLow) || (test.criticalHigh != null && value >= test.criticalHigh)) return { label: '⚠ حرج', tone: 'bg-rose-100 text-rose-800' }
  if (test.normalLow != null && value < test.normalLow) return { label: '↓ منخفض', tone: 'bg-amber-100 text-amber-800' }
  if (test.normalHigh != null && value > test.normalHigh) return { label: '↑ مرتفع', tone: 'bg-amber-100 text-amber-800' }
  return { label: '✓ طبيعي', tone: 'bg-emerald-50 text-emerald-700' }
}

function rangeText(test: LabTrend) {
  if (test.normalLow != null && test.normalHigh != null) return `الطبيعي ${test.normalLow} – ${test.normalHigh}`
  if (test.normalLow != null) return `الطبيعي ≥ ${test.normalLow}`
  if (test.normalHigh != null) return `الطبيعي ≤ ${test.normalHigh}`
  return ''
}

const num = (value: number | null) => (value == null ? null : Number(value))
const pts = <T extends { date: string }>(rows: T[], pick: (row: T) => number | null): TrendPoint[] => rows.map((row) => ({ date: row.date, value: num(pick(row)) }))

function Card({ title, subtitle, children }: { title: string; subtitle?: string; children: ReactNode }) {
  return (
    <section className="rounded-[1.35rem] border border-slate-100 bg-white p-4 shadow-sm">
      <div className="mb-2">
        <h4 className="font-black text-slate-900">{title}</h4>
        {subtitle && <p className="text-xs font-bold text-slate-500">{subtitle}</p>}
      </div>
      {children}
    </section>
  )
}

function LabTrendCard({ test }: { test: LabTrend }) {
  const last = test.points[test.points.length - 1]
  const prev = test.points[test.points.length - 2]
  const status = labStatus(test, Number(last.value))
  const change = prev ? Number(last.value) - Number(prev.value) : null
  return (
    <section className="rounded-[1.35rem] border border-slate-100 bg-white p-4 shadow-sm">
      <div className="mb-2 flex items-start justify-between gap-2">
        <div>
          <h4 className="font-black text-slate-900">{test.testNameAr}</h4>
          <p className="text-xs font-bold text-slate-500">{[test.unit, rangeText(test), `${test.points.length} نتيجة`].filter(Boolean).join(' · ')}</p>
        </div>
        <div className="text-left">
          <p className="text-xl font-black text-slate-900">{Number(last.value)} <small className="text-xs text-slate-500">{test.unit}</small></p>
          <p className="flex items-center justify-end gap-1 text-xs font-bold">
            {change !== null && change !== 0 && <span className="text-slate-500">{change > 0 ? '▲' : '▼'} {Math.abs(Number(change.toFixed(2)))}</span>}
            <span className={`rounded-full px-2 py-0.5 ${status.tone}`}>{status.label}</span>
          </p>
        </div>
      </div>
      <TrendChart
        height={170}
        unit={test.unit}
        band={{ low: num(test.normalLow), high: num(test.normalHigh) }}
        series={[{ name: test.testNameAr, color: SERIES_COLORS[0], points: test.points.map((p) => ({ date: p.date, value: Number(p.value), flag: p.isCritical ? 'critical' : p.isAbnormal ? 'abnormal' : undefined })) }]}
      />
    </section>
  )
}

export function PatientTrendsPanel({ patientId, token }: { patientId: number; token: string }) {
  const [months, setMonths] = useState(12)
  const [data, setData] = useState<PatientTrends | null>(null)
  const [error, setError] = useState('')
  const [allTests, setAllTests] = useState(false)

  useEffect(() => {
    let alive = true
    api<PatientTrends>(`/api/doctor/patients/${patientId}/trends?months=${months}`, {}, token)
      .then((result) => { if (alive) { setData(result); setError('') } })
      .catch((err) => { if (alive) setError(err instanceof Error ? err.message : 'تعذر تحميل المنحنيات') })
    return () => { alive = false }
  }, [patientId, months, token])

  const sessions = data?.sessions ?? []
  const hasWeight = sessions.some((s) => s.preWeight != null || s.postWeight != null)
  const hasBp = sessions.some((s) => s.preSys != null || s.postSys != null)
  const hasUf = sessions.some((s) => s.uf != null)
  const adequacy = data?.adequacy ?? []
  const labs = data?.labs ?? []
  const shownLabs = allTests ? labs : labs.filter((test) => KEY_TESTS.has(test.testCode))
  const hiddenCount = labs.length - shownLabs.length

  return (
    <div className="grid gap-4">
      <div className="flex flex-wrap items-center justify-between gap-2 rounded-2xl bg-white p-2 shadow-sm">
        <p className="px-2 text-sm font-black text-slate-700">تطور حالة المريض</p>
        <div className="flex gap-1 rounded-xl bg-slate-100 p-1 text-xs font-black">
          {PERIODS.map(([value, label]) => (
            <button key={value} type="button" onClick={() => setMonths(value)} className={`rounded-lg px-3 py-1.5 ${months === value ? 'bg-white text-sky-700 shadow' : 'text-slate-600'}`}>{label}</button>
          ))}
        </div>
      </div>
      {error && <p className="rounded-2xl bg-rose-50 p-3 text-sm font-bold text-rose-700">{error}</p>}
      {!data && !error && <p className="rounded-2xl bg-white p-6 text-center text-sm font-bold text-slate-500">جاري تحميل المنحنيات...</p>}

      {data && (
        <>
          <div className="grid gap-4 xl:grid-cols-2">
            <Card title="الوزن (كغ)" subtitle={data.dryWeight ? `الوزن الجاف في الوصفة: ${Number(data.dryWeight)} كغ` : 'الوزن قبل الجلسة وبعدها'}>
              {hasWeight ? (
                <TrendChart unit="كغ"
                  refLines={data.dryWeight ? [{ value: Number(data.dryWeight), label: 'الوزن الجاف' }] : []}
                  series={[
                    { name: 'قبل الجلسة', color: SERIES_COLORS[0], points: pts(sessions, (s) => s.preWeight) },
                    { name: 'بعد الجلسة', color: SERIES_COLORS[1], points: pts(sessions, (s) => s.postWeight) },
                  ]} />
              ) : <Empty text="لم يُسجَّل وزن في قراءات الجلسات خلال هذه الفترة." />}
            </Card>
            <Card title="ضغط الدم (ملم زئبق)" subtitle="الانقباضي خط متصل، الانبساطي خط متقطع">
              {hasBp ? (
                <TrendChart unit="mmHg"
                  series={[
                    { name: 'انقباضي قبل', color: SERIES_COLORS[0], points: pts(sessions, (s) => s.preSys) },
                    { name: 'انقباضي بعد', color: SERIES_COLORS[1], points: pts(sessions, (s) => s.postSys) },
                    { name: 'انبساطي قبل', color: SERIES_COLORS[0], dashed: true, points: pts(sessions, (s) => s.preDia) },
                    { name: 'انبساطي بعد', color: SERIES_COLORS[1], dashed: true, points: pts(sessions, (s) => s.postDia) },
                  ]} />
              ) : <Empty text="لم يُسجَّل ضغط دم في قراءات الجلسات خلال هذه الفترة." />}
            </Card>
            {hasUf && (
              <Card title="السوائل المسحوبة UF (لتر)" subtitle="كمية السوائل المسحوبة في كل جلسة">
                <TrendChart unit="L" series={[{ name: 'UF', color: SERIES_COLORS[0], points: pts(sessions, (s) => s.uf) }]} />
              </Card>
            )}
            {adequacy.length > 0 && (
              <>
                <Card title="كفاءة الغسيل Kt/V" subtitle="المستهدف 1.2 فأكثر (Daugirdas)">
                  <TrendChart refLines={[{ value: 1.2, label: 'المستهدف 1.2' }]} series={[{ name: 'Kt/V', color: SERIES_COLORS[0], points: pts(adequacy, (a) => a.ktV) }]} />
                </Card>
                <Card title="نسبة إزالة اليوريا URR (%)" subtitle="المستهدف 65% فأكثر">
                  <TrendChart unit="%" refLines={[{ value: 65, label: 'المستهدف 65%' }]} series={[{ name: 'URR', color: SERIES_COLORS[0], points: pts(adequacy, (a) => a.urr) }]} />
                </Card>
              </>
            )}
          </div>

          <div className="flex flex-wrap items-center justify-between gap-2">
            <h3 className="text-lg font-black text-slate-900">التحاليل</h3>
            {labs.length > 0 && (hiddenCount > 0 || allTests) && (
              <button type="button" onClick={() => setAllTests(!allTests)} className="text-sm font-bold text-sky-700 hover:underline">
                {allTests ? 'التحاليل الأساسية فقط' : `عرض كل التحاليل (${hiddenCount} أخرى)`}
              </button>
            )}
          </div>
          {shownLabs.length > 0 ? (
            <div className="grid gap-4 xl:grid-cols-2">
              {shownLabs.map((test) => <LabTrendCard key={test.testCode} test={test} />)}
            </div>
          ) : (
            <Empty text={labs.length ? 'لا توجد نتائج للتحاليل الأساسية في هذه الفترة؛ اعرض كل التحاليل.' : 'لا توجد نتائج تحاليل رقمية في هذه الفترة.'} />
          )}
          <p className="text-xs font-bold text-slate-500">المنطقة الخضراء الفاتحة هي المدى الطبيعي، والنقطة الحمراء نتيجة حرجة. مرّر المؤشر على المنحنى لرؤية القيم، أو اعرضه كجدول.</p>
        </>
      )}
    </div>
  )
}

function Empty({ text }: { text: string }) {
  return <p className="rounded-xl bg-slate-50 p-4 text-center text-xs font-bold text-slate-500">{text}</p>
}
