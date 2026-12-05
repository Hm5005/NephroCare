import { useEffect, useState } from 'react'
import { InfectionBadge, MiniMetric, OverdueOpenSessionsPanel, Panel } from '../components/shared'
import { api } from '../lib/api'
import { rowNumber, rowText, todayInput } from '../lib/shared'
import type { ApiRow, AuthState } from '../types'
import { askConfirm, askReason } from '../lib/dialogs'

// ==================== العناية السريرية والتلوين الفوري للعلامات الحيوية ====================
function getSysColor(val: string | number | undefined | null) {
  if (!val && val !== 0) return 'border-slate-200 focus:border-sky-500'
  const n = Number(val)
  if (isNaN(n) || n === 0) return 'border-slate-200'
  if (n < 90) return 'border-rose-400 bg-rose-50 text-rose-950 font-black ring-2 ring-rose-200 shadow-sm' // هبوط حاد
  if (n > 170) return 'border-amber-400 bg-amber-50 text-amber-950 font-black ring-2 ring-amber-200 shadow-sm' // ارتفاع شديد
  return 'border-emerald-300 bg-emerald-50/50 text-emerald-950 font-bold'
}

function getDiaColor(val: string | number | undefined | null) {
  if (!val && val !== 0) return 'border-slate-200 focus:border-sky-500'
  const n = Number(val)
  if (isNaN(n) || n === 0) return 'border-slate-200'
  if (n < 50 || n > 105) return 'border-rose-400 bg-rose-50 text-rose-950 font-black ring-2 ring-rose-200 shadow-sm'
  return 'border-emerald-300 bg-emerald-50/50 text-emerald-950 font-bold'
}

function getPulseColor(val: string | number | undefined | null) {
  if (!val && val !== 0) return 'border-slate-200 focus:border-sky-500'
  const n = Number(val)
  if (isNaN(n) || n === 0) return 'border-slate-200'
  if (n < 50 || n > 110) return 'border-amber-400 bg-amber-50 text-amber-950 font-black shadow-sm'
  return 'border-emerald-300 bg-emerald-50/50 text-emerald-950 font-bold'
}

function getSpo2Color(val: string | number | undefined | null) {
  if (!val && val !== 0) return 'border-slate-200 focus:border-sky-500'
  const n = Number(val)
  if (isNaN(n) || n === 0) return 'border-slate-200'
  if (n < 92) return 'border-rose-500 bg-rose-50 text-rose-950 font-black ring-2 ring-rose-300 animate-pulse shadow-sm'
  return 'border-emerald-300 bg-emerald-50/50 text-emerald-950 font-bold'
}

type Vitals = { preWeightKg: string; preSystolicBp: string; preDiastolicBp: string; postWeightKg: string; postSystolicBp: string; postDiastolicBp: string }

const num = (v: string) => (v.trim() === '' ? null : Number(v))
const vitalsBody = (v: Vitals) => ({
  preWeightKg: num(v.preWeightKg), preSystolicBp: num(v.preSystolicBp), preDiastolicBp: num(v.preDiastolicBp),
  postWeightKg: num(v.postWeightKg), postSystolicBp: num(v.postSystolicBp), postDiastolicBp: num(v.postDiastolicBp),
})
const vitalsFromRow = (row: ApiRow): Vitals => ({
  preWeightKg: rowText(row, 'preWeightKg'), preSystolicBp: rowText(row, 'startSystolicBP'), preDiastolicBp: rowText(row, 'startDiastolicBP'),
  postWeightKg: rowText(row, 'postWeightKg'), postSystolicBp: rowText(row, 'endSystolicBP'), postDiastolicBp: rowText(row, 'endDiastolicBP'),
})

