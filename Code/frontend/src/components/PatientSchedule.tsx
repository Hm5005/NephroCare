import { CalendarDays, ChevronLeft, ChevronRight, FileSpreadsheet, Printer } from 'lucide-react'
import { useEffect, useMemo, useState } from 'react'
import { api } from '../lib/api'
import { downloadAuthorizedFile, openAuthorizedDocument, todayInput } from '../lib/shared'
import type { AuthState } from '../types'
import { MiniMetric, Notice, Panel, TabBar } from './shared'

// ---------------------------------------------------------------------------
// The patients' dialysis schedule over a week or a month, and the doctors' schedule (patients per doctor per day).
// Rows come from /api/schedule/calendar: one per patient per due day (treatment group days), with what happened on
// past days. Used as its own screen and, with `mine`, as the doctor's own schedule in the doctor workspace.
// ---------------------------------------------------------------------------

type ScheduleRow = {
  scheduleDate: string
  dayName: string
  isExtra: boolean
  patientId: number
  medicalRecordNo: string | null
  patientName: string
  treatmentGroupId: number
  groupNameAr: string | null
  scheduledDays: string | null
  shiftTypeId: number | null
  shiftNameAr: string | null
  shiftSort: number
  startTime: string | null
  doctorStaffId: number | null
  doctorName: string
  statusCode: string
  statusName: string
  sessionNo: string | null
  machineCode: string | null
  absenceReason: string | null
}

type GroupOption = { treatmentGroupId: number; groupNameAr: string; shiftTypeId: number | null; shiftNameAr: string | null }
type DoctorOption = { staffId: number; fullNameAr: string }
type CalendarData = { from: string; to: string; today: string; rows: ScheduleRow[]; groups: GroupOption[]; doctors: DoctorOption[] }

type View = 'week' | 'month' | 'doctors'

const WEEK_DAYS = ['السبت', 'الأحد', 'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة']
const MONTHS = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر']

// Dates are handled as local yyyy-mm-dd strings to stay clear of time-zone shifts.
const parse = (value: string) => { const [y, m, d] = value.split('-').map(Number); return new Date(y, m - 1, d) }
const fmt = (date: Date) => `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, '0')}-${String(date.getDate()).padStart(2, '0')}`
const addDays = (value: string, days: number) => { const d = parse(value); d.setDate(d.getDate() + days); return fmt(d) }
const weekStart = (value: string) => { const d = parse(value); return addDays(value, -((d.getDay() + 1) % 7)) } // weeks start on Saturday
const monthStart = (value: string) => { const d = parse(value); return fmt(new Date(d.getFullYear(), d.getMonth(), 1)) }
const monthEnd = (value: string) => { const d = parse(value); return fmt(new Date(d.getFullYear(), d.getMonth() + 1, 0)) }
const shortDate = (value: string) => { const d = parse(value); return `${d.getDate()}/${d.getMonth() + 1}` }
const longDate = (value: string) => { const d = parse(value); return `${WEEK_DAYS[(d.getDay() + 1) % 7]} ${d.getDate()} ${MONTHS[d.getMonth()]} ${d.getFullYear()}` }
const daysBetween = (from: string, to: string) => { const out: string[] = []; for (let d = from; d <= to; d = addDays(d, 1)) out.push(d); return out }

const attended = (code: string) => code === 'PRESENT' || code === 'COMPLETED'
const absent = (code: string) => code.startsWith('ABSENT')

const STATUS_STYLE: Record<string, string> = {
  SCHEDULED: 'bg-sky-50 text-sky-800 ring-sky-200',
  PENDING: 'bg-amber-50 text-amber-800 ring-amber-200',
  PRESENT: 'bg-emerald-50 text-emerald-800 ring-emerald-200',
  COMPLETED: 'bg-emerald-100 text-emerald-900 ring-emerald-300',
  ABSENT: 'bg-rose-50 text-rose-800 ring-rose-200',
  ABSENT_EXCUSED: 'bg-orange-50 text-orange-800 ring-orange-200',
  ABSENT_UNEXCUSED: 'bg-rose-50 text-rose-800 ring-rose-200',
  CANCELLED: 'bg-slate-100 text-slate-500 ring-slate-200 line-through',
  NOT_RECORDED: 'bg-slate-50 text-slate-500 ring-slate-200',
}
const SHORT_LABEL: Record<string, string> = {
  SCHEDULED: 'مجدول', PENDING: 'اليوم', PRESENT: 'حاضر', COMPLETED: 'أكمل', ABSENT: 'غائب',
  ABSENT_EXCUSED: 'غائب بعذر', ABSENT_UNEXCUSED: 'غائب', CANCELLED: 'ملغاة', NOT_RECORDED: 'لم يُسجَّل',
}

