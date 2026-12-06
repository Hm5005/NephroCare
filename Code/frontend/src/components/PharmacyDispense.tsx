import { useEffect, useState } from 'react'
import { Panel } from './shared'
import { PatientPicker } from './Pickers'
import { ReturnFromIssueDialog } from './StockControl'
import { api } from '../lib/api'
import { escapeHtml } from '../lib/shared'
import type { ApiRow, AuthState, LookupItem, PatientLookups } from '../types'

// Direct dispensing at the pharmacy window: one prescription, outside the monthly bag. Saving deducts the
// pharmacy stock at once (earliest expiry first, never the stock reserved for prepared bags).

type Line = { inventoryItemId: number | ''; quantity: number | ''; doseText: string; notes: string }
const emptyLine: Line = { inventoryItemId: '', quantity: '', doseText: '', notes: '' }
const emptyForm = { patientId: '', doctorId: '', prescriptionRef: '', receivedByName: '', receiverRelationship: '', notes: '' }
const num = (value: unknown) => Number(value ?? 0)
// Local calendar day (not UTC), so a dispense after midnight still falls in today's range.
const isoDay = (d: Date) => `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`
const initialFilter = () => { const now = new Date(); const from = new Date(now); from.setDate(now.getDate() - 30); return { from: isoDay(from), to: isoDay(now), search: '' } }

function receiptHtml(header: ApiRow, items: ApiRow[]) {
  const rows = items.map((item, index) => `
    <tr>
      <td>${index + 1}</td>
      <td><b>${escapeHtml(item.itemNameAr ?? '-')}</b></td>
      <td>${escapeHtml(item.doseText ?? '-')}</td>
      <td><b>${escapeHtml(item.quantity ?? 0)}</b> ${escapeHtml(item.unitNameAr ?? '')}</td>
      <td>${escapeHtml(item.batchNo ?? '-')}</td>
      <td>${escapeHtml(item.expiryDate ? String(item.expiryDate).slice(0, 10) : '-')}</td>
    </tr>`).join('')
  return `<!doctype html><html lang="ar" dir="rtl"><head><meta charset="utf-8" />
<title>صرف من الصيدلية ${escapeHtml(header.issueVoucherNo ?? '')}</title>
<style>
  @page { size: A5 portrait; margin: 10mm; }
  body { font-family: Tahoma, Arial, sans-serif; color: #0f172a; font-size: 13px; margin: 0; }
  .no-print { text-align: center; padding: 10px; background: #f1f5f9; }
  .no-print button { padding: 8px 20px; font-weight: bold; border: 0; border-radius: 8px; background: #0284c7; color: #fff; cursor: pointer; }
  h1 { color: #0369a1; font-size: 18px; margin: 12px 0; }
  .grid { display: grid; grid-template-columns: repeat(2, 1fr); gap: 8px; background: #f8fafc; border: 1px solid #e2e8f0; border-radius: 10px; padding: 10px; }
  .grid span { display: block; font-size: 11px; color: #64748b; }
  table { width: 100%; border-collapse: collapse; margin-top: 14px; }
  th { background: #e0f2fe; color: #0369a1; }
  th, td { border: 1px solid #cbd5e1; padding: 6px; text-align: right; }
  .sign { display: grid; grid-template-columns: 1fr 1fr; gap: 40px; margin-top: 36px; }
  .sign div { border-top: 1px solid #94a3b8; padding-top: 6px; text-align: center; }
  @media print { .no-print { display: none; } }
</style></head><body>
<div class="no-print"><button onclick="window.print()">طباعة</button></div>
<h1>إيصال صرف دواء من الصيدلية</h1>
<div class="grid">
  <div><span>رقم السند</span><b>${escapeHtml(header.issueVoucherNo ?? '-')}</b></div>
  <div><span>التاريخ</span><b>${escapeHtml(String(header.issueDate ?? '').slice(0, 16).replace('T', ' '))}</b></div>
  <div><span>المريض</span><b>${escapeHtml(header.patientName ?? '-')}</b></div>
  <div><span>رقم الملف</span><b>${escapeHtml(header.medicalRecordNo ?? '-')}</b></div>
  <div><span>الطبيب الواصف</span><b>${escapeHtml(header.doctorName ?? '-')}</b></div>
  <div><span>رقم الوصفة</span><b>${escapeHtml(header.prescriptionRef ?? '-')}</b></div>
  <div><span>المستلم</span><b>${escapeHtml(header.receivedByName ?? '-')}${header.receiverRelationship ? ' (' + escapeHtml(header.receiverRelationship) + ')' : ''}</b></div>
  <div><span>الصيدلي</span><b>${escapeHtml(header.dispensedBy ?? '-')}</b></div>
</div>
<table><thead><tr><th>#</th><th>الدواء</th><th>الجرعة</th><th>الكمية</th><th>التشغيلة</th><th>الصلاحية</th></tr></thead>
<tbody>${rows || '<tr><td colspan="6" style="text-align:center">لا توجد أصناف</td></tr>'}</tbody></table>
<div class="sign"><div>توقيع الصيدلي</div><div>توقيع المستلم</div></div>
</body></html>`
}

