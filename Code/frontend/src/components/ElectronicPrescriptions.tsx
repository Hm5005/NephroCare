import { useEffect, useState } from 'react'
import { Panel } from './shared'
import { openDispenseReceipt } from '../lib/dispenseReceipt'
import { api } from '../lib/api'
import { askConfirm, askReason } from '../lib/dialogs'
import type { ApiRow, AuthState, LookupItem, PatientLookups } from '../types'

// Electronic single prescriptions: the doctor writes one from the patient's screen, it waits at the pharmacy,
// and the pharmacist dispenses it (as written, or less when stock is short) without typing it again.

const statusLabel: Record<string, string> = { PENDING: 'بانتظار الصرف', DISPENSED: 'صُرفت', PARTIAL: 'صُرفت جزئيا', CANCELLED: 'ملغاة' }
const statusClass: Record<string, string> = {
  PENDING: 'bg-amber-100 text-amber-800', DISPENSED: 'bg-emerald-100 text-emerald-800', PARTIAL: 'bg-sky-100 text-sky-800', CANCELLED: 'bg-slate-200 text-slate-600',
}
const num = (value: unknown) => Number(value ?? 0)
const when = (value: unknown) => String(value ?? '').slice(0, 16).replace('T', ' ')

function StatusBadge({ code }: { code: unknown }) {
  const c = String(code ?? '')
  return <span className={`rounded-full px-2 py-0.5 text-xs font-black ${statusClass[c] ?? 'bg-slate-100'}`}>{statusLabel[c] ?? c}</span>
}

type Line = { inventoryItemId: number | ''; quantity: number | ''; doseText: string; notes: string }
const emptyLine: Line = { inventoryItemId: '', quantity: '', doseText: '', notes: '' }