function StatusChip({ row, short = true }: { row: ScheduleRow; short?: boolean }) {
  return (
    <span title={`${row.statusName}${row.isExtra ? ' — جلسة خارج أيام المجموعة' : ''}${row.absenceReason ? ` — ${row.absenceReason}` : ''}`}
      className={`inline-flex items-center gap-1 whitespace-nowrap rounded-lg px-2 py-0.5 text-xs font-black ring-1 ${STATUS_STYLE[row.statusCode] ?? STATUS_STYLE.SCHEDULED}`}>
      {short ? SHORT_LABEL[row.statusCode] ?? row.statusName : row.statusName}
      {row.isExtra && <b className="text-[10px]">+</b>}
    </span>
  )
}

export function PatientSchedule({ auth, mine = false }: { auth: AuthState; mine?: boolean }) {
  const [view, setView] = useState<View>('week')
  const [anchor, setAnchor] = useState(todayInput())
  const [doctorId, setDoctorId] = useState('')
  const [groupId, setGroupId] = useState('')
  const [shiftId, setShiftId] = useState('')
  const [search, setSearch] = useState('')
  const [selected, setSelected] = useState<{ date: string; doctor?: number | null } | null>(null)
  const [data, setData] = useState<CalendarData | null>(null)
  const [error, setError] = useState('')
  const [loadedKey, setLoadedKey] = useState('')

  const from = view === 'month' ? monthStart(anchor) : weekStart(anchor)
  const to = view === 'month' ? monthEnd(anchor) : addDays(from, 6)

  const requestKey = (() => {
    const params = new URLSearchParams({ from, to })
    if (doctorId && !mine) params.set('doctorId', doctorId)
    if (groupId) params.set('treatmentGroupId', groupId)
    if (shiftId) params.set('shiftTypeId', shiftId)
    if (mine) params.set('mine', 'true')
    return params.toString()
  })()
  useEffect(() => {
    let cancelled = false
    api<CalendarData>(`/api/schedule/calendar?${requestKey}`, {}, auth.token)
      .then((result) => { if (!cancelled) { setData(result); setError('') } })
      .catch((err) => { if (!cancelled) setError(err instanceof Error ? err.message : 'تعذر تحميل الجدول') })
      .finally(() => { if (!cancelled) setLoadedKey(requestKey) })
    return () => { cancelled = true }
  }, [auth.token, requestKey])

  const loading = loadedKey !== requestKey
  const today = data?.today ?? todayInput()
  const days = useMemo(() => daysBetween(from, to), [from, to])
  const rows = useMemo(() => {
    const text = search.trim()
    const all = data?.rows ?? []
    return text ? all.filter((r) => r.patientName.includes(text) || (r.medicalRecordNo ?? '').includes(text)) : all
  }, [data, search])
  const shifts = useMemo(() => {
    const seen = new Map<number, string>()
    for (const g of data?.groups ?? []) if (g.shiftTypeId && g.shiftNameAr) seen.set(g.shiftTypeId, g.shiftNameAr)
    return [...seen.entries()]
  }, [data])

  const totals = useMemo(() => ({
    patients: new Set(rows.map((r) => r.patientId)).size,
    sessions: rows.filter((r) => r.statusCode !== 'CANCELLED').length,
    attended: rows.filter((r) => attended(r.statusCode)).length,
    absent: rows.filter((r) => absent(r.statusCode)).length,
  }), [rows])

  const move = (step: number) => {
    setSelected(null)
    if (view === 'month') { const d = parse(anchor); setAnchor(fmt(new Date(d.getFullYear(), d.getMonth() + step, 1))) }
    else setAnchor(addDays(anchor, 7 * step))
  }

  const report = async (kind: 'print' | 'excel', code: 'PATIENT_SCHEDULE' | 'DOCTOR_SCHEDULE') => {
    const params = new URLSearchParams({ from, to })
    if (doctorId && !mine) params.set('doctorId', doctorId)
    try {
      if (kind === 'print') await openAuthorizedDocument(auth, `/api/enterprise/reports/official/${code}?${params}`)
      else {
        params.set('format', 'XLSX')
        await downloadAuthorizedFile(auth, `/api/enterprise/reports/export/${code}?${params}`, `${code}-${from}.xlsx`)
      }
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر فتح التقرير')
    }
  }

  const periodTitle = view === 'month'
    ? `${MONTHS[parse(from).getMonth()]} ${parse(from).getFullYear()}`
    : `الأسبوع من ${longDate(from)} إلى ${longDate(to)}`
  const tabs: ReadonlyArray<readonly [View, string]> = mine
    ? [['week', 'أسبوعي'], ['month', 'شهري']]
    : [['week', 'جدول المرضى الأسبوعي'], ['month', 'الجدول الشهري'], ['doctors', 'جدول الأطباء']]
  const reportCode = view === 'doctors' ? 'DOCTOR_SCHEDULE' : 'PATIENT_SCHEDULE'

  return (
    <div className="space-y-4">
      <Panel>
        <TabBar tabs={tabs} active={view} onChange={(v) => { setView(v); setSelected(null) }} />
        <div className="mt-4 flex flex-wrap items-end gap-2">
          <div className="flex items-center gap-1">
            <button type="button" className="btn-secondary px-3" onClick={() => move(-1)} title={view === 'month' ? 'الشهر السابق' : 'الأسبوع السابق'}><ChevronRight className="h-4 w-4" /></button>
            <button type="button" className="btn-secondary" onClick={() => { setAnchor(todayInput()); setSelected(null) }}>{view === 'month' ? 'هذا الشهر' : 'هذا الأسبوع'}</button>
            <button type="button" className="btn-secondary px-3" onClick={() => move(1)} title={view === 'month' ? 'الشهر التالي' : 'الأسبوع التالي'}><ChevronLeft className="h-4 w-4" /></button>
          </div>
          <label className="field">التاريخ<input type="date" className="input" value={anchor} onChange={(e) => { if (e.target.value) { setAnchor(e.target.value); setSelected(null) } }} /></label>
          {!mine && (
            <label className="field min-w-44">الطبيب
              <select className="input" value={doctorId} onChange={(e) => setDoctorId(e.target.value)}>
                <option value="">كل الأطباء</option>
                {(data?.doctors ?? []).map((d) => <option key={d.staffId} value={d.staffId}>{d.fullNameAr}</option>)}
              </select>
            </label>
          )}
          <label className="field min-w-44">المجموعة العلاجية
            <select className="input" value={groupId} onChange={(e) => setGroupId(e.target.value)}>
              <option value="">كل المجموعات</option>
              {(data?.groups ?? []).map((g) => <option key={g.treatmentGroupId} value={g.treatmentGroupId}>{g.groupNameAr}</option>)}
            </select>
          </label>
          <label className="field min-w-36">الوردية
            <select className="input" value={shiftId} onChange={(e) => setShiftId(e.target.value)}>
              <option value="">كل الورديات</option>
              {shifts.map(([id, name]) => <option key={id} value={id}>{name}</option>)}
            </select>
          </label>
          <label className="field min-w-48 flex-1">بحث عن مريض<input className="input" value={search} placeholder="الاسم أو رقم الملف" onChange={(e) => setSearch(e.target.value)} /></label>
          <div className="flex gap-2">
            <button type="button" className="btn-secondary inline-flex items-center gap-2" onClick={() => report('print', reportCode)}><Printer className="h-4 w-4" />طباعة</button>
            <button type="button" className="btn-secondary inline-flex items-center gap-2" onClick={() => report('excel', reportCode)}><FileSpreadsheet className="h-4 w-4" />Excel</button>
          </div>
        </div>
        <div className="mt-4 flex flex-wrap items-center gap-2 text-sm">
          <CalendarDays className="h-4 w-4 text-sky-700" />
          <b className="text-slate-800">{periodTitle}</b>
          {loading && <span className="text-xs font-bold text-slate-400">جاري التحميل...</span>}
        </div>
        <Notice error={error} />
      </Panel>

      <div className="grid grid-cols-2 gap-3 md:grid-cols-4">
        <MiniMetric label="عدد المرضى" value={totals.patients} />
        <MiniMetric label="الجلسات المجدولة" value={totals.sessions} />
        <MiniMetric label="حضروا" value={totals.attended} />
        <MiniMetric label="غابوا" value={totals.absent} />
      </div>

      {view === 'week' && <WeekGrid rows={rows} days={days} today={today} showDoctor={!mine} />}
      {view === 'month' && <MonthGrid rows={rows} days={days} today={today} selected={selected?.date ?? null} onSelect={(date) => setSelected({ date })} />}
      {view === 'doctors' && <DoctorsGrid rows={rows} days={days} today={today} selected={selected} onSelect={setSelected} />}
      {selected && view !== 'week' && (
        <DayList
          title={`${longDate(selected.date)}${selected.doctor !== undefined ? ` — ${rows.find((r) => r.doctorStaffId === selected.doctor)?.doctorName ?? 'بدون طبيب'}` : ''}`}
          rows={rows.filter((r) => r.scheduleDate === selected.date && (selected.doctor === undefined || r.doctorStaffId === selected.doctor))}
          showDoctor={!mine && selected.doctor === undefined}
          onClose={() => setSelected(null)}
        />
      )}
      <Legend />
    </div>
  )
}

