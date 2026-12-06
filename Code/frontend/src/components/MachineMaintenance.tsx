import { useCallback, useEffect, useState } from 'react'
import type { FormEvent, ReactNode } from 'react'
import { Notice, Panel } from './shared'
import { api } from '../lib/api'
import { downloadExcel, printTable } from '../lib/exportTable'
import type { ExportColumn } from '../lib/exportTable'
import { todayInput } from '../lib/shared'
import type { ApiRow, AuthState } from '../types'

// Dialysis machine maintenance program: what is due on each machine (by days, sessions or operating hours),
// recording maintenance, the maintenance log, the periodic plans, and per-machine session statistics.

export type MachineOption = { id: number; code: string; name: string }

const num = (v: unknown) => Number(v ?? 0)
const day = (v: unknown) => (v ? String(v).slice(0, 10) : '-')
const intervalUnit: Record<string, string> = { DAYS: 'يوم', SESSIONS: 'جلسة', HOURS: 'ساعة تشغيل' }
const intervalText = (r: ApiRow) => `كل ${num(r.intervalValue)} ${intervalUnit[String(r.intervalType)] ?? ''}`
const dueLabel: Record<string, string> = { OVERDUE: 'متأخرة', DUE_SOON: 'قريبة', OK: 'في موعدها' }
const dueClass: Record<string, string> = { OVERDUE: 'bg-rose-100 text-rose-800', DUE_SOON: 'bg-amber-100 text-amber-800', OK: 'bg-emerald-100 text-emerald-800' }
const resultLabel: Record<string, string> = { OK: 'سليم', NEEDS_FOLLOW_UP: 'يحتاج متابعة', OUT_OF_SERVICE: 'أوقف عن الخدمة' }
const resultClass: Record<string, string> = { OK: 'bg-emerald-100 text-emerald-800', NEEDS_FOLLOW_UP: 'bg-amber-100 text-amber-800', OUT_OF_SERVICE: 'bg-rose-100 text-rose-800' }
const machineLabel = (r: ApiRow) => `${String(r.machineCode ?? '')}${r.machineName ? ` - ${String(r.machineName)}` : ''}`

function Badge({ text, className }: { text: string; className?: string }) {
  return <span className={`whitespace-nowrap rounded-full px-2 py-0.5 text-xs font-black ${className ?? 'bg-slate-100'}`}>{text}</span>
}

function remainingText(r: ApiRow) {
  const left = num(r.remaining)
  const unit = String(r.remainingUnit ?? '')
  if (left < 0) return `متأخرة ${Math.abs(left)} ${unit}`
  if (left === 0) return 'مستحقة الآن'
  return `باقي ${left} ${unit}`
}

function Table({ head, children, empty }: { head: string[]; children: ReactNode; empty: boolean }) {
  return (
    <div className="overflow-x-auto rounded-2xl border border-slate-200">
      <table className="w-full text-sm">
        <thead className="bg-slate-50 text-slate-600"><tr>{head.map((h) => <th key={h} className="whitespace-nowrap p-3 text-right font-black">{h}</th>)}</tr></thead>
        <tbody>{empty ? <tr><td colSpan={head.length} className="p-6 text-center text-slate-400">لا توجد بيانات</td></tr> : children}</tbody>
      </table>
    </div>
  )
}

// ---------- Recording a maintenance ----------

type RecordDraft = { machineId: number | ''; maintenancePlanId: number | ''; maintenanceDate: string; maintenanceType: string; description: string; performedBy: string; costAmount: string; resultCode: string; nextMaintenanceDate: string }