export function PharmacyDispensePanel({ auth, stock, onStockChanged }: { auth: AuthState; stock: ApiRow[]; onStockChanged: () => Promise<void> }) {
  const canDispense = auth.permissions.includes('PHARMACY.DISPENSE') || auth.permissions.includes('PHARMACY.MANAGE')
  const canReturn = auth.permissions.includes('PHARMACY.MANAGE')
  const canCost = auth.permissions.includes('PHARMACY.BAG.COST') || auth.permissions.includes('PHARMACY.MANAGE')
  const [doctors, setDoctors] = useState<LookupItem[]>([])
  const [form, setForm] = useState({ ...emptyForm })
  const [lines, setLines] = useState<Line[]>([{ ...emptyLine }])
  const [rows, setRows] = useState<ApiRow[]>([])
  const [filter, setFilter] = useState(initialFilter)
  const [message, setMessage] = useState('')
  const [error, setError] = useState('')
  const [busy, setBusy] = useState(false)
  const [returning, setReturning] = useState<{ id: number; no: string } | null>(null)

  const loadList = async () => {
    const q = new URLSearchParams({ from: filter.from, to: filter.to })
    if (filter.search.trim()) q.set('search', filter.search.trim())
    setRows(await api<ApiRow[]>(`/api/pharmacy/dispenses?${q}`, {}, auth.token))
  }

  useEffect(() => {
    const timer = setTimeout(() => {
      loadList().catch((err) => setError(err.message))
      if (canDispense) api<PatientLookups>('/api/patients/lookups', {}, auth.token).then((d) => setDoctors(d.doctors ?? [])).catch(() => setDoctors([]))
    }, 0)
    return () => clearTimeout(timer)
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [])

  const stocked = stock.filter((s) => num(s.freeQty) > 0)
  const freeOf = (id: number | '') => num(stock.find((s) => Number(s.inventoryItemID) === Number(id))?.freeQty)

  const submit = async () => {
    const used = lines.filter((l) => l.inventoryItemId || l.quantity)
    const errors: string[] = []
    if (!form.patientId) errors.push('اختر المريض.')
    if (!form.doctorId) errors.push('اختر الطبيب الواصف.')
    if (form.receivedByName.trim().length < 2) errors.push('اكتب اسم المستلم.')
    if (!used.length) errors.push('أضف صنفا واحدا على الأقل.')
    used.forEach((l, i) => {
      if (!l.inventoryItemId) errors.push(`السطر ${i + 1}: اختر الصنف.`)
      if (!l.quantity || Number(l.quantity) <= 0) errors.push(`السطر ${i + 1}: الكمية يجب أن تكون أكبر من صفر.`)
      else if (l.inventoryItemId && Number(l.quantity) > freeOf(l.inventoryItemId)) errors.push(`السطر ${i + 1}: الكمية أكبر من الرصيد الحر في الصيدلية (${freeOf(l.inventoryItemId)}).`)
    })
    if (new Set(used.map((l) => l.inventoryItemId)).size !== used.length) errors.push('الصنف مكرر في الوصفة. اجمع الكمية في سطر واحد.')
    setMessage('')
    if (errors.length) { setError(errors.join('\n')); return }
    setError('')
    setBusy(true)
    try {
      const result = await api<{ issueVoucherId: number; issueNo: string }>('/api/pharmacy/dispenses', {
        method: 'POST',
        body: JSON.stringify({
          patientId: Number(form.patientId), doctorStaffId: Number(form.doctorId), prescriptionRef: form.prescriptionRef || null,
          receivedByName: form.receivedByName.trim(), receiverRelationship: form.receiverRelationship || null, notes: form.notes || null,
          items: used.map((l) => ({ inventoryItemId: Number(l.inventoryItemId), quantity: Number(l.quantity), doseText: l.doseText || null, notes: l.notes || null })),
        }),
      }, auth.token)
      setMessage(`تم الصرف بالسند ${result.issueNo} وخصم الأصناف من رصيد الصيدلية.`)
      setForm({ ...emptyForm })
      setLines([{ ...emptyLine }])
      await Promise.all([loadList(), onStockChanged()])
      await print(result.issueVoucherId)
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر الصرف')
    } finally {
      setBusy(false)
    }
  }

  const print = async (id: number) => {
    try {
      const data = await api<{ header: ApiRow; items: ApiRow[] }>(`/api/pharmacy/dispenses/${id}`, {}, auth.token)
      const popup = window.open('', '_blank', 'width=800,height=800')
      if (!popup) throw new Error('تعذر فتح نافذة الطباعة. يرجى السماح بالنوافذ المنبثقة.')
      popup.document.open()
      popup.document.write(receiptHtml(data.header, data.items))
      popup.document.close()
      popup.focus()
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذرت الطباعة')
    }
  }

  const afterReturn = async (text: string, returnId?: number) => {
    setReturning(null)
    // The pharmacist approves returns into the pharmacy, so the stock comes back at once.
    if (returnId) {
      try {
        await api(`/api/enterprise/inventory/returns/${returnId}/approve`, { method: 'POST', body: JSON.stringify({ notes: 'مرتجع صرف مباشر من الصيدلية' }) }, auth.token)
        setMessage('تم اعتماد المرتجع وعادت الكمية إلى رصيد الصيدلية.')
      } catch (err) {
        setMessage(text)
        setError(err instanceof Error ? err.message : 'تعذر اعتماد المرتجع')
      }
    } else setMessage(text)
    await Promise.all([loadList(), onStockChanged()])
  }

  return (
    <div className="grid gap-6">
      {(message || error) && (
        <Panel>
          {message && <div className="rounded-2xl bg-emerald-50 p-3 text-sm font-bold text-emerald-700">{message}</div>}
          {error && <div className="mt-2 whitespace-pre-line rounded-2xl bg-red-50 p-3 text-sm font-bold text-red-700">{error}</div>}
        </Panel>
      )}

      {canDispense && (
        <Panel>
          <h3 className="mb-1 text-lg font-black">صرف دواء بوصفة</h3>
          <p className="mb-4 text-sm text-slate-500">صرف مباشر خارج الشنطة الشهرية. يُخصم من رصيد الصيدلية فورا بالأقرب انتهاء، ولا يمس الكميات المحجوزة للشنط المجهزة.</p>
          <form className="grid gap-3" onSubmit={(e) => { e.preventDefault(); submit() }}>
            <div className="grid gap-3 md:grid-cols-3">
              <div className="md:col-span-2"><PatientPicker value={form.patientId} onChange={(id) => setForm({ ...form, patientId: id })} /></div>
              <select className="input" value={form.doctorId} onChange={(e) => setForm({ ...form, doctorId: e.target.value })}>
                <option value="">الطبيب الواصف *</option>
                {doctors.map((d) => <option key={d.id} value={d.id}>{d.name}</option>)}
              </select>
              <input className="input" value={form.prescriptionRef} onChange={(e) => setForm({ ...form, prescriptionRef: e.target.value })} placeholder="رقم الوصفة (اختياري)" />
              <input className="input" value={form.receivedByName} onChange={(e) => setForm({ ...form, receivedByName: e.target.value })} placeholder="اسم المستلم *" />
              <input className="input" value={form.receiverRelationship} onChange={(e) => setForm({ ...form, receiverRelationship: e.target.value })} placeholder="صلته بالمريض (المريض نفسه، ابن، زوجة...)" />
            </div>
            {lines.map((line, index) => (
              <div key={index} className="grid gap-2 md:grid-cols-[2fr_1fr_2fr_2fr_auto]">
                <select className="input" value={line.inventoryItemId} onChange={(e) => setLines(lines.map((l, i) => i === index ? { ...l, inventoryItemId: Number(e.target.value) || '' } : l))}>
                  <option value="">الصنف *</option>
                  {stocked.map((s) => <option key={String(s.inventoryItemID)} value={Number(s.inventoryItemID)}>{String(s.itemNameAr ?? '')} — المتاح {num(s.freeQty)}</option>)}
                </select>
                <input className="input" type="number" min="0" step="any" value={line.quantity} onChange={(e) => setLines(lines.map((l, i) => i === index ? { ...l, quantity: Number(e.target.value) || '' } : l))} placeholder="الكمية *" />
                <input className="input" value={line.doseText} onChange={(e) => setLines(lines.map((l, i) => i === index ? { ...l, doseText: e.target.value } : l))} placeholder="الجرعة وطريقة الاستعمال" />
                <input className="input" value={line.notes} onChange={(e) => setLines(lines.map((l, i) => i === index ? { ...l, notes: e.target.value } : l))} placeholder="ملاحظة" />
                <button type="button" className="btn-secondary" onClick={() => setLines(lines.length > 1 ? lines.filter((_, i) => i !== index) : [{ ...emptyLine }])}>حذف</button>
              </div>
            ))}
            {!stocked.length && <p className="text-sm font-bold text-amber-700">لا يوجد رصيد حر في الصيدلية. اطلب التحميل من المخزن الرئيسي أولا.</p>}
            <div className="flex flex-wrap gap-2">
              <button type="button" className="btn-secondary" onClick={() => setLines([...lines, { ...emptyLine }])}>سطر جديد</button>
              <input className="input flex-1" value={form.notes} onChange={(e) => setForm({ ...form, notes: e.target.value })} placeholder="ملاحظات" />
              <button className="btn-primary" disabled={busy}>صرف وخصم وطباعة</button>
            </div>
          </form>
        </Panel>
      )}

      <Panel>
        <h3 className="mb-4 text-lg font-black">سجل الصرف المباشر</h3>
        <div className="mb-4 flex flex-wrap items-center gap-2">
          <label className="text-sm font-bold">من <input className="input w-40" type="date" value={filter.from} onChange={(e) => setFilter({ ...filter, from: e.target.value })} /></label>
          <label className="text-sm font-bold">إلى <input className="input w-40" type="date" value={filter.to} onChange={(e) => setFilter({ ...filter, to: e.target.value })} /></label>
          <input className="input w-64" value={filter.search} onChange={(e) => setFilter({ ...filter, search: e.target.value })} placeholder="المريض، رقم الملف، السند أو الوصفة" />
          <button className="btn-secondary" onClick={() => loadList().catch((err) => setError(err.message))}>عرض</button>
        </div>
        <div className="overflow-x-auto rounded-2xl border border-slate-200/80 bg-white">
          <table className="medical-table min-w-[980px]">
            <thead><tr><th>السند</th><th>التاريخ</th><th>المريض</th><th>رقم الملف</th><th>الطبيب</th><th>الوصفة</th><th>المستلم</th><th>الأصناف</th>{canCost && <th>التكلفة</th>}<th>مرتجع</th><th></th></tr></thead>
            <tbody>
              {rows.map((r) => {
                const id = Number(r.issueVoucherID)
                return (
                  <tr key={id}>
                    <td>{String(r.issueVoucherNo ?? '')}</td>
                    <td>{String(r.issueDate ?? '').slice(0, 16).replace('T', ' ')}</td>
                    <td>{String(r.patientName ?? '')}</td>
                    <td>{String(r.medicalRecordNo ?? '')}</td>
                    <td>{String(r.doctorName ?? '')}</td>
                    <td>{String(r.prescriptionRef ?? '-')}</td>
                    <td>{String(r.receivedByName ?? '')}{r.receiverRelationship ? ` (${String(r.receiverRelationship)})` : ''}</td>
                    <td>{num(r.itemsCount)}</td>
                    {canCost && <td>{num(r.totalCost).toFixed(2)}</td>}
                    <td>{num(r.returnedQty) > 0 ? num(r.returnedQty) : '-'}</td>
                    <td className="whitespace-nowrap">
                      <button className="btn-secondary" onClick={() => print(id)}>طباعة</button>
                      {canReturn && <button className="btn-secondary mr-2" onClick={() => setReturning({ id, no: String(r.issueVoucherNo ?? '') })}>مرتجع</button>}
                    </td>
                  </tr>
                )
              })}
              {!rows.length && <tr><td colSpan={canCost ? 11 : 10} className="p-5 text-center text-slate-500">لا يوجد صرف في هذه الفترة</td></tr>}
            </tbody>
          </table>
        </div>
      </Panel>

      {returning && (
        <ReturnFromIssueDialog auth={auth} issueId={returning.id} issueNo={returning.no} onClose={() => setReturning(null)} onDone={afterReturn} />
      )}
    </div>
  )
}