function Legend() {
  return (
    <div className="flex flex-wrap items-center gap-2 text-xs font-bold text-slate-500">
      <span>دليل الألوان:</span>
      {['SCHEDULED', 'PENDING', 'PRESENT', 'COMPLETED', 'ABSENT_EXCUSED', 'ABSENT_UNEXCUSED', 'NOT_RECORDED'].map((code) => (
        <span key={code} className={`rounded-lg px-2 py-0.5 ring-1 ${STATUS_STYLE[code]}`}>{SHORT_LABEL[code]}</span>
      ))}
      <span>علامة + تعني جلسة في يوم خارج أيام المجموعة.</span>
    </div>
  )
}

function DayHeader({ date, today }: { date: string; today: string }) {
  return (
    <th className={`min-w-24 text-center ${date === today ? 'bg-sky-100 text-sky-900' : ''}`}>
      <span className="block">{WEEK_DAYS[(parse(date).getDay() + 1) % 7]}</span>
      <span className="block text-xs font-bold text-slate-500">{shortDate(date)}</span>
    </th>
  )
}

function WeekGrid({ rows, days, today, showDoctor }: { rows: ScheduleRow[]; days: string[]; today: string; showDoctor: boolean }) {
  // One line per patient, in schedule order (shift, start time, group, name).
  const patients = useMemo(() => {
    const map = new Map<number, { first: ScheduleRow; byDate: Map<string, ScheduleRow> }>()
    for (const r of rows) {
      const entry = map.get(r.patientId) ?? { first: r, byDate: new Map() }
      if (entry.first.isExtra && !r.isExtra) entry.first = r // prefer a regular day as the patient's reference row
      entry.byDate.set(r.scheduleDate, r)
      map.set(r.patientId, entry)
    }
    return [...map.values()].sort((a, b) =>
      a.first.shiftSort - b.first.shiftSort || (a.first.startTime ?? '').localeCompare(b.first.startTime ?? '') ||
      (a.first.groupNameAr ?? '').localeCompare(b.first.groupNameAr ?? '', 'ar') || a.first.patientName.localeCompare(b.first.patientName, 'ar'))
  }, [rows])

  if (patients.length === 0) return <Panel><p className="text-sm font-bold text-slate-500">لا يوجد مرضى مجدولون في هذا الأسبوع حسب الفلاتر المختارة.</p></Panel>
  return (
    <Panel className="overflow-x-auto">
      <table className="medical-table min-w-[900px]">
        <thead>
          <tr>
            <th>المريض</th>
            <th>المجموعة / الوردية</th>
            {showDoctor && <th>الطبيب</th>}
            {days.map((d) => <DayHeader key={d} date={d} today={today} />)}
            <th className="text-center">الجلسات</th>
          </tr>
        </thead>
        <tbody>
          {patients.map(({ first, byDate }) => (
            <tr key={first.patientId}>
              <td><b>{first.patientName}</b><small className="block text-slate-500">{first.medicalRecordNo || '-'}</small></td>
              <td>{first.groupNameAr || '-'}<small className="block text-slate-500">{first.shiftNameAr || '-'}{first.startTime ? ` ${first.startTime}` : ''}</small></td>
              {showDoctor && <td>{first.doctorName}</td>}
              {days.map((d) => {
                const r = byDate.get(d)
                return <td key={d} className={`text-center ${d === today ? 'bg-sky-50/60' : ''}`}>{r ? <StatusChip row={r} /> : <span className="text-slate-300">—</span>}</td>
              })}
              <td className="text-center font-black">{[...byDate.values()].filter((r) => r.statusCode !== 'CANCELLED').length}</td>
            </tr>
          ))}
        </tbody>
        <tfoot>
          <tr className="bg-slate-50 font-black">
            <td colSpan={showDoctor ? 3 : 2}>عدد المرضى في اليوم</td>
            {days.map((d) => <td key={d} className="text-center">{rows.filter((r) => r.scheduleDate === d && r.statusCode !== 'CANCELLED').length}</td>)}
            <td className="text-center">{rows.filter((r) => r.statusCode !== 'CANCELLED').length}</td>
          </tr>
        </tfoot>
      </table>
    </Panel>
  )
}