export function NursingDailyWorkspacePage({ auth, onSessionEdit }: { auth: AuthState; onSessionEdit: (id: number) => void }) {
  const [date, setDate] = useState(todayInput())
  const [data, setData] = useState<{ rows: ApiRow[]; summary: ApiRow } | null>(null)
  const [forms, setForms] = useState<Record<number, { readingHourNo: string; systolicBp: string; diastolicBp: string; pulse: string; spo2: string; bfrMlMin: string; vp: string; ufRateMlHour: string; temperatureC: string; comments: string }>>({})
  const [vitals, setVitals] = useState<Record<number, Vitals>>({})
  const [message, setMessage] = useState('')
  const [error, setError] = useState('')
  const [stageFilter, setStageFilter] = useState<'all' | 'critical' | 'due' | 'monitoring' | 'ready'>('all')
  // Ticks every minute so "reading due" badges update without reloading.
  const [now, setNow] = useState(() => Date.now())
  useEffect(() => {
    const timer = window.setInterval(() => setNow(Date.now()), 60000)
    return () => window.clearInterval(timer)
  }, [])

  const load = async () => {
    setError('')
    const result = await api<{ rows: ApiRow[]; summary: ApiRow }>(`/api/enterprise/nursing/open-sessions?date=${encodeURIComponent(date)}`, {}, auth.token)
    setData(result)
  }

  useEffect(() => {
    load().catch((err) => setError(err.message))
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [auth.token, date])

  const nextHourFor = (sessionId: number) => {
    const row = (data?.rows ?? []).find((item) => Number(item.dialysisSessionID) === sessionId)
    const last = row?.lastReadingHourNo
    return last == null || last === '' ? '0' : String(Math.min(Number(last) + 1, 4))
  }
  const formFor = (sessionId: number) => forms[sessionId] ?? { readingHourNo: nextHourFor(sessionId), systolicBp: '', diastolicBp: '', pulse: '', spo2: '', bfrMlMin: '', vp: '', ufRateMlHour: '', temperatureC: '', comments: '' }
  const setFormFor = (sessionId: number, patch: Partial<ReturnType<typeof formFor>>) => setForms((current) => ({ ...current, [sessionId]: { ...formFor(sessionId), ...patch } }))
  const vitalsFor = (row: ApiRow) => vitals[rowNumber(row, 'dialysisSessionID')] ?? vitalsFromRow(row)
  const setVitalsFor = (row: ApiRow, patch: Partial<Vitals>) => setVitals((current) => ({ ...current, [rowNumber(row, 'dialysisSessionID')]: { ...vitalsFor(row), ...patch } }))
  const saveVitals = async (row: ApiRow) => {
    const sessionId = rowNumber(row, 'dialysisSessionID')
    setMessage('')
    setError('')
    try {
      await api(`/api/sessions/${sessionId}/vitals`, { method: 'PUT', body: JSON.stringify(vitalsBody(vitalsFor(row))) }, auth.token)
      setMessage('تم حفظ الوزن والضغط.')
      setVitals((current) => { const next = { ...current }; delete next[sessionId]; return next })
      await load()
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر حفظ الوزن والضغط')
    }
  }
  // The nurse ends the session with the after-session weight and pressure; it moves to the doctor's list for approval.
  const endSession = async (row: ApiRow) => {
    const sessionId = rowNumber(row, 'dialysisSessionID')
    if (!await askConfirm('إنهاء الجلسة؟ سيُحفظ الوزن والضغط، ويُحرَّر الجهاز وتُقفل القراءات، وتُرسل للطبيب للاعتماد.')) return
    setMessage('')
    setError('')
    try {
      await api(`/api/sessions/${sessionId}/end`, { method: 'POST', body: JSON.stringify({ vitals: vitalsBody(vitalsFor(row)) }) }, auth.token)
      setMessage('تم إنهاء الجلسة وإرسالها للطبيب للاعتماد.')
      await load()
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر إنهاء الجلسة')
    }
  }
  // Emergency stop: the patient comes off the machine now; the doctor is alerted at once.
  const emergencyStop = async (row: ApiRow) => {
    const sessionId = rowNumber(row, 'dialysisSessionID')
    const reason = await askReason(`إيقاف طارئ لجلسة ${rowText(row, 'patientName')}. اكتب سبب الإيقاف (مثل: هبوط حاد في الضغط، تشنج، نزيف في الوصلة).`, { title: 'إيقاف طارئ', confirmLabel: 'إيقاف الجلسة الآن', minLength: 5 })
    if (!reason) return
    setMessage('')
    setError('')
    try {
      await api(`/api/sessions/${sessionId}/emergency-stop`, { method: 'POST', body: JSON.stringify({ reason, vitals: vitalsBody(vitalsFor(row)) }) }, auth.token)
      setMessage('تم إيقاف الجلسة طارئًا وإبلاغ الطبيب.')
      await load()
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر الإيقاف الطارئ')
    }
  }

  const saveReading = async (sessionId: number) => {
    const form = formFor(sessionId)
    setMessage('')
    setError('')
    try {
      await api(`/api/enterprise/sessions/${sessionId}/readings`, {
        method: 'POST',
        body: JSON.stringify({
          readingHourNo: Number(form.readingHourNo),
          systolicBp: form.systolicBp ? Number(form.systolicBp) : null,
          diastolicBp: form.diastolicBp ? Number(form.diastolicBp) : null,
          pulse: form.pulse ? Number(form.pulse) : null,
          spo2: form.spo2 ? Number(form.spo2) : null,
          bfrMlMin: form.bfrMlMin ? Number(form.bfrMlMin) : null,
          vp: form.vp ? Number(form.vp) : null,
          ufRateMlHour: form.ufRateMlHour ? Number(form.ufRateMlHour) : null,
          temperatureC: form.temperatureC ? Number(form.temperatureC) : null,
          comments: form.comments || null,
        }),
      }, auth.token)
      setMessage('تم حفظ قراءة التمريض وربط التنبيهات بالجلسة.')
      setForms((current) => {
        const currentForm = current[sessionId] ?? form
        const nextHour = Math.min(Number(currentForm.readingHourNo || '0') + 1, 4)
        return { ...current, [sessionId]: { ...currentForm, readingHourNo: String(nextHour), systolicBp: '', diastolicBp: '', pulse: '', spo2: '', bfrMlMin: '', vp: '', ufRateMlHour: '', temperatureC: '', comments: '' } }
      })
      await load()
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر حفظ قراءة التمريض')
    }
  }

  const summary = data?.summary ?? {}
  // Stage of each open session, so the nurse sees first what needs a hand now.
  const stageOf = (row: ApiRow): 'critical' | 'due' | 'ready' | 'monitoring' => {
    if (Number(row.lastSystolicBP ?? 999) < 90 || Number(row.lastSPO2 ?? 100) < 92) return 'critical'
    if (Number(row.lastReadingHourNo ?? -1) >= 4) return 'ready'
    const lastAt = row.lastReadingTime ? new Date(String(row.lastReadingTime)).getTime() : NaN
    const minutesSinceLast = Number.isNaN(lastAt) ? Number(row.elapsedMinutes ?? 0) : (now - lastAt) / 60000
    if (Number(row.readingCount ?? 0) === 0 || minutesSinceLast >= 60) return 'due'
    return 'monitoring'
  }
  const stageOrder = { critical: 0, due: 1, monitoring: 2, ready: 3 } as const
  const allRows = [...(data?.rows ?? [])].sort((a, b) => stageOrder[stageOf(a)] - stageOrder[stageOf(b)])
  const stageCounts = allRows.reduce<Record<'critical' | 'due' | 'monitoring' | 'ready', number>>((acc, row) => { acc[stageOf(row)] += 1; return acc }, { critical: 0, due: 0, monitoring: 0, ready: 0 })
  const rows = stageFilter === 'all' ? allRows : allRows.filter((row) => stageOf(row) === stageFilter)
  const stageChips: Array<[typeof stageFilter, string, number, string]> = [
    ['all', 'الكل', allRows.length, 'bg-slate-100 text-slate-700'],
    ['critical', 'قراءة حرجة', stageCounts.critical, 'bg-rose-100 text-rose-800'],
    ['due', 'تحتاج قراءة الآن', stageCounts.due, 'bg-amber-100 text-amber-800'],
    ['monitoring', 'تحت المتابعة', stageCounts.monitoring, 'bg-sky-100 text-sky-800'],
    ['ready', 'جاهزة للطبيب', stageCounts.ready, 'bg-emerald-100 text-emerald-800'],
  ]
  return (
    <div className="grid gap-6">
      <OverdueOpenSessionsPanel auth={auth} onSessionEdit={onSessionEdit} onChanged={() => load().catch((err) => setError(err.message))} />
      <section className="overflow-hidden rounded-[28px] border border-cyan-100 bg-white shadow-sm">
        <div className="grid gap-4 bg-gradient-to-l from-cyan-700 via-sky-700 to-emerald-600 p-5 text-white lg:grid-cols-[1fr_auto] lg:items-end">
          <div>
            <p className="text-xs font-black text-cyan-100">Nursing Daily Workspace</p>
            <h2 className="mt-1 text-2xl font-black">شاشة التمريض اليومية</h2>
            <p className="mt-2 max-w-3xl text-sm leading-7 text-cyan-50">متابعة الجلسات المفتوحة فقط وإدخال القراءات الساعية بسرعة أثناء التشغيل.</p>
          </div>
          <div className="flex flex-wrap gap-2">
            <input className="input bg-white text-slate-900" type="date" value={date} onChange={(event) => setDate(event.target.value || todayInput())} />
            <button className="rounded-2xl bg-white/15 px-4 py-2 text-sm font-black ring-1 ring-white/20" onClick={() => load()}>تحديث</button>
          </div>
        </div>
      </section>

      <div className="grid gap-3 md:grid-cols-4">
        <MiniMetric label="جلسات مفتوحة" value={Number(summary.openSessions ?? rows.length ?? 0)} />
        <MiniMetric label="قراءات حرجة" value={Number(summary.criticalVitals ?? 0)} />
        <MiniMetric label="بدون قراءة" value={Number(summary.missingReadings ?? 0)} />
        <MiniMetric label="مضاعفات" value={Number(summary.complications ?? 0)} />
      </div>

      {message && <div className="rounded-2xl bg-emerald-50 p-3 text-sm font-bold text-emerald-700">{message}</div>}
      {error && <div className="rounded-2xl bg-red-50 p-3 text-sm font-bold text-red-700">{error}</div>}

      <div className="flex flex-wrap gap-2">
        {stageChips.map(([id, label, count, tone]) => (
          <button key={id} type="button" onClick={() => setStageFilter(id)} className={`rounded-2xl px-4 py-2 text-sm font-black ${tone} ${stageFilter === id ? 'ring-2 ring-offset-1 ring-slate-500' : 'opacity-80'}`}>
            {label} ({count})
          </button>
        ))}
      </div>

      {!rows.length ? (
        <Panel>
          <p className="rounded-2xl bg-slate-50 p-6 text-center text-sm font-bold text-slate-500">{allRows.length ? 'لا توجد جلسات في هذه المرحلة.' : 'لا توجد جلسات مفتوحة للتمريض في التاريخ المحدد.'}</p>
        </Panel>
      ) : (
        <div className="grid gap-4 xl:grid-cols-2">
          {rows.map((row) => {
            const sessionId = rowNumber(row, 'dialysisSessionID')
            const form = formFor(sessionId)
            const critical = Number(row.lastSystolicBP ?? 999) < 90 || Number(row.lastSPO2 ?? 100) < 92
            return (
              <article key={sessionId} className={`rounded-[1.35rem] border bg-white p-4 shadow-sm ${critical ? 'border-rose-200 ring-2 ring-rose-100' : 'border-slate-100'}`}>
                <div className="flex flex-col gap-3 lg:flex-row lg:items-start lg:justify-between">
                  <div>
                    <div className="flex flex-wrap items-center gap-2">
                      <h3 className="text-lg font-black text-slate-950">{rowText(row, 'patientName')}</h3>
                      <span className="rounded-full bg-sky-50 px-3 py-1 text-xs font-black text-sky-700">{rowText(row, 'sessionNo')}</span>
                      <InfectionBadge typeId={Number(row.currentInfectionTypeID ?? row.infectionTypeID)} typeName={rowText(row, 'infectionNameAr')} />
                      {critical && <span className="rounded-full bg-rose-50 px-3 py-1 text-xs font-black text-rose-700">قراءة حرجة</span>}
                      {!critical && stageOf(row) === 'due' && <span className="rounded-full bg-amber-50 px-3 py-1 text-xs font-black text-amber-700">{Number(row.readingCount ?? 0) === 0 ? 'لم تُسجل أي قراءة' : 'قراءة متأخرة'}</span>}
                      {stageOf(row) === 'ready' && <span className="rounded-full bg-emerald-50 px-3 py-1 text-xs font-black text-emerald-700">جاهزة للطبيب</span>}
                    </div>
                    <p className="mt-2 text-xs font-bold text-slate-500">
                      ملف {rowText(row, 'medicalRecordNo')} - {rowText(row, 'groupNameAr') || '-'} - {rowText(row, 'machineCode') || 'بدون جهاز'}
                    </p>
                  </div>
                  <div className="flex flex-wrap gap-2">
                    <button className="btn-secondary px-4 py-2" onClick={() => onSessionEdit(sessionId)}>فتح ملف الجلسة</button>
                    <button className="btn-primary px-4 py-2" disabled={Number(row.readingCount ?? 0) === 0} title={Number(row.readingCount ?? 0) === 0 ? 'سجّل قراءة واحدة على الأقل قبل الإنهاء' : 'يتطلب الوزن والضغط قبل الجلسة وبعدها'} onClick={() => endSession(row)}>إنهاء الجلسة</button>
                    <button className="rounded-2xl bg-rose-600 px-4 py-2 text-sm font-black text-white shadow-sm hover:bg-rose-700" onClick={() => emergencyStop(row)}>إيقاف طارئ</button>
                  </div>
                </div>
                <div className="mt-4 grid gap-2 text-xs font-bold text-slate-600 sm:grid-cols-4">
                  <span>آخر BP: <b className="text-slate-900">{rowText(row, 'lastSystolicBP') || '-'}/{rowText(row, 'lastDiastolicBP') || '-'}</b></span>
                  <span>Pulse: <b className="text-slate-900">{rowText(row, 'lastPulse') || '-'}</b></span>
                  <span>SPO2: <b className="text-slate-900">{rowText(row, 'lastSPO2') || '-'}</b></span>
                  <span>قراءات: <b className="text-slate-900">{rowText(row, 'readingCount') || '0'}</b></span>
                </div>
                {(() => {
                  const v = vitalsFor(row)
                  return (
                    <div className="mt-4 grid gap-2 rounded-2xl border border-slate-100 bg-slate-50/70 p-3 md:grid-cols-[auto_1fr_1fr_1fr_auto] md:items-center">
                      <b className="text-xs font-black text-slate-700">قبل الجلسة</b>
                      <input className="input" inputMode="decimal" placeholder="الوزن كجم" value={v.preWeightKg} onChange={(e) => setVitalsFor(row, { preWeightKg: e.target.value })} />
                      <input className={`input ${getSysColor(v.preSystolicBp)}`} inputMode="numeric" placeholder="الضغط الانقباضي" value={v.preSystolicBp} onChange={(e) => setVitalsFor(row, { preSystolicBp: e.target.value })} />
                      <input className={`input ${getDiaColor(v.preDiastolicBp)}`} inputMode="numeric" placeholder="الضغط الانبساطي" value={v.preDiastolicBp} onChange={(e) => setVitalsFor(row, { preDiastolicBp: e.target.value })} />
                      <span className="hidden md:block" />
                      <b className="text-xs font-black text-slate-700">بعد الجلسة</b>
                      <input className="input" inputMode="decimal" placeholder="الوزن كجم" value={v.postWeightKg} onChange={(e) => setVitalsFor(row, { postWeightKg: e.target.value })} />
                      <input className={`input ${getSysColor(v.postSystolicBp)}`} inputMode="numeric" placeholder="الضغط الانقباضي" value={v.postSystolicBp} onChange={(e) => setVitalsFor(row, { postSystolicBp: e.target.value })} />
                      <input className={`input ${getDiaColor(v.postDiastolicBp)}`} inputMode="numeric" placeholder="الضغط الانبساطي" value={v.postDiastolicBp} onChange={(e) => setVitalsFor(row, { postDiastolicBp: e.target.value })} />
                      <button type="button" className="btn-secondary px-4 py-2" onClick={() => saveVitals(row)}>حفظ الوزن والضغط</button>
                      {v.preWeightKg && v.postWeightKg && <p className="text-xs font-bold text-slate-500 md:col-span-5">الماء المسحوب تقريبًا: {(Number(v.preWeightKg) - Number(v.postWeightKg)).toFixed(1)} لتر</p>}
                    </div>
                  )
                })()}
                <div className="mt-4 grid gap-2 md:grid-cols-6">
                  <select className="input" value={form.readingHourNo} onChange={(event) => setFormFor(sessionId, { readingHourNo: event.target.value })}>
                    <option value="0">Start</option>
                    <option value="1">1</option>
                    <option value="2">2</option>
                    <option value="3">3</option>
                    <option value="4">End</option>
                  </select>
                  <input className={`input transition-all ${getSysColor(form.systolicBp)}`} placeholder="SYS (الانقباضي)" title="الضغط الانقباضي - يتلون تلقائياً إذا انخفض < 90 أو ارتفع > 170" value={form.systolicBp} onChange={(event) => setFormFor(sessionId, { systolicBp: event.target.value })} />
                  <input className={`input transition-all ${getDiaColor(form.diastolicBp)}`} placeholder="DIA (الانبساطي)" title="الضغط الانبساطي" value={form.diastolicBp} onChange={(event) => setFormFor(sessionId, { diastolicBp: event.target.value })} />
                  <input className={`input transition-all ${getPulseColor(form.pulse)}`} placeholder="Pulse (النبض)" title="معدل النبض" value={form.pulse} onChange={(event) => setFormFor(sessionId, { pulse: event.target.value })} />
                  <input className={`input transition-all ${getSpo2Color(form.spo2)}`} placeholder="SPO2 (الأكسجين)" title="نسبة تشبع الأكسجين - يومض بالأحمر إذا انخفض < 92" value={form.spo2} onChange={(event) => setFormFor(sessionId, { spo2: event.target.value })} />
                  <input className="input" placeholder="Temp" value={form.temperatureC} onChange={(event) => setFormFor(sessionId, { temperatureC: event.target.value })} />
                  <input className="input" placeholder="BFR" value={form.bfrMlMin} onChange={(event) => setFormFor(sessionId, { bfrMlMin: event.target.value })} />
                  <input className="input" placeholder="VP" value={form.vp} onChange={(event) => setFormFor(sessionId, { vp: event.target.value })} />
                  <input className="input" placeholder="UF Rate" value={form.ufRateMlHour} onChange={(event) => setFormFor(sessionId, { ufRateMlHour: event.target.value })} />
                  <input className="input md:col-span-2" placeholder="ملاحظات التمريض" value={form.comments} onChange={(event) => setFormFor(sessionId, { comments: event.target.value })} />
                  <button className="btn-primary" onClick={() => saveReading(sessionId)}>حفظ القراءة</button>
                </div>
              </article>
            )
          })}
        </div>
      )}
    </div>
  )
}
