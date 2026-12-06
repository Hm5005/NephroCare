import { AlertTriangle } from 'lucide-react'
import { useEffect, useState } from 'react'
import type { ReactNode } from 'react'
import { api } from '../lib/api'
import { formatCell } from '../lib/shared'
import type { ApiRow, AuthState, OverdueSessionRow, OverdueSessionsData, PatientContext } from '../types'
import { askConfirm } from '../lib/dialogs'
import { columnLabel, isTechnicalColumn, valueLabel } from '../lib/labels'

// الشارة الموحدة لمكافحة العدوى الطبية (Universal Infection Badge)
export function InfectionBadge({ typeId, typeName }: { typeId?: number | null; typeName?: string | null }) {
  const name = typeName || (typeId === 1 ? 'سلبي الفيروسات' : typeId === 2 ? 'HCV كبدي C' : typeId === 3 ? 'HBV كبدي B' : typeId === 4 ? 'HIV نقص مناعة' : 'غير محدد')
  if (typeId === 2 || (typeName && typeName.toUpperCase().includes('C'))) {
    return (
      <span className="inline-flex items-center gap-1.5 rounded-full bg-amber-100 border border-amber-300/80 px-2.5 py-0.5 text-xs font-black text-amber-900 shadow-sm">
        <span className="h-2 w-2 rounded-full bg-amber-500 animate-pulse" />
        {name}
      </span>
    )
  }
  if (typeId === 3 || (typeName && (typeName.toUpperCase().includes('B') || typeName.includes('عزل')))) {
    return (
      <span className="inline-flex items-center gap-1.5 rounded-full bg-rose-100 border border-rose-300 px-2.5 py-0.5 text-xs font-black text-rose-900 shadow-sm ring-1 ring-rose-200">
        <span className="h-2 w-2 rounded-full bg-rose-600 animate-ping" />
        {name} (عزل)
      </span>
    )
  }
  if (typeId === 4 || (typeName && typeName.toUpperCase().includes('HIV'))) {
    return (
      <span className="inline-flex items-center gap-1.5 rounded-full bg-purple-100 border border-purple-300 px-2.5 py-0.5 text-xs font-black text-purple-900 shadow-sm">
        <span className="h-2 w-2 rounded-full bg-purple-600" />
        {name}
      </span>
    )
  }
  return (
    <span className="inline-flex items-center gap-1.5 rounded-full bg-emerald-100 border border-emerald-300/80 px-2.5 py-0.5 text-xs font-black text-emerald-900 shadow-sm">
      <span className="h-2 w-2 rounded-full bg-emerald-500" />
      {name}
    </span>
  )
}