function MonthGrid({ rows, days, today, selected, onSelect }: { rows: ScheduleRow[]; days: string[]; today: string; selected: string | null; onSelect: (date: string) => void }) {
  const lead = (parse(days[0]).getDay() + 1) % 7 // empty cells before the 1st (weeks start on Saturday)
  return (
    <Panel>
      <div className="grid grid-cols-7 gap-2">
        {WEEK_DAYS.map((d) => <div key={d} className="text-center text-xs font-black text-slate-500">{d}</div>)}
        {Array.from({ length: lead }, (_, i) => <div key={`lead-${i}`} />)}
        {days.map((d) => {
          const dayRows = rows.filter((r) => r.scheduleDate === d && r.statusCode !== 'CANCELLED')
          const past = d < today
          const came = dayRows.filter((r) => attended(r.statusCode)).length
          const away = dayRows.filter((r) => absent(r.statusCode)).length
          return (
            <button key={d} type="button" onClick={() => onSelect(d)} disabled={dayRows.length === 0}
              className={`min-h-24 rounded-2xl border p-2 text-right transition ${selected === d ? 'border-sky-500 bg-sky-50 ring-2 ring-sky-200' : d === today ? 'border-sky-300 bg-sky-50/60' : 'border-slate-100 bg-white hover:border-sky-200 hover:bg-sky-50/40'} disabled:cursor-default disabled:opacity-60`}>
              <span className={`text-sm font-black ${d === today ? 'text-sky-700' : 'text-slate-700'}`}>{parse(d).getDate()}</span>
              {dayRows.length > 0 && (
                <span className="mt-1 block">
                  <span className="block text-lg font-black text-slate-900">{dayRows.length} <small className="text-xs font-bold text-slate-500">مريض</small></span>
                  {(past || d === today) && (came > 0 || away > 0) && (
                    <span className="mt-1 flex flex-wrap gap-1 text-[11px] font-black">
                      {came > 0 && <span className="rounded bg-emerald-50 px-1.5 text-emerald-700">حضر {came}</span>}
                      {away > 0 && <span className="rounded bg-rose-50 px-1.5 text-rose-700">غاب {away}</span>}
                    </span>
                  )}
                </span>
              )}
            </button>
          )
        })}
      </div>
      <p className="mt-3 text-xs font-bold text-slate-500">اضغط على اليوم لعرض أسماء المرضى المجدولين فيه.</p>
    </Panel>
  )
}