export function RecordMaintenanceDialog({ auth, machines, plans, initial, onClose, onSaved }: {
  auth: AuthState; machines: MachineOption[]; plans: ApiRow[]; initial: Partial<RecordDraft>; onClose: () => void; onSaved: (message: string) => void
}) {
  const [draft, setDraft] = useState<RecordDraft>({
    machineId: '', maintenancePlanId: '', maintenanceDate: todayInput(), maintenanceType: '', description: '', performedBy: '',
    costAmount: '', resultCode: 'OK', nextMaintenanceDate: '', ...initial,
  })
  const [error, setError] = useState('')
  const [saving, setSaving] = useState(false)
  const applicable = plans.filter((p) => p.isActive && (p.machineID == null || num(p.machineID) === draft.machineId))

  const save = async (event: FormEvent) => {
    event.preventDefault()
    if (!draft.machineId) { setError('اختر الجهاز'); return }
    setSaving(true)
    setError('')
    try {
      await api('/api/machines/maintenance', {
        method: 'POST',
        body: JSON.stringify({
          machineId: draft.machineId,
          maintenancePlanId: draft.maintenancePlanId || null,
          // Today: let the server stamp the current time; an earlier day: that day.
          maintenanceDate: draft.maintenanceDate && draft.maintenanceDate !== todayInput() ? draft.maintenanceDate : null,
          maintenanceType: draft.maintenanceType || null,
          description: draft.description || null,
          performedBy: draft.performedBy || null,
          costAmount: draft.costAmount === '' ? null : Number(draft.costAmount),
          resultCode: draft.resultCode,
          nextMaintenanceDate: draft.nextMaintenanceDate || null,
        }),
      }, auth.token)
      onSaved(draft.resultCode === 'OUT_OF_SERVICE' ? 'تم تسجيل الصيانة وإيقاف الجهاز عن الخدمة' : 'تم تسجيل الصيانة')
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر تسجيل الصيانة')
    } finally {
      setSaving(false)
    }
  }

  const set = (patch: Partial<RecordDraft>) => setDraft({ ...draft, ...patch })
  return (
    <div className="fixed inset-0 z-[90] grid place-items-center bg-slate-900/40 p-4" onClick={onClose}>
      <form className="max-h-[90vh] w-full max-w-2xl overflow-y-auto rounded-3xl bg-white p-6 shadow-2xl" onClick={(e) => e.stopPropagation()} onSubmit={save} dir="rtl">
        <h3 className="text-lg font-black">تسجيل صيانة جهاز</h3>
        <div className="mt-4 grid gap-3 md:grid-cols-2">
          <label className="field">الجهاز
            <select className="input" value={draft.machineId} onChange={(e) => set({ machineId: Number(e.target.value) || '', maintenancePlanId: '' })}>
              <option value="">اختر الجهاز</option>
              {machines.map((m) => <option key={m.id} value={m.id}>{m.code}{m.name ? ` - ${m.name}` : ''}</option>)}
            </select>
          </label>
          <label className="field">مهمة البرنامج الدوري
            <select className="input" value={draft.maintenancePlanId} onChange={(e) => set({ maintenancePlanId: Number(e.target.value) || '' })}>
              <option value="">صيانة غير دورية (عطل / إصلاح)</option>
              {applicable.map((p) => <option key={num(p.maintenancePlanID)} value={num(p.maintenancePlanID)}>{String(p.taskNameAr)} ({intervalText(p)})</option>)}
            </select>
          </label>
          {!draft.maintenancePlanId && (
            <label className="field md:col-span-2">نوع الصيانة
              <input className="input" value={draft.maintenanceType} onChange={(e) => set({ maintenanceType: e.target.value })} placeholder="مثل: إصلاح عطل في المضخة، تغيير حساس" />
            </label>
          )}
          <label className="field">تاريخ الصيانة<input className="input" type="date" max={todayInput()} value={draft.maintenanceDate} onChange={(e) => set({ maintenanceDate: e.target.value })} /></label>
          <label className="field">نتيجة الصيانة
            <select className="input" value={draft.resultCode} onChange={(e) => set({ resultCode: e.target.value })}>
              <option value="OK">سليم - جاهز للعمل</option>
              <option value="NEEDS_FOLLOW_UP">يعمل ويحتاج متابعة</option>
              <option value="OUT_OF_SERVICE">يوقف عن الخدمة</option>
            </select>
          </label>
          <label className="field">نفذها (الفني / الشركة)<input className="input" value={draft.performedBy} onChange={(e) => set({ performedBy: e.target.value })} /></label>
          <label className="field">التكلفة<input className="input" type="number" min="0" step="0.001" value={draft.costAmount} onChange={(e) => set({ costAmount: e.target.value })} /></label>
          <label className="field md:col-span-2">موعد الصيانة القادمة (اختياري)
            <input className="input" type="date" value={draft.nextMaintenanceDate} onChange={(e) => set({ nextMaintenanceDate: e.target.value })} />
            <span className="text-xs font-normal text-slate-500">إذا تُرك فارغا ومهمة البرنامج بالأيام يُحسب تلقائيا.</span>
          </label>
          <label className="field md:col-span-2">{draft.resultCode === 'OUT_OF_SERVICE' ? 'سبب الإيقاف وما تم (مطلوب)' : 'ما تم عمله / ملاحظات'}
            <textarea className="input min-h-20" value={draft.description} onChange={(e) => set({ description: e.target.value })} />
          </label>
        </div>
        {draft.resultCode === 'OUT_OF_SERVICE' && <p className="mt-3 rounded-2xl bg-rose-50 p-3 text-sm font-bold text-rose-700">سيتحول الجهاز إلى «خارج الخدمة» ولن يظهر للحجز في الجلسات حتى تعاد حالته.</p>}
        <Notice error={error} />
        <div className="mt-5 flex justify-end gap-2">
          <button type="button" className="btn-secondary" onClick={onClose}>إلغاء</button>
          <button className="btn-primary" disabled={saving}>{saving ? 'جار الحفظ...' : 'حفظ الصيانة'}</button>
        </div>
      </form>
    </div>
  )
}