// Alerts staff to sessions left OPEN after their day, and lets a manager cancel the empty ones in bulk.
// Sessions that hold readings, medications, labs, stock issues or complications are never bulk-cancelled.
export function OverdueOpenSessionsPanel({ auth, onSessionEdit, onChanged }: { auth: AuthState; onSessionEdit?: (id: number) => void; onChanged?: () => void }) {
  const [data, setData] = useState<OverdueSessionsData | null>(null)
  const [expanded, setExpanded] = useState(false)
  const [reason, setReason] = useState('')
  const [busy, setBusy] = useState(false)
  const [message, setMessage] = useState('')
  const [error, setError] = useState('')

  const load = async () => {
    const result = await api<OverdueSessionsData>('/api/enterprise/sessions/overdue-open', {}, auth.token)
    setData(result)
  }

  useEffect(() => {
    // A failed load just keeps the panel hidden; it is an alert, not a blocking screen.
    // eslint-disable-next-line react-hooks/set-state-in-effect
    load().catch(() => undefined)
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [auth.token])

  if (!data || data.summary.total === 0) return null

  const cancelEmpty = async () => {
    if (reason.trim().length < 5) {
      setError('اكتب سبب الإلغاء (5 أحرف على الأقل)')
      return
    }
    if (!await askConfirm(`سيتم إلغاء ${data.summary.empty} جلسة متأخرة لا تحتوي على أي بيانات. الجلسات التي فيها بيانات لن تُمس. متابعة؟`)) return
    setBusy(true)
    setMessage('')
    setError('')
    try {
      const response = await fetch('/api/enterprise/sessions/overdue-open/cancel-empty', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${auth.token}` },
        body: JSON.stringify({ reason: reason.trim() }),
      })
      const json = await response.json().catch(() => ({ success: false, message: 'استجابة غير صالحة من الخادم' }))
      if (!response.ok || json.success === false) throw new Error(json.message || 'تعذر تنفيذ الإلغاء الجماعي')
      setMessage(json.message)
      setReason('')
      await load()
      onChanged?.()
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر تنفيذ الإلغاء الجماعي')
    } finally {
      setBusy(false)
    }
  }

  const contentOf = (row: OverdueSessionRow) => {
    const parts = [
      row.readingCount ? `قراءات ${row.readingCount}` : '',
      row.medicationCount ? `أدوية ${row.medicationCount}` : '',
      row.labOrderCount ? `تحاليل ${row.labOrderCount}` : '',
      row.issueCount ? `صرف ${row.issueCount}` : '',
      row.complicationCount ? `مضاعفات ${row.complicationCount}` : '',
    ].filter(Boolean)
    return parts.length ? parts.join('، ') : 'فارغة'
  }

  return (
    <section className="rounded-[1.35rem] border border-rose-200 bg-rose-50 p-5 text-right">
      <div className="flex flex-col gap-3 lg:flex-row lg:items-center lg:justify-between">
        <div className="flex items-start gap-3">
          <AlertTriangle className="mt-1 h-6 w-6 shrink-0 text-rose-600" />
          <div>
            <h3 className="text-lg font-black text-rose-800">جلسات مفتوحة من أيام سابقة: {data.summary.total}</h3>
            <p className="mt-1 text-sm font-bold text-rose-700">
              {data.summary.withData} جلسة فيها بيانات وتحتاج إنهاء واعتماد الطبيب، و{data.summary.empty} جلسة فارغة يمكن إلغاؤها.
              لا يمكن إغلاق الوردية وفيها جلسات مفتوحة.
            </p>
          </div>
        </div>
        <button type="button" className="btn-secondary" onClick={() => setExpanded((value) => !value)}>{expanded ? 'إخفاء القائمة' : 'عرض القائمة'}</button>
      </div>
      {message && <div className="mt-3 rounded-2xl bg-emerald-50 p-3 text-sm font-bold text-emerald-700">{message}</div>}
      {error && <div className="mt-3 rounded-2xl bg-red-100 p-3 text-sm font-bold text-red-700">{error}</div>}
      {expanded && (
        <div className="mt-4 grid gap-4">
          {data.canBulkCancel && data.summary.empty > 0 && (
            <div className="grid gap-2 rounded-2xl border border-rose-200 bg-white p-4 md:grid-cols-[1fr_auto] md:items-center">
              <input className="input" value={reason} onChange={(event) => setReason(event.target.value)} placeholder="سبب إلغاء الجلسات الفارغة (إلزامي) — مثال: فُتحت ولم تُنفذ" />
              <button type="button" className="btn-primary" disabled={busy} onClick={cancelEmpty}>
                {busy ? 'جارٍ الإلغاء...' : `إلغاء الجلسات الفارغة (${data.summary.empty})`}
              </button>
            </div>
          )}
          <div className="max-h-96 overflow-auto rounded-2xl border border-rose-100 bg-white">
            <table className="w-full text-sm">
              <thead className="sticky top-0 bg-rose-100 text-xs font-black text-rose-800">
                <tr><th className="p-2">التاريخ</th><th className="p-2">المريض</th><th className="p-2">الطبيب</th><th className="p-2">الوردية / المجموعة</th><th className="p-2">المحتوى</th><th className="p-2">إجراء</th></tr>
              </thead>
              <tbody className="divide-y divide-rose-50">
                {data.rows.map((row) => (
                  <tr key={row.dialysisSessionID} className={row.isEmpty ? '' : 'bg-amber-50'}>
                    <td className="p-2">{String(row.sessionDate).slice(0, 10)}<small className="block text-slate-500">منذ {row.daysOverdue} يوم</small></td>
                    <td className="p-2 font-bold">{row.patientName}<small className="block text-slate-500">{row.medicalRecordNo} — {row.sessionNo}</small></td>
                    <td className="p-2">{row.doctorName || '-'}</td>
                    <td className="p-2">{row.shiftNameAr || '-'}<small className="block text-slate-500">{row.groupNameAr || ''}</small></td>
                    <td className={`p-2 font-bold ${row.isEmpty ? 'text-slate-500' : 'text-amber-700'}`}>{row.statusCode === 'WAITING_DOCTOR_APPROVAL' ? 'بانتظار اعتماد الطبيب — ' : ''}{contentOf(row)}</td>
                    <td className="p-2">
                      {onSessionEdit && <button type="button" className="rounded-xl bg-sky-50 px-3 py-1 text-xs font-black text-sky-700" onClick={() => onSessionEdit(row.dialysisSessionID)}>فتح الجلسة</button>}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>
      )}
    </section>
  )
}

// Sticky strip with who the patient is, shown on every screen that works on one patient.
export function PatientContextBar({ auth, patientId, onTimeline }: { auth: AuthState; patientId?: number | '' | null; onTimeline?: (id: number) => void }) {
  const [patient, setPatient] = useState<PatientContext | null>(null)
  useEffect(() => {
    if (!patientId) return
    api<PatientContext>(`/api/patients/${patientId}/context`, {}, auth.token).then(setPatient).catch(() => setPatient(null))
  }, [auth.token, patientId])
  if (!patientId || !patient || patient.patientId !== patientId) return null
  const allergies = patient.drugAllergiesText?.trim()
  return (
    <div className="sticky top-2 z-20 flex flex-wrap items-center gap-x-5 gap-y-2 rounded-2xl border border-sky-200 bg-white/95 px-4 py-3 text-sm shadow-md backdrop-blur">
      <b className="text-base text-slate-950">{patient.fullNameAr}</b>
      <span className="font-bold text-slate-500">ملف {patient.medicalRecordNo}</span>
      {patient.age != null && <span className="font-bold text-slate-500">{patient.age} سنة</span>}
      {patient.bloodGroupName && <span className="font-bold text-slate-500">فصيلة {patient.bloodGroupName}</span>}
      <InfectionBadge typeId={patient.infectionTypeId ?? undefined} typeName={patient.infectionNameAr ?? undefined} />
      <span className="font-bold text-slate-600">{patient.treatmentGroupNameAr || 'بدون مجموعة'} — {patient.doctorName || 'بدون طبيب'}</span>
      {allergies && <span className="rounded-full bg-rose-100 px-3 py-1 text-xs font-black text-rose-800">حساسية: {allergies}</span>}
      {onTimeline && <button type="button" className="mr-auto rounded-xl bg-emerald-50 px-3 py-1 text-xs font-black text-emerald-700" onClick={() => onTimeline(patient.patientId)}>الخط الزمني</button>}
    </div>
  )
}

export function SectionRows({ title, rows }: { title: string; rows: ApiRow[] }) {
  const keys = rows[0] ? Object.keys(rows[0]).filter((key) => !isTechnicalColumn(key)).slice(0, 6) : []
  return (
    <div className="mb-6">
      <h3 className="mb-3 text-base font-black">{title}</h3>
      <div className="overflow-x-auto rounded-2xl border border-slate-200/80 bg-white shadow-sm">
        <table className="medical-table min-w-[680px]">
          <thead><tr>{keys.map((key) => <th key={key}>{columnLabel(key)}</th>)}</tr></thead>
          <tbody>
            {rows.map((row, index) => <tr key={index}>{keys.map((key) => <td key={key} className="max-w-[220px] truncate">{formatCell(valueLabel(row[key]))}</td>)}</tr>)}
            {!rows.length && <tr><td className="p-5 text-center text-slate-500" colSpan={Math.max(keys.length, 1)}>لا توجد بيانات</td></tr>}
          </tbody>
        </table>
      </div>
    </div>
  )
}

export function Panel({ children, className = '' }: { children: ReactNode; className?: string }) {
  return <section className={`medical-panel ${className}`}>{children}</section>
}

export function MiniMetric({ label, value, onClick }: { label: string; value: number; onClick?: () => void }) {
  const content = (
    <>
      <p className="text-xs font-bold text-slate-500">{label}</p>
      <p className="mt-3 text-3xl font-black">{value}</p>
    </>
  )
  if (onClick) {
    return <button type="button" onClick={onClick} className="rounded-2xl border border-slate-100 bg-white p-4 text-right shadow-sm transition hover:-translate-y-0.5 hover:border-sky-200 hover:bg-sky-50">{content}</button>
  }
  return (
    <div className="rounded-2xl border border-slate-100 bg-white p-4 shadow-sm">
      {content}
    </div>
  )
}

// ---------------------------------------------------------------------------
// One look for every screen: a header panel (title, description, actions), a tab bar, and one notice line.
// ---------------------------------------------------------------------------
export function PageHeader({ title, description, actions, children }: { title: string; description?: string; actions?: ReactNode; children?: ReactNode }) {
  return (
    <Panel>
      <div className="flex flex-col gap-4 xl:flex-row xl:items-center xl:justify-between">
        <div>
          <h2 className="text-xl font-black">{title}</h2>
          {description && <p className="mt-1 text-sm text-slate-500">{description}</p>}
        </div>
        {actions && <div className="flex flex-wrap items-center gap-2">{actions}</div>}
      </div>
      {children}
    </Panel>
  )
}

export function TabBar<T extends string>({ tabs, active, onChange, secondary = false }: { tabs: ReadonlyArray<readonly [T, string]>; active: T | undefined; onChange: (id: T) => void; secondary?: boolean }) {
  if (secondary) {
    return (
      <div className="mt-3 flex flex-wrap gap-2">
        {tabs.map(([id, label]) => <button key={id} type="button" onClick={() => onChange(id)} className={active === id ? 'btn-primary' : 'btn-secondary'}>{label}</button>)}
      </div>
    )
  }
  return (
    <div className="mt-4 flex flex-wrap gap-2 border-b border-slate-100 pb-3">
      {tabs.map(([id, label]) => (
        <button key={id} type="button" onClick={() => onChange(id)} className={`rounded-2xl px-4 py-2 text-sm font-black ${active === id ? 'bg-sky-600 text-white' : 'bg-slate-100 text-slate-700 hover:bg-slate-200'}`}>{label}</button>
      ))}
    </div>
  )
}

export function Notice({ message, error }: { message?: string; error?: string }) {
  if (!message && !error) return null
  return <div className={`mt-4 whitespace-pre-line rounded-2xl p-3 text-sm font-bold ${error ? 'bg-red-50 text-red-700' : 'bg-emerald-50 text-emerald-700'}`}>{error || message}</div>
}