function DoctorsGrid({ rows, days, today, selected, onSelect }: { rows: ScheduleRow[]; days: string[]; today: string; selected: { date: string; doctor?: number | null } | null; onSelect: (value: { date: string; doctor: number | null }) => void }) {
  const doctors = useMemo(() => {
    const map = new Map<number | null, string>()
    for (const r of rows) map.set(r.doctorStaffId, r.doctorName)
    return [...map.entries()].sort((a, b) => (a[0] === null ? 1 : 0) - (b[0] === null ? 1 : 0) || a[1].localeCompare(b[1], 'ar'))
  }, [rows])
  const count = (doctor: number | null, date?: string) =>
    rows.filter((r) => r.doctorStaffId === doctor && (!date || r.scheduleDate === date) && r.statusCode !== 'CANCELLED').length

  if (doctors.length === 0) return <Panel><p className="text-sm font-bold text-slate-500">لا يوجد مرضى مجدولون في هذا الأسبوع حسب الفلاتر المختارة.</p></Panel>
  return (
    <Panel className="overflow-x-auto">
      <table className="medical-table min-w-[820px]">
        <thead>
          <tr>
            <th>الطبيب</th>
            <th className="text-center">مرضاه</th>
            {days.map((d) => <DayHeader key={d} date={d} today={today} />)}
            <th className="text-center">جلسات الأسبوع</th>
          </tr>
        </thead>
        <tbody>
          {doctors.map(([id, name]) => (
            <tr key={id ?? 'none'}>
              <td><b>{name}</b></td>
              <td className="text-center font-black">{new Set(rows.filter((r) => r.doctorStaffId === id).map((r) => r.patientId)).size}</td>
              {days.map((d) => {
                const n = count(id, d)
                const active = selected?.date === d && selected?.doctor === id
                return (
                  <td key={d} className={`text-center ${d === today ? 'bg-sky-50/60' : ''}`}>
                    {n > 0
                      ? <button type="button" onClick={() => onSelect({ date: d, doctor: id })} className={`min-w-10 rounded-xl px-3 py-1 text-sm font-black ring-1 ${active ? 'bg-sky-600 text-white ring-sky-600' : 'bg-sky-50 text-sky-800 ring-sky-200 hover:bg-sky-100'}`}>{n}</button>
                      : <span className="text-slate-300">—</span>}
                  </td>
                )
              })}
              <td className="text-center font-black">{count(id)}</td>
            </tr>
          ))}
        </tbody>
        <tfoot>
          <tr className="bg-slate-50 font-black">
            <td colSpan={2}>المجموع</td>
            {days.map((d) => <td key={d} className="text-center">{rows.filter((r) => r.scheduleDate === d && r.statusCode !== 'CANCELLED').length}</td>)}
            <td className="text-center">{rows.filter((r) => r.statusCode !== 'CANCELLED').length}</td>
          </tr>
        </tfoot>
      </table>
      <p className="mt-3 text-xs font-bold text-slate-500">اضغط على العدد لعرض أسماء مرضى الطبيب في ذلك اليوم.</p>
    </Panel>
  )
}