// ---------- Due schedule ----------

export function MaintenanceSchedulePanel({ auth, machines, plans, onChanged }: { auth: AuthState; machines: MachineOption[]; plans: ApiRow[]; onChanged: () => void }) {
  const canManage = auth.permissions.includes('MACHINE.MAINTENANCE')
  const [filter, setFilter] = useState({ machineId: '' as number | '', status: '' })
  const [rows, setRows] = useState<ApiRow[]>([])
  const [summary, setSummary] = useState<ApiRow>({})
  const [recording, setRecording] = useState<Partial<RecordDraft> | null>(null)
  const [message, setMessage] = useState('')
  const [error, setError] = useState('')

  const load = useCallback(async () => {
    const q = new URLSearchParams()
    if (filter.machineId) q.set('machineId', String(filter.machineId))
    if (filter.status) q.set('status', filter.status)
    const data = await api<{ items: ApiRow[]; summary: ApiRow }>(`/api/machines/maintenance/schedule?${q}`, {}, auth.token)
    setRows(data.items)
    setSummary(data.summary)
    setError('')
  }, [auth.token, filter])

  useEffect(() => {
    const timer = setTimeout(() => load().catch((err) => setError(err.message)), 0)
    return () => clearTimeout(timer)
  }, [load])

  const columns: ExportColumn[] = [
    { key: 'machine', label: 'الجهاز', format: machineLabel },
    { key: 'taskNameAr', label: 'مهمة الصيانة' },
    { key: 'interval', label: 'الدورية', format: intervalText },
    { key: 'lastDoneAt', label: 'آخر تنفيذ', format: (r) => day(r.lastDoneAt) },
    { key: 'dueDate', label: 'الاستحقاق', format: (r) => r.dueDate ? day(r.dueDate) : `${num(r.usedSinceLast)} ${String(r.remainingUnit ?? '')} منذ آخر تنفيذ` },
    { key: 'remaining', label: 'المتبقي', format: remainingText },
    { key: 'dueStatus', label: 'الحالة', format: (r) => dueLabel[String(r.dueStatus)] ?? '' },
  ]

  return (
    <Panel>
      <div className="mb-4 flex flex-wrap items-center gap-2">
        <h3 className="text-lg font-black">جدول الصيانة الدورية</h3>
        <div className="mr-auto flex flex-wrap gap-2">
          {canManage && <button className="btn-primary" onClick={() => setRecording({ machineId: filter.machineId })}>تسجيل صيانة / إصلاح</button>}
          <button className="btn-secondary" onClick={() => { try { printTable('جدول الصيانة الدورية لأجهزة الغسيل', columns, rows) } catch (err) { setError((err as Error).message) } }}>طباعة</button>
          <button className="btn-secondary" onClick={() => downloadExcel('جدول-صيانة-الاجهزة', columns, rows)}>Excel</button>
        </div>
      </div>
      <div className="mb-4 flex flex-wrap items-center gap-2">
        <select className="input w-60" value={filter.machineId} onChange={(e) => setFilter({ ...filter, machineId: Number(e.target.value) || '' })}>
          <option value="">كل الأجهزة</option>
          {machines.map((m) => <option key={m.id} value={m.id}>{m.code}{m.name ? ` - ${m.name}` : ''}</option>)}
        </select>
        <select className="input w-52" value={filter.status} onChange={(e) => setFilter({ ...filter, status: e.target.value })}>
          <option value="">كل المهام</option>
          <option value="ATTENTION">المتأخرة والقريبة فقط</option>
          <option value="OVERDUE">المتأخرة</option>
          <option value="DUE_SOON">القريبة</option>
          <option value="OK">في موعدها</option>
        </select>
        <span className="rounded-full bg-rose-50 px-3 py-1 text-sm font-black text-rose-700">متأخرة: {num(summary.overdue)}</span>
        <span className="rounded-full bg-amber-50 px-3 py-1 text-sm font-black text-amber-700">قريبة: {num(summary.dueSoon)}</span>
        <span className="rounded-full bg-emerald-50 px-3 py-1 text-sm font-black text-emerald-700">في موعدها: {num(summary.ok)}</span>
      </div>
      <Table head={['الجهاز', 'مهمة الصيانة', 'الدورية', 'آخر تنفيذ', 'الاستحقاق', 'المتبقي', 'الحالة', ...(canManage ? [''] : [])]} empty={rows.length === 0}>
        {rows.map((r) => (
          <tr key={`${num(r.machineID)}-${num(r.maintenancePlanID)}`} className={`border-t border-slate-100 ${r.dueStatus === 'OVERDUE' ? 'bg-rose-50/60' : r.dueStatus === 'DUE_SOON' ? 'bg-amber-50/60' : ''}`}>
            <td className="p-3 font-bold whitespace-nowrap">{machineLabel(r)}<div className="text-xs font-normal text-slate-500">{String(r.statusNameAr ?? '')}</div></td>
            <td className="min-w-56 p-3">{String(r.taskNameAr ?? '')}{r.instructions ? <div className="text-xs text-slate-500">{String(r.instructions)}</div> : null}</td>
            <td className="p-3 whitespace-nowrap">{intervalText(r)}</td>
            <td className="p-3 whitespace-nowrap">{r.lastDoneAt ? day(r.lastDoneAt) : <span className="text-slate-400">لم تسجل بعد</span>}</td>
            <td className="p-3 whitespace-nowrap">{r.dueDate ? day(r.dueDate) : `${num(r.usedSinceLast)} ${String(r.remainingUnit ?? '')} منذ آخر تنفيذ`}</td>
            <td className="p-3 whitespace-nowrap font-bold">{remainingText(r)}</td>
            <td className="p-3"><Badge text={dueLabel[String(r.dueStatus)] ?? ''} className={dueClass[String(r.dueStatus)]} /></td>
            {canManage && <td className="p-3"><button className="btn-secondary whitespace-nowrap" onClick={() => setRecording({ machineId: num(r.machineID), maintenancePlanId: num(r.maintenancePlanID) })}>تم التنفيذ</button></td>}
          </tr>
        ))}
      </Table>
      <Notice message={message} error={error} />
      {recording && (
        <RecordMaintenanceDialog auth={auth} machines={machines} plans={plans} initial={recording} onClose={() => setRecording(null)}
          onSaved={(msg) => { setRecording(null); setMessage(msg); load().catch((err) => setError(err.message)); onChanged() }} />
      )}
    </Panel>
  )
}