/** Doctor side: write a prescription for one patient and follow what happened to it at the pharmacy. */
export function PharmacyRxPanel({ auth, patientId }: { auth: AuthState; patientId: number }) {
  const isDoctor = auth.user.roles?.includes('DOCTOR') && Number(auth.user.staffId) > 0
  const [stock, setStock] = useState<ApiRow[]>([])
  const [doctors, setDoctors] = useState<LookupItem[]>([])
  const [doctorId, setDoctorId] = useState('')
  const [lines, setLines] = useState<Line[]>([{ ...emptyLine }])
  const [notes, setNotes] = useState('')
  const [rows, setRows] = useState<ApiRow[]>([])
  const [message, setMessage] = useState('')
  const [error, setError] = useState('')
  const [busy, setBusy] = useState(false)

  const loadList = async () => setRows(await api<ApiRow[]>(`/api/pharmacy/prescriptions?patientId=${patientId}`, {}, auth.token))

  useEffect(() => {
    const timer = setTimeout(() => {
      setLines([{ ...emptyLine }])
      setMessage('')
      setError('')
      loadList().catch((err) => setError(err.message))
      api<{ items: ApiRow[] }>('/api/pharmacy/stock', {}, auth.token).then((d) => setStock(d.items)).catch(() => setStock([]))
      if (!isDoctor) api<PatientLookups>('/api/patients/lookups', {}, auth.token).then((d) => setDoctors(d.doctors ?? [])).catch(() => setDoctors([]))
    }, 0)
    return () => clearTimeout(timer)
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [patientId])

  const submit = async () => {
    const used = lines.filter((l) => l.inventoryItemId || l.quantity)
    const errors: string[] = []
    if (!isDoctor && !doctorId) errors.push('اختر الطبيب الواصف.')
    if (!used.length) errors.push('أضف دواء واحدا على الأقل.')
    used.forEach((l, i) => {
      if (!l.inventoryItemId) errors.push(`السطر ${i + 1}: اختر الدواء.`)
      if (!l.quantity || Number(l.quantity) <= 0) errors.push(`السطر ${i + 1}: الكمية يجب أن تكون أكبر من صفر.`)
    })
    if (new Set(used.map((l) => l.inventoryItemId)).size !== used.length) errors.push('الدواء مكرر في الوصفة. اجمع الكمية في سطر واحد.')
    setMessage('')
    if (errors.length) { setError(errors.join('\n')); return }
    setError('')
    setBusy(true)
    try {
      const res = await api<{ prescriptionNo: string }>('/api/pharmacy/prescriptions', {
        method: 'POST',
        body: JSON.stringify({
          patientId, doctorStaffId: isDoctor ? null : Number(doctorId), notes: notes || null,
          items: used.map((l) => ({ inventoryItemId: Number(l.inventoryItemId), quantity: Number(l.quantity), doseText: l.doseText || null, notes: l.notes || null })),
        }),
      }, auth.token)
      setMessage(`تم إرسال الوصفة ${res.prescriptionNo} إلى الصيدلية.`)
      setLines([{ ...emptyLine }])
      setNotes('')
      await loadList()
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر إرسال الوصفة')
    } finally {
      setBusy(false)
    }
  }

  const cancel = async (id: number) => {
    const reason = await askReason('اكتب سبب إلغاء الوصفة:', { title: 'إلغاء الوصفة', confirmLabel: 'إلغاء الوصفة', minLength: 3 })
    if (!reason) return
    try {
      await api(`/api/pharmacy/prescriptions/${id}/cancel`, { method: 'POST', body: JSON.stringify({ reason }) }, auth.token)
      setMessage('تم إلغاء الوصفة.')
      await loadList()
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر الإلغاء')
    }
  }

  return (
    <div className="grid gap-4">
      <Panel>
        <h3 className="mb-1 text-lg font-black">وصفة للصيدلية</h3>
        <p className="mb-4 text-sm text-slate-500">تصل الوصفة إلى الصيدلية فورا، ويصرفها الصيدلي من رصيد الصيدلية دون إعادة كتابتها. الرصيد المعروض هو المتاح الآن في الصيدلية.</p>
        <form className="grid gap-3" onSubmit={(e) => { e.preventDefault(); submit() }}>
          {!isDoctor && (
            <select className="input md:w-80" value={doctorId} onChange={(e) => setDoctorId(e.target.value)}>
              <option value="">الطبيب الواصف *</option>
              {doctors.map((d) => <option key={d.id} value={d.id}>{d.name}</option>)}
            </select>
          )}
          {lines.map((line, index) => (
            <div key={index} className="grid gap-2 md:grid-cols-[2fr_1fr_2fr_2fr_auto]">
              <select className="input" value={line.inventoryItemId} onChange={(e) => setLines(lines.map((l, i) => i === index ? { ...l, inventoryItemId: Number(e.target.value) || '' } : l))}>
                <option value="">الدواء *</option>
                {stock.map((s) => <option key={String(s.inventoryItemID)} value={Number(s.inventoryItemID)}>{String(s.itemNameAr ?? '')} — في الصيدلية {Math.max(0, num(s.freeQty))}</option>)}
              </select>
              <input className="input" type="number" min="0" step="any" value={line.quantity} onChange={(e) => setLines(lines.map((l, i) => i === index ? { ...l, quantity: Number(e.target.value) || '' } : l))} placeholder="الكمية *" />
              <input className="input" value={line.doseText} onChange={(e) => setLines(lines.map((l, i) => i === index ? { ...l, doseText: e.target.value } : l))} placeholder="الجرعة وطريقة الاستعمال" />
              <input className="input" value={line.notes} onChange={(e) => setLines(lines.map((l, i) => i === index ? { ...l, notes: e.target.value } : l))} placeholder="ملاحظة" />
              <button type="button" className="btn-secondary" onClick={() => setLines(lines.length > 1 ? lines.filter((_, i) => i !== index) : [{ ...emptyLine }])}>حذف</button>
            </div>
          ))}
          <div className="flex flex-wrap gap-2">
            <button type="button" className="btn-secondary" onClick={() => setLines([...lines, { ...emptyLine }])}>سطر جديد</button>
            <input className="input flex-1" value={notes} onChange={(e) => setNotes(e.target.value)} placeholder="ملاحظات للصيدلي" />
            <button className="btn-primary" disabled={busy}>إرسال إلى الصيدلية</button>
          </div>
        </form>
        {message && <div className="mt-3 rounded-2xl bg-emerald-50 p-3 text-sm font-bold text-emerald-700">{message}</div>}
        {error && <div className="mt-3 whitespace-pre-line rounded-2xl bg-red-50 p-3 text-sm font-bold text-red-700">{error}</div>}
      </Panel>

      <Panel>
        <h3 className="mb-3 text-lg font-black">وصفات المريض</h3>
        <div className="overflow-x-auto rounded-2xl border border-slate-200/80 bg-white">
          <table className="medical-table min-w-[760px]">
            <thead><tr><th>الوصفة</th><th>التاريخ</th><th>الطبيب</th><th>الأدوية</th><th>الحالة</th><th>الصرف</th><th></th></tr></thead>
            <tbody>
              {rows.map((r) => (
                <tr key={String(r.prescriptionID)}>
                  <td>{String(r.prescriptionNo ?? '')}</td>
                  <td>{when(r.prescriptionDate)}</td>
                  <td>{String(r.doctorName ?? '')}</td>
                  <td>{num(r.itemsCount)}</td>
                  <td><StatusBadge code={r.prescriptionStatus} />{r.cancelReason ? <span className="mr-2 text-xs text-slate-500">{String(r.cancelReason)}</span> : null}</td>
                  <td>{r.dispensedAt ? `${when(r.dispensedAt)} — ${String(r.dispensedBy ?? '')}` : '-'}</td>
                  <td>{r.prescriptionStatus === 'PENDING' && <button className="btn-secondary" onClick={() => cancel(Number(r.prescriptionID))}>إلغاء</button>}</td>
                </tr>
              ))}
              {!rows.length && <tr><td colSpan={7} className="p-5 text-center text-slate-500">لا توجد وصفات لهذا المريض</td></tr>}
            </tbody>
          </table>
        </div>
      </Panel>
    </div>
  )
}

/** Pharmacy side: prescriptions waiting to be dispensed, and dispensing one. */
export function PendingPrescriptionsPanel({ auth, onDispensed }: { auth: AuthState; onDispensed: () => Promise<void> }) {
  const canDispense = auth.permissions.includes('PHARMACY.DISPENSE') || auth.permissions.includes('PHARMACY.MANAGE')
  const [status, setStatus] = useState('PENDING')
  const [rows, setRows] = useState<ApiRow[]>([])
  const [open, setOpen] = useState<{ header: ApiRow; items: ApiRow[] } | null>(null)
  const [qty, setQty] = useState<Record<number, string>>({})
  const [receiver, setReceiver] = useState({ name: '', relationship: '', notes: '' })
  const [message, setMessage] = useState('')
  const [error, setError] = useState('')
  const [busy, setBusy] = useState(false)

  const load = async (s = status) => setRows(await api<ApiRow[]>(`/api/pharmacy/prescriptions${s ? `?status=${s}` : ''}`, {}, auth.token))

  useEffect(() => {
    const timer = setTimeout(() => load().catch((err) => setError(err.message)), 0)
    return () => clearTimeout(timer)
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [status])

  const start = async (id: number) => {
    setMessage('')
    setError('')
    try {
      const data = await api<{ header: ApiRow; items: ApiRow[] }>(`/api/pharmacy/prescriptions/${id}`, {}, auth.token)
      // Default: as written, or what the pharmacy has when it has less.
      setQty(Object.fromEntries(data.items.map((i) => [Number(i.prescriptionItemID), String(Math.max(0, Math.min(num(i.quantity), num(i.freeQty))))])))
      setReceiver({ name: '', relationship: '', notes: '' })
      setOpen(data)
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر فتح الوصفة')
    }
  }

  const dispense = async () => {
    if (!open) return
    const errors: string[] = []
    if (receiver.name.trim().length < 2) errors.push('اكتب اسم المستلم.')
    open.items.forEach((i) => {
      const q = Number(qty[Number(i.prescriptionItemID)] || 0)
      if (q < 0) errors.push(`«${i.itemNameAr}»: الكمية لا تكون سالبة.`)
      if (q > num(i.quantity)) errors.push(`«${i.itemNameAr}»: لا يُصرف أكثر مما كتبه الطبيب (${num(i.quantity)}).`)
      if (q > num(i.freeQty)) errors.push(`«${i.itemNameAr}»: المتاح في الصيدلية ${Math.max(0, num(i.freeQty))} فقط.`)
    })
    if (open.items.every((i) => Number(qty[Number(i.prescriptionItemID)] || 0) <= 0)) errors.push('لا توجد كمية للصرف.')
    if (errors.length) { setError(errors.join('\n')); return }
    const partial = open.items.some((i) => Number(qty[Number(i.prescriptionItemID)] || 0) < num(i.quantity))
    if (partial && !(await askConfirm('بعض الأدوية ستُصرف بأقل مما كتبه الطبيب، وستُغلق الوصفة بعد الصرف. متابعة؟', { title: 'صرف جزئي', confirmLabel: 'صرف جزئي' }))) return
    setBusy(true)
    setError('')
    try {
      const res = await api<{ issueVoucherId: number; issueNo: string }>(`/api/pharmacy/prescriptions/${Number(open.header.prescriptionID)}/dispense`, {
        method: 'POST',
        body: JSON.stringify({
          receivedByName: receiver.name.trim(), receiverRelationship: receiver.relationship || null, notes: receiver.notes || null,
          items: open.items.map((i) => ({ prescriptionItemId: Number(i.prescriptionItemID), quantity: Number(qty[Number(i.prescriptionItemID)] || 0) })),
        }),
      }, auth.token)
      setMessage(`تم صرف الوصفة ${String(open.header.prescriptionNo ?? '')} بالسند ${res.issueNo}.`)
      setOpen(null)
      await Promise.all([load(), onDispensed()])
      try { await openDispenseReceipt(auth.token, res.issueVoucherId) } catch (err) { setError(err instanceof Error ? err.message : 'تعذرت الطباعة') }
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر الصرف')
    } finally {
      setBusy(false)
    }
  }

  return (
    <Panel>
      <div className="mb-3 flex flex-wrap items-center gap-2">
        <h3 className="text-lg font-black">الوصفات الإلكترونية من الأطباء</h3>
        <select className="input mr-auto w-48" value={status} onChange={(e) => setStatus(e.target.value)}>
          <option value="PENDING">بانتظار الصرف</option>
          <option value="DISPENSED">صُرفت</option>
          <option value="PARTIAL">صُرفت جزئيا</option>
          <option value="CANCELLED">ملغاة</option>
          <option value="">الكل</option>
        </select>
        <button className="btn-secondary" onClick={() => load().catch((err) => setError(err.message))}>تحديث</button>
      </div>
      {message && <div className="mb-3 rounded-2xl bg-emerald-50 p-3 text-sm font-bold text-emerald-700">{message}</div>}
      {error && <div className="mb-3 whitespace-pre-line rounded-2xl bg-red-50 p-3 text-sm font-bold text-red-700">{error}</div>}
      <div className="overflow-x-auto rounded-2xl border border-slate-200/80 bg-white">
        <table className="medical-table min-w-[860px]">
          <thead><tr><th>الوصفة</th><th>التاريخ</th><th>المريض</th><th>رقم الملف</th><th>الطبيب</th><th>الأدوية</th><th>الحالة</th><th>سند الصرف</th><th></th></tr></thead>
          <tbody>
            {rows.map((r) => (
              <tr key={String(r.prescriptionID)}>
                <td>{String(r.prescriptionNo ?? '')}</td>
                <td>{when(r.prescriptionDate)}</td>
                <td>{String(r.patientName ?? '')}</td>
                <td>{String(r.medicalRecordNo ?? '')}</td>
                <td>{String(r.doctorName ?? '')}</td>
                <td>{num(r.itemsCount)}</td>
                <td><StatusBadge code={r.prescriptionStatus} /></td>
                <td>{String(r.issueVoucherNo ?? '-')}</td>
                <td className="whitespace-nowrap">
                  {r.prescriptionStatus === 'PENDING' && canDispense && <button className="btn-primary" onClick={() => start(Number(r.prescriptionID))}>صرف</button>}
                  {r.issueVoucherID != null && <button className="btn-secondary" onClick={() => openDispenseReceipt(auth.token, Number(r.issueVoucherID)).catch((err) => setError(err.message))}>طباعة</button>}
                </td>
              </tr>
            ))}
            {!rows.length && <tr><td colSpan={9} className="p-5 text-center text-slate-500">{status === 'PENDING' ? 'لا توجد وصفات بانتظار الصرف' : 'لا توجد وصفات'}</td></tr>}
          </tbody>
        </table>
      </div>

      {open && (
        <div className="fixed inset-0 z-[90] grid place-items-center bg-slate-900/40 p-4" onClick={() => setOpen(null)}>
          <div className="max-h-[90vh] w-full max-w-4xl overflow-y-auto rounded-3xl bg-white p-6 shadow-2xl" onClick={(e) => e.stopPropagation()} dir="rtl">
            <h3 className="text-lg font-black">صرف الوصفة {String(open.header.prescriptionNo ?? '')}</h3>
            <p className="mt-1 text-sm text-slate-600">
              المريض: <b>{String(open.header.patientName ?? '')}</b> ({String(open.header.medicalRecordNo ?? '')}) — الطبيب: <b>{String(open.header.doctorName ?? '')}</b>
              {open.header.notes ? <> — ملاحظة الطبيب: <b>{String(open.header.notes)}</b></> : null}
            </p>
            <div className="mt-4 overflow-x-auto rounded-2xl border border-slate-200/80">
              <table className="medical-table min-w-[720px]">
                <thead><tr><th>الدواء</th><th>الجرعة</th><th>المكتوب</th><th>المتاح في الصيدلية</th><th>الكمية المصروفة</th></tr></thead>
                <tbody>
                  {open.items.map((i) => {
                    const id = Number(i.prescriptionItemID)
                    const short = num(i.freeQty) < num(i.quantity)
                    return (
                      <tr key={id} className={short ? 'bg-amber-50' : ''}>
                        <td>{String(i.itemNameAr ?? '')}</td>
                        <td>{String(i.doseText ?? '-')}</td>
                        <td>{num(i.quantity)} {String(i.unitNameAr ?? '')}</td>
                        <td className={short ? 'font-black text-amber-700' : ''}>{Math.max(0, num(i.freeQty))}</td>
                        <td><input className="input w-28" type="number" min="0" max={num(i.quantity)} step="any" value={qty[id] ?? ''} onChange={(e) => setQty({ ...qty, [id]: e.target.value })} /></td>
                      </tr>
                    )
                  })}
                </tbody>
              </table>
            </div>
            <div className="mt-3 grid gap-2 md:grid-cols-3">
              <input className="input" value={receiver.name} onChange={(e) => setReceiver({ ...receiver, name: e.target.value })} placeholder="اسم المستلم *" />
              <input className="input" value={receiver.relationship} onChange={(e) => setReceiver({ ...receiver, relationship: e.target.value })} placeholder="صلته بالمريض" />
              <input className="input" value={receiver.notes} onChange={(e) => setReceiver({ ...receiver, notes: e.target.value })} placeholder="ملاحظات" />
            </div>
            {error && <div className="mt-3 whitespace-pre-line rounded-2xl bg-red-50 p-3 text-sm font-bold text-red-700">{error}</div>}
            <div className="mt-4 flex gap-2">
              <button className="btn-primary" disabled={busy} onClick={dispense}>صرف وخصم وطباعة</button>
              <button className="btn-secondary" onClick={() => setOpen(null)}>إغلاق</button>
            </div>
          </div>
        </div>
      )}
    </Panel>
  )
}