function DayList({ title, rows, showDoctor, onClose }: { title: string; rows: ScheduleRow[]; showDoctor: boolean; onClose: () => void }) {
  return (
    <Panel>
      <div className="mb-3 flex items-center justify-between gap-2">
        <h3 className="text-lg font-black">{title} <span className="text-sm font-bold text-slate-500">({rows.length} مريض)</span></h3>
        <button type="button" className="btn-secondary" onClick={onClose}>إغلاق</button>
      </div>
      <div className="overflow-x-auto">
        <table className="medical-table min-w-[700px]">
          <thead><tr><th>الوردية</th><th>المجموعة</th><th>المريض</th><th>رقم الملف</th>{showDoctor && <th>الطبيب</th>}<th>الحالة</th><th>الجلسة / الجهاز</th></tr></thead>
          <tbody>
            {rows.map((r) => (
              <tr key={`${r.patientId}-${r.scheduleDate}`}>
                <td>{r.shiftNameAr || '-'}{r.startTime ? ` ${r.startTime}` : ''}</td>
                <td>{r.groupNameAr || '-'}</td>
                <td><b>{r.patientName}</b></td>
                <td>{r.medicalRecordNo || '-'}</td>
                {showDoctor && <td>{r.doctorName}</td>}
                <td><StatusChip row={r} short={false} /></td>
                <td>{r.sessionNo || '-'}{r.machineCode ? ` / ${r.machineCode}` : ''}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </Panel>
  )
}