// ---------- Maintenance log ----------

export function MaintenanceHistoryPanel({ auth, machines }: { auth: AuthState; machines: MachineOption[] }) {
  const [filter, setFilter] = useState({ machineId: '' as number | '', from: '', to: '', search: '' })
  const [rows, setRows] = useState<ApiRow[]>([])
  const [summary, setSummary] = useState<ApiRow>({})
  const [error, setError] = useState('')

  const load = useCallback(async () => {
    const q = new URLSearchParams()
    if (filter.machineId) q.set('machineId', String(filter.machineId))
    if (filter.from) q.set('from', filter.from)
    if (filter.to) q.set('to', filter.to)
    if (filter.search.trim()) q.set('search', filter.search.trim())
    const data = await api<{ items: ApiRow[]; summary: ApiRow }>(`/api/machines/maintenance/history?${q}`, {}, auth.token)
    setRows(data.items)
    setSummary(data.summary)
    setError('')
  }, [auth.token, filter])

  useEffect(() => {
    const timer = setTimeout(() => load().catch((err) => setError(err.message)), 0)
    return () => clearTimeout(timer)
    // The search text waits for the button / Enter.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [filter.machineId, filter.from, filter.to])

  const columns: ExportColumn[] = [
    { key: 'maintenanceDate', label: 'التاريخ', format: (r) => day(r.maintenanceDate) },
    { key: 'machine', label: 'الجهاز', format: machineLabel },
    { key: 'maintenanceType', label: 'الصيانة' },
    { key: 'description', label: 'ما تم' },
    { key: 'performedBy', label: 'نفذها' },
    { key: 'resultCode', label: 'النتيجة', format: (r) => resultLabel[String(r.resultCode)] ?? '' },
    { key: 'costAmount', label: 'التكلفة', format: (r) => r.costAmount == null ? '' : num(r.costAmount).toFixed(3) },
    { key: 'nextMaintenanceDate', label: 'القادمة', format: (r) => day(r.nextMaintenanceDate) },
    { key: 'recordedBy', label: 'سجلها' },
  ]
  const subtitle = [filter.from && `من ${filter.from}`, filter.to && `إلى ${filter.to}`].filter(Boolean).join(' ')

  return (
    <Panel>
      <div className="mb-4 flex flex-wrap items-center gap-2">
        <h3 className="text-lg font-black">سجل صيانة الأجهزة</h3>
        <div className="mr-auto flex gap-2">
          <button className="btn-secondary" onClick={() => { try { printTable('سجل صيانة أجهزة الغسيل', columns, rows, subtitle) } catch (err) { setError((err as Error).message) } }}>طباعة</button>
          <button className="btn-secondary" onClick={() => downloadExcel('سجل-صيانة-الاجهزة', columns, rows)}>Excel</button>
        </div>
      </div>
      <div className="mb-4 flex flex-wrap items-center gap-2">
        <select className="input w-60" value={filter.machineId} onChange={(e) => setFilter({ ...filter, machineId: Number(e.target.value) || '' })}>
          <option value="">كل الأجهزة</option>
          {machines.map((m) => <option key={m.id} value={m.id}>{m.code}{m.name ? ` - ${m.name}` : ''}</option>)}
        </select>
        <label className="flex items-center gap-2 text-sm font-bold">من<input className="input w-44" type="date" value={filter.from} onChange={(e) => setFilter({ ...filter, from: e.target.value })} /></label>
        <label className="flex items-center gap-2 text-sm font-bold">إلى<input className="input w-44" type="date" value={filter.to} onChange={(e) => setFilter({ ...filter, to: e.target.value })} /></label>
        <input className="input w-56" value={filter.search} onChange={(e) => setFilter({ ...filter, search: e.target.value })} onKeyDown={(e) => { if (e.key === 'Enter') load().catch((err) => setError(err.message)) }} placeholder="بحث في النوع أو الوصف أو المنفذ" />
        <button className="btn-secondary" onClick={() => load().catch((err) => setError(err.message))}>بحث</button>
        <span className="rounded-full bg-slate-100 px-3 py-1 text-sm font-black">العدد: {num(summary.count)} — التكلفة: {num(summary.totalCost).toFixed(3)}</span>
      </div>
      <Table head={columns.map((c) => c.label)} empty={rows.length === 0}>
        {rows.map((r) => (
          <tr key={num(r.machineMaintenanceID)} className="border-t border-slate-100">
            <td className="p-3 whitespace-nowrap">{day(r.maintenanceDate)}</td>
            <td className="p-3 font-bold">{machineLabel(r)}</td>
            <td className="p-3">{String(r.maintenanceType ?? '')}{r.planName ? <div className="text-xs text-slate-500">ضمن البرنامج الدوري</div> : null}</td>
            <td className="p-3">{String(r.description ?? '')}</td>
            <td className="p-3">{String(r.performedBy ?? '')}</td>
            <td className="p-3"><Badge text={resultLabel[String(r.resultCode)] ?? ''} className={resultClass[String(r.resultCode)]} /></td>
            <td className="p-3">{r.costAmount == null ? '' : num(r.costAmount).toFixed(3)}</td>
            <td className="p-3 whitespace-nowrap">{day(r.nextMaintenanceDate)}</td>
            <td className="p-3">{String(r.recordedBy ?? '')}</td>
          </tr>
        ))}
      </Table>
      <Notice error={error} />
    </Panel>
  )
}

// ---------- Periodic plans ----------

type PlanDraft = { machineId: number | ''; taskNameAr: string; intervalType: string; intervalValue: string; warnBefore: string; instructions: string; isActive: boolean }
const emptyPlan: PlanDraft = { machineId: '', taskNameAr: '', intervalType: 'DAYS', intervalValue: '30', warnBefore: '5', instructions: '', isActive: true }

export function MaintenancePlansPanel({ auth, machines, plans, onChanged }: { auth: AuthState; machines: MachineOption[]; plans: ApiRow[]; onChanged: () => Promise<void> }) {
  const canManage = auth.permissions.includes('MACHINE.MAINTENANCE')
  const [draft, setDraft] = useState<PlanDraft>(emptyPlan)
  const [editingId, setEditingId] = useState<number | null>(null)
  const [message, setMessage] = useState('')
  const [error, setError] = useState('')

  const save = async (event: FormEvent) => {
    event.preventDefault()
    setMessage('')
    setError('')
    try {
      await api(editingId ? `/api/machines/maintenance/plans/${editingId}` : '/api/machines/maintenance/plans', {
        method: editingId ? 'PUT' : 'POST',
        body: JSON.stringify({
          machineId: draft.machineId || null, taskNameAr: draft.taskNameAr, intervalType: draft.intervalType,
          intervalValue: Number(draft.intervalValue), warnBefore: draft.warnBefore === '' ? null : Number(draft.warnBefore),
          instructions: draft.instructions || null, isActive: draft.isActive,
        }),
      }, auth.token)
      setMessage(editingId ? 'تم تحديث مهمة الصيانة' : 'تمت إضافة مهمة الصيانة')
      setDraft(emptyPlan)
      setEditingId(null)
      await onChanged()
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر حفظ المهمة')
    }
  }

  const edit = (p: ApiRow) => {
    setEditingId(num(p.maintenancePlanID))
    setDraft({
      machineId: p.machineID == null ? '' : num(p.machineID), taskNameAr: String(p.taskNameAr ?? ''), intervalType: String(p.intervalType ?? 'DAYS'),
      intervalValue: String(p.intervalValue ?? ''), warnBefore: p.warnBefore == null ? '' : String(p.warnBefore), instructions: String(p.instructions ?? ''), isActive: Boolean(p.isActive),
    })
  }

  return (
    <div className="grid gap-6 grid-cols-[minmax(0,1fr)] xl:grid-cols-[minmax(0,1fr)_380px]">
      <Panel>
        <h3 className="mb-4 text-lg font-black">برنامج الصيانة الدورية</h3>
        <Table head={['المهمة', 'الأجهزة', 'الدورية', 'التنبيه قبل', 'نُفذت', 'الحالة', ...(canManage ? [''] : [])]} empty={plans.length === 0}>
          {plans.map((p) => (
            <tr key={num(p.maintenancePlanID)} className={`border-t border-slate-100 ${p.isActive ? '' : 'text-slate-400'}`}>
              <td className="p-3 font-bold">{String(p.taskNameAr ?? '')}{p.instructions ? <div className="text-xs font-normal text-slate-500">{String(p.instructions)}</div> : null}</td>
              <td className="p-3">{p.machineID == null ? 'كل الأجهزة' : machineLabel(p)}</td>
              <td className="p-3 whitespace-nowrap">{intervalText(p)}</td>
              <td className="p-3 whitespace-nowrap">{p.warnBefore == null ? '-' : `${num(p.warnBefore)} ${intervalUnit[String(p.intervalType)] ?? ''}`}</td>
              <td className="p-3">{num(p.timesDone)} مرة</td>
              <td className="p-3">{p.isActive ? <Badge text="مفعلة" className="bg-emerald-100 text-emerald-800" /> : <Badge text="موقوفة" />}</td>
              {canManage && <td className="p-3"><button className="btn-secondary" onClick={() => edit(p)}>تعديل</button></td>}
            </tr>
          ))}
        </Table>
      </Panel>
      {canManage && (
        <Panel>
          <h3 className="mb-4 text-lg font-black">{editingId ? 'تعديل مهمة' : 'إضافة مهمة دورية'}</h3>
          <form className="grid gap-3" onSubmit={save}>
            <label className="field">اسم المهمة<input className="input" value={draft.taskNameAr} onChange={(e) => setDraft({ ...draft, taskNameAr: e.target.value })} placeholder="مثل: تعقيم حراري، تغيير فلتر الماء" /></label>
            <label className="field">تنطبق على
              <select className="input" value={draft.machineId} onChange={(e) => setDraft({ ...draft, machineId: Number(e.target.value) || '' })}>
                <option value="">كل الأجهزة</option>
                {machines.map((m) => <option key={m.id} value={m.id}>{m.code}{m.name ? ` - ${m.name}` : ''}</option>)}
              </select>
            </label>
            <div className="grid grid-cols-2 gap-3">
              <label className="field">كل<input className="input" type="number" min="1" value={draft.intervalValue} onChange={(e) => setDraft({ ...draft, intervalValue: e.target.value })} /></label>
              <label className="field">الوحدة
                <select className="input" value={draft.intervalType} onChange={(e) => setDraft({ ...draft, intervalType: e.target.value })}>
                  <option value="DAYS">يوم</option>
                  <option value="SESSIONS">جلسة غسيل</option>
                  <option value="HOURS">ساعة تشغيل</option>
                </select>
              </label>
            </div>
            <label className="field">التنبيه قبل الموعد بـ ({intervalUnit[draft.intervalType]})<input className="input" type="number" min="0" value={draft.warnBefore} onChange={(e) => setDraft({ ...draft, warnBefore: e.target.value })} /></label>
            <label className="field">التعليمات<textarea className="input min-h-20" value={draft.instructions} onChange={(e) => setDraft({ ...draft, instructions: e.target.value })} /></label>
            <label className="flex items-center gap-2 text-sm font-bold"><input type="checkbox" checked={draft.isActive} onChange={(e) => setDraft({ ...draft, isActive: e.target.checked })} />مهمة مفعلة</label>
            <div className="flex gap-2">
              <button className="btn-primary">{editingId ? 'تحديث المهمة' : 'إضافة المهمة'}</button>
              {editingId && <button type="button" className="btn-secondary" onClick={() => { setEditingId(null); setDraft(emptyPlan) }}>إلغاء التعديل</button>}
            </div>
            <Notice message={message} error={error} />
          </form>
        </Panel>
      )}
    </div>
  )
}

// ---------- Statistics ----------

const monthNames = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر']

export function MachineStatisticsPanel({ auth, machines }: { auth: AuthState; machines: MachineOption[] }) {
  const [filter, setFilter] = useState(() => ({ from: `${new Date().getFullYear()}-01-01`, to: todayInput(), machineId: '' as number | '' }))
  const [data, setData] = useState<{ machines: ApiRow[]; monthly: ApiRow[]; summary: ApiRow } | null>(null)
  const [error, setError] = useState('')

  const load = useCallback(async () => {
    const q = new URLSearchParams({ from: filter.from, to: filter.to })
    if (filter.machineId) q.set('machineId', String(filter.machineId))
    setData(await api<{ machines: ApiRow[]; monthly: ApiRow[]; summary: ApiRow }>(`/api/machines/statistics?${q}`, {}, auth.token))
    setError('')
  }, [auth.token, filter])

  useEffect(() => {
    const timer = setTimeout(() => load().catch((err) => setError(err.message)), 0)
    return () => clearTimeout(timer)
  }, [load])

  const rows = data?.machines ?? []
  const max = Math.max(1, ...rows.map((r) => num(r.sessionsCount)))
  const columns: ExportColumn[] = [
    { key: 'machine', label: 'الجهاز', format: machineLabel },
    { key: 'statusNameAr', label: 'الحالة الحالية' },
    { key: 'sessionsCount', label: 'جلسات الغسيل' },
    { key: 'patientsCount', label: 'عدد المرضى' },
    { key: 'emergencyStops', label: 'إيقاف طارئ' },
    { key: 'operatingHours', label: 'ساعات التشغيل' },
    { key: 'maintenanceCount', label: 'مرات الصيانة' },
    { key: 'maintenanceCost', label: 'تكلفة الصيانة', format: (r) => num(r.maintenanceCost).toFixed(3) },
    { key: 'lastSession', label: 'آخر جلسة', format: (r) => day(r.lastSession) },
  ]
  const monthlyColumns: ExportColumn[] = [
    { key: 'month', label: 'الشهر', format: (r) => `${monthNames[num(r.month) - 1]} ${num(r.year)}` },
    { key: 'machineCode', label: 'الجهاز' },
    { key: 'sessionsCount', label: 'جلسات الغسيل' },
  ]
  const subtitle = `من ${filter.from} إلى ${filter.to}`

  return (
    <div className="grid grid-cols-[minmax(0,1fr)] gap-6">
      <Panel>
        <div className="mb-4 flex flex-wrap items-center gap-2">
          <h3 className="text-lg font-black">إحصائيات أجهزة الغسيل</h3>
          <div className="mr-auto flex gap-2">
            <button className="btn-secondary" onClick={() => { try { printTable('إحصائيات أجهزة الغسيل - عدد الجلسات لكل جهاز', columns, rows, subtitle) } catch (err) { setError((err as Error).message) } }}>طباعة</button>
            <button className="btn-secondary" onClick={() => downloadExcel('احصائيات-اجهزة-الغسيل', columns, rows)}>Excel</button>
          </div>
        </div>
        <div className="mb-4 flex flex-wrap items-center gap-2">
          <select className="input w-60" value={filter.machineId} onChange={(e) => setFilter({ ...filter, machineId: Number(e.target.value) || '' })}>
            <option value="">كل الأجهزة</option>
            {machines.map((m) => <option key={m.id} value={m.id}>{m.code}{m.name ? ` - ${m.name}` : ''}</option>)}
          </select>
          <label className="flex items-center gap-2 text-sm font-bold">من<input className="input w-44" type="date" value={filter.from} onChange={(e) => setFilter({ ...filter, from: e.target.value })} /></label>
          <label className="flex items-center gap-2 text-sm font-bold">إلى<input className="input w-44" type="date" value={filter.to} onChange={(e) => setFilter({ ...filter, to: e.target.value })} /></label>
        </div>
        <div className="mb-4 grid gap-3 sm:grid-cols-4">
          {[['إجمالي جلسات الغسيل', num(data?.summary.sessions)], ['عدد الأجهزة', num(data?.summary.machines)], ['ساعات التشغيل', num(data?.summary.operatingHours)], ['عمليات الصيانة', num(data?.summary.maintenance)]].map(([label, value]) => (
            <div key={String(label)} className="rounded-2xl border border-slate-200 p-4"><p className="text-sm text-slate-500">{label}</p><p className="mt-1 text-2xl font-black">{value}</p></div>
          ))}
        </div>
        <Table head={['الجهاز', 'جلسات الغسيل', 'المرضى', 'إيقاف طارئ', 'ساعات التشغيل', 'الصيانة', 'آخر جلسة']} empty={rows.length === 0}>
          {rows.map((r) => (
            <tr key={num(r.machineID)} className="border-t border-slate-100">
              <td className="p-3 font-bold">{machineLabel(r)}<div className="text-xs font-normal text-slate-500">{String(r.statusNameAr ?? '')}</div></td>
              <td className="p-3">
                <div className="flex items-center gap-2">
                  <b className="w-10">{num(r.sessionsCount)}</b>
                  <div className="h-2 w-40 rounded-full bg-slate-100"><div className="h-2 rounded-full bg-sky-600" style={{ width: `${(num(r.sessionsCount) / max) * 100}%` }} /></div>
                </div>
              </td>
              <td className="p-3">{num(r.patientsCount)}</td>
              <td className="p-3">{num(r.emergencyStops)}</td>
              <td className="p-3">{num(r.operatingHours)}</td>
              <td className="p-3">{num(r.maintenanceCount)}{num(r.maintenanceCost) > 0 ? ` (${num(r.maintenanceCost).toFixed(3)})` : ''}</td>
              <td className="p-3 whitespace-nowrap">{day(r.lastSession)}</td>
            </tr>
          ))}
        </Table>
        <Notice error={error} />
      </Panel>
      <Panel>
        <div className="mb-4 flex flex-wrap items-center gap-2">
          <h3 className="text-lg font-black">الجلسات شهريا لكل جهاز</h3>
          <div className="mr-auto flex gap-2">
            <button className="btn-secondary" onClick={() => { try { printTable('جلسات الغسيل شهريا لكل جهاز', monthlyColumns, data?.monthly ?? [], subtitle) } catch (err) { setError((err as Error).message) } }}>طباعة</button>
            <button className="btn-secondary" onClick={() => downloadExcel('جلسات-شهرية-لكل-جهاز', monthlyColumns, data?.monthly ?? [])}>Excel</button>
          </div>
        </div>
        <Table head={monthlyColumns.map((c) => c.label)} empty={(data?.monthly ?? []).length === 0}>
          {(data?.monthly ?? []).map((r) => (
            <tr key={`${num(r.machineID)}-${num(r.year)}-${num(r.month)}`} className="border-t border-slate-100">
              <td className="p-3">{monthNames[num(r.month) - 1]} {num(r.year)}</td>
              <td className="p-3 font-bold">{String(r.machineCode ?? '')}</td>
              <td className="p-3">{num(r.sessionsCount)}</td>
            </tr>
          ))}
        </Table>
      </Panel>
    </div>
  )
}
